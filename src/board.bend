# SPDX-License-Identifier: CC0-1.0
import Base
import ./profile.bend as Profile
import ../core/kernel.bend as K
import ./words.bend as W
import ./model.bend as M
import ./fold.bend as F
import ./order.bend as Ord
import ./wait_path.bend as Wait

# Pure presentation-neutral board model shared by kanban's terminal and web page.
# Knows nothing of HTML, ANSI escapes, or Rex.

type CardSection is Data:
  CSec{label: String, body: String}

type QuestionAct is Data:
  QaApprove{qid: Nat, label: String}
  QaSign{qid: Nat, label: String}
  QaDismiss{qid: Nat, label: String}

type QuestionView is Data:
  QView{
    qid: Nat,
    seal: Nat,
    kind: String,
    kind_label: String,
    title: String,
    body: String,
    details_lead: String,
    details: String,
    recommend: String,
    why: String,
    meanwhile: String,
    cost: String,
    needs_sig: Bool,
    actions: +List<QuestionAct>
  }

type CardView is Data:
  CView{
    key: String,
    name: String,
    group: M.GroupKind,
    summary: String,
    sections: +List<CardSection>,
    question: Maybe<&2, QuestionView>
  }

type GroupView is Data:
  GView{
    kind: M.GroupKind,
    label: String,
    empty_note: String,
    collapsed: Bool,
    cards: +List<CardView>
  }

type BoardView is Data:
  BView{
    title: String,
    stopped: Bool,
    stopped_banner: String,
    nothing_waiting: Bool,
    none_waiting_text: String,
    groups: +List<GroupView>
  }

def non_empty(+a: String, b: String) -> String:
  Bool.pick(String, String.is_empty(a), b, a)

def waiting_q_title(mq: Maybe<&2, M.QRec>, fallback: String) -> String:
  match mq:
    case Some{M.QRec{_, _, _, _, _, _, ti, _, _, _, _, _, _, _, _}}: ti
    case None{}: fallback

def summary(+en: Bool, qs: +List<M.QRec>, j: M.JobRec, g: M.GroupKind) -> String:
  match j g:
    case M.JobRec{key, _, _, _, rep, _, _, _, _} M.GrpWaiting{}:
      waiting_q_title(M.q_open_for_job(qs, key), non_empty(rep, Bool.pick(String, en, "Needs you", W.w_waiting())))
    case M.JobRec{_, _, _, _, rep, _, _, _, _} M.GrpReady{}:
      non_empty(rep, Bool.pick(String, en, "Ready to review", W.w_ready()))
    case M.JobRec{_, _, _, _, rep, nxt, _, _, _} M.GrpWorking{}:
      non_empty(nxt, non_empty(rep, Bool.pick(String, en, "In progress", W.w_working())))
    case M.JobRec{_, _, _, _, rep, _, _, _, _} M.GrpStopped{}:
      non_empty(rep, Bool.pick(String, en, "On hold", W.w_stopped()))
    case M.JobRec{_, _, _, _, rep, _, _, _, _} M.GrpDone{}:
      non_empty(rep, Bool.pick(String, en, "Done", W.w_done()))

def cons_sec(label: String, +body: String, +rest: +List<CardSection>) -> +List<CardSection>:
  Bool.pick(+List<CardSection>, String.is_empty(body), rest, Con{CSec{label, body}, rest})

def sections(+en: Bool, j: M.JobRec) -> +List<CardSection>:
  match j:
    case M.JobRec{_, _, _, ask, rep, nxt, _, _, _}:
      s3 = cons_sec(Bool.pick(String, en, "Next", W.w_next()), Wait.prose(Wait.parse(nxt)), Nil{})
      s2 = cons_sec(Bool.pick(String, en, "Latest update", W.w_last_reply()), rep, s3)
      cons_sec(Bool.pick(String, en, "Request", W.w_asked_for()), ask, s2)

def q_actions(+qid: Nat, needs_sig: Bool) -> +List<QuestionAct>:
  match needs_sig:
    case True{}:
      Con{QaSign{qid, "簽章同意"}, Con{QaDismiss{qid, "不用問了"}, Nil{}}}
    case False{}:
      Con{QaApprove{qid, "同意"}, Con{QaDismiss{qid, "不用問了"}, Nil{}}}

def question(+en: Bool, core: K.State, mq: Maybe<&2, M.QRec>) -> Maybe<&2, QuestionView>:
  match mq:
    case None{}: None{}
    case Some{+q}:
      match q:
        case M.QRec{+qid, _, seal, _, _, +kind, ti, bd, dt, rc, wh, +mw, cs, _, _}:
          +ns = M.q_needs_sig(core, q)
          mw_txt = Bool.pick(String, String.is_empty(mw), Bool.pick(String, en, "Kanban records your answer only.", W.w_stands_still()), mw)
          Some{QView{qid, seal, kind, Bool.pick(String, en, kind, W.kind_label(kind)), ti, bd, Bool.pick(String, en, "Proposed action", W.w_details_lead()), dt, rc, wh, mw_txt, cs, ns, q_actions(qid, ns)}}

def card(+en: Bool, core: K.State, +qs: +List<M.QRec>, +j: M.JobRec, +g: M.GroupKind) -> CardView:
  match j:
    case M.JobRec{+key, nm, _, _, _, _, _, _, _}:
      CView{key, non_empty(nm, Bool.pick(String, en, "Untitled", W.w_unnamed())), g, summary(en, qs, j, g), sections(en, j), question(en, core, M.q_open_for_job(qs, key))}

def found(en: Bool, core: K.State, +qs: +List<M.QRec>, mj: Maybe<&2, M.JobRec>) -> Maybe<&2, CardView>:
  match mj:
    case None{}: None{}
    case Some{+j}: Some{card(en, core, qs, j, Ord.display_group(qs, j))}

def with_path(en: Bool, path: String, card: Maybe<&2,CardView>) -> Maybe<&2,CardView>:
  match card:
    case None{}: None{}
    case Some{CView{k,name,g,s,xs,q}}:
      Some{CView{k,name,g,s,cons_sec(Bool.pick(String,en,"Dependency","前置工作"),path,xs),q}}

def card_for(+en: Bool, app: M.AppState, +key: String) -> Maybe<&2, CardView>:
  match app:
    case M.AppState{core, _, +jobs, order, +qs, _, _, _}:
      with_path(en, Wait.path(en,jobs,order,qs,key), found(en, core, qs, M.get_job(jobs, key)))

def build_cards(+en: Bool, +core: K.State, +qs: +List<M.QRec>, js: +List<Ord.Row>, +g: M.GroupKind) -> +List<CardView>:
  match js:
    case Nil{}: Nil{}
    case Con{Ord.At{_, j}, t}: Con{card(en, core, qs, j, g), build_cards(en, core, qs, t, g)}

def cards_empty(xs: +List<CardView>) -> Bool:
  match xs:
    case Nil{}: True{}
    case Con{_, _}: False{}

def cons_group_if(empty: Bool, g: GroupView, +rest: +List<GroupView>) -> +List<GroupView>:
  Bool.pick(+List<GroupView>, empty, rest, Con{g, rest})

def view(+en: Bool, app: M.AppState) -> BoardView:
  match app:
    case M.AppState{+core, _, +jobs, +order, +qs, _, _, _}:
      +cw = build_cards(en, core, qs, Ord.lane(order, jobs, qs, M.GrpWaiting{}), M.GrpWaiting{})
      +cr = build_cards(en, core, qs, Ord.lane(order, jobs, qs, M.GrpReady{}), M.GrpReady{})
      +cg = build_cards(en, core, qs, Ord.lane(order, jobs, qs, M.GrpWorking{}), M.GrpWorking{})
      +cs = build_cards(en, core, qs, Ord.lane(order, jobs, qs, M.GrpStopped{}), M.GrpStopped{})
      +cd = build_cards(en, core, qs, Ord.lane(order, jobs, qs, M.GrpDone{}), M.GrpDone{})
      g4 = cons_group_if(cards_empty(cd), GView{M.GrpDone{}, Bool.pick(String, en, "Done", W.w_done()), "", True{}, cd}, Nil{})
      g3 = cons_group_if(cards_empty(cs), GView{M.GrpStopped{}, Bool.pick(String, en, "On hold", W.w_stopped()), "", False{}, cs}, g4)
      g2 = cons_group_if(cards_empty(cg), GView{M.GrpWorking{}, Bool.pick(String, en, "In progress", W.w_working()), "", False{}, cg}, g3)
      g1 = cons_group_if(cards_empty(cr), GView{M.GrpReady{}, Bool.pick(String, en, "Ready to review", W.w_ready()), "", False{}, cr}, g2)
      BView{Profile.title(en), M.core_stopped(core), Bool.pick(String, en, "Stopped. Questions and answers are paused.", W.w_stopped_banner()), cards_empty(cw), Bool.pick(String, en, "No questions right now.", W.w_none_waiting()),
        Con{GView{M.GrpWaiting{}, Bool.pick(String, en, "Needs you", W.w_waiting()), Bool.pick(String, en, "No questions right now.", W.w_none_waiting()), False{}, cw}, g1}}

def job_summary(qs: +List<M.QRec>, j: M.JobRec, g: M.GroupKind) -> String:
  summary(False{}, qs, j, g)

def job_sections(j: M.JobRec) -> +List<CardSection>:
  sections(False{}, j)

def build_q_view(core: K.State, mq: Maybe<&2, M.QRec>) -> Maybe<&2, QuestionView>:
  question(False{}, core, mq)

def build_card(core: K.State, qs: +List<M.QRec>, j: M.JobRec, g: M.GroupKind) -> CardView:
  card(False{}, core, qs, j, g)

def build_board(app: M.AppState) -> BoardView:
  view(False{}, app)

def finish_line(cur: String) -> String:
  match cur:
    case SCon{Chr{13}, t}: String.reverse(t)
    case other: String.reverse(other)

def split_lines_nl(is_nl: Bool, +c: U32, cur: String, acc: +List<String>,
  cont: String -> +List<String> -> +List<String>) -> +List<String>:
  match is_nl:
    case True{}: cont(SNil{}, Con{finish_line(cur), acc})
    case False{}: cont(SCon{Chr{c}, cur}, acc)

def split_lines_go(s: String, cur: String, acc: +List<String>) -> +List<String>:
  match s:
    case SNil{}:
      # Uncommitted tail: like the native reader, do not apply it. Blank
      # *terminated* lines still count; the physical line number is the seal.
      List.reverse(&2, String, acc)
    case SCon{Chr{+c}, t}:
      split_lines_nl(U32.is_eq(c, 10), c, cur, acc, cx => ax => split_lines_go(t, cx, ax))

def fold_ledger(raw: String) -> BoardView:
  build_board(F.fold_app(F.fold_lines_48(split_lines_go(raw, SNil{}, Nil{}), F.empty_fold())))
