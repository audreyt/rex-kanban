# SPDX-License-Identifier: CC0-1.0
import Base
import ../rules/kernel.bend as Rule
import ./profile.bend as Profile
import ./board.bend as B
import ./words.bend as W
import ./model.bend as M
import ./width.bend as U
import ./screen_list.bend as SL

# Pure card view, viewport slicing, hit-map lookup, and tap handler.

def push_wrapped(xs: +List<String>, b: SL.VBuf, +sty: SL.LineStyle, +cols: Nat) -> SL.VBuf:
  match xs:
    case Nil{}:
      b
    case Con{h, t}:
      push_wrapped(t, SL.push_line(b, SL.SLine{sty, "  " ++ h}), sty, cols)

def add_section_if(b: SL.VBuf, title: String, body: String, +cols: Nat, empty: Bool) -> SL.VBuf:
  match empty:
    case True{}:
      b
    case False{}:
      +mw = Bool.pick(Nat, Nat.is_lt(2n, cols), Nat.sub(cols, 2n), 1n)
      b1 = SL.push_line(b, SL.SLine{SL.StyGroup{}, title})
      push_wrapped(U.wrap_text(body, mw), b1, SL.StyNorm{}, cols)

def add_section(b: SL.VBuf, title: String, +body: String, cols: Nat) -> SL.VBuf:
  add_section_if(b, title, body, cols, String.is_empty(body))

def add_btn(+b: SL.VBuf, label: String, +sty: SL.LineStyle, target: SL.HitTarget, +cols: Nat) -> SL.VBuf:
  +y0 = SL.vbuf_y(b)
  b1 = SL.push_line(b, SL.SLine{sty, "  " ++ label})
  b2 = SL.push_line(b1, SL.SLine{sty, ""})
  SL.push_hit(b2, y0, 1n+y0, target)

def alternatives(+en: Bool, b: SL.VBuf, +qid: Nat, +cols: Nat) -> SL.VBuf:
  no = add_btn(b, Bool.pick(String, en, "[ n No ]", "[ n 不同意 ]"), SL.StyBtn{}, SL.HitDecline{qid}, cols)
  add_btn(no, Bool.pick(String, en, "[ d Dismiss ]", W.w_dismiss_btn()), SL.StyBtn{}, SL.HitDismiss{qid}, cols)

def buttons(+en: Bool, b: SL.VBuf, +qid: Nat, +cols: Nat, needs_sig: Bool) -> SL.VBuf:
  match needs_sig:
    case False{}:
      b1 = add_btn(b, Bool.pick(String, en, "[ y Yes ]", W.w_yes_btn()), SL.StyBtnSel{}, SL.HitApprove{qid}, cols)
      alternatives(en, b1, qid, cols)
    case True{}:
      mw = Nat.sub(cols, 2n)
      b1 = SL.push_line(b, SL.SLine{SL.StyWarn{}, Bool.pick(String, en, "SSH signature required", W.w_needs_proof())})
      b2 = SL.push_line(b1, SL.SLine{SL.StyDim{}, Bool.pick(String, en, "After signing, run:", W.w_needs_proof_how())})
      cmd = "kanban answer " ++ Nat.show(qid) ++ " yes --signature FILE"
      b3 = push_wrapped(U.wrap_text(cmd, mw), b2, SL.StyNorm{}, cols)
      alternatives(en, b3, qid, cols)

def question(+en: Bool, b: SL.VBuf, mq: Maybe<&2, B.QuestionView>, +cols: Nat) -> SL.VBuf:
  match mq:
    case None{}: b
    case Some{B.QView{+qid, _, _, kl, ti, +bd, dl, dt, rc, wh, mw_txt, cs, ns, _}}:
      +mw = Nat.sub(cols, 2n)
      title = Bool.pick(String, en, "Question", W.w_for_you()) ++ " (#" ++ Nat.show(qid) ++ " " ++ kl ++ ")"
      b0 = SL.push_line(b, SL.SLine{SL.StyGroup{}, title})
      b1 = push_wrapped(U.wrap_text(ti, mw), b0, SL.StyNorm{}, cols)
      b2 = push_wrapped(Bool.pick(+List<String>, String.is_empty(bd), Nil{}, U.wrap_text(bd, mw)), b1, SL.StyNorm{}, cols)
      b3 = add_section(b2, dl, dt, cols)
      b4 = add_section(b3, Bool.pick(String, en, "Suggestion", "建議"), rc, cols)
      b5 = add_section(b4, Bool.pick(String, en, "Why", "原因"), wh, cols)
      b6 = push_wrapped(U.wrap_text(mw_txt, mw), b5, SL.StyDim{}, cols)
      b7 = add_section(b6, Bool.pick(String, en, "Cost of waiting", "晚一點回答的話"), cs, cols)
      buttons(en, b7, qid, cols, ns)

def sections(xs: +List<B.CardSection>, b: SL.VBuf, +cols: Nat) -> SL.VBuf:
  match xs:
    case Nil{}: b
    case Con{B.CSec{title, body}, rest}: sections(rest, add_section(b, title, body, cols), cols)

def detail(+en: Bool, b: SL.VBuf, +cols: Nat, mc: Maybe<&2, B.CardView>) -> SL.VBuf:
  match mc:
    case None{}: SL.push_line(b, SL.SLine{SL.StyDim{}, Bool.pick(String, en, "No details yet.", W.w_context_none())})
    case Some{B.CView{_, _, _, _, Nil{}, None{}}}: SL.push_line(b, SL.SLine{SL.StyDim{}, Bool.pick(String, en, "No details yet.", W.w_context_none())})
    case Some{B.CView{_, _, _, _, xs, mq}}: question(en, sections(xs, b, cols), mq, cols)

def local_notice(en: Bool, +text: String) -> String:
  match en:
    case False{}: text
    case True{}:
      Bool.pick(String, String.eq(text, W.w_refused_sig()), "Sign this answer with an SSH key.",
        Bool.pick(String, String.eq(text, W.w_answered() ++ "yes"), "Answered: yes",
          Bool.pick(String, String.eq(text, W.w_answered() ++ "no"), "Answered: no", text)))

# Never carry a previous answer or signature prompt across a ledger update.
def clear_notice(ui: SL.UiMode) -> SL.UiMode:
  match ui:
    case SL.ModeCard{k, sc, _}: SL.ModeCard{k, sc, ""}
    case u: u

# A follower has no receipt yet. Even the writer can have a rejected append.
def after_answer(en: Bool, ui: SL.UiMode, receipt: Maybe<&2, String>) -> SL.UiMode:
  match ui receipt:
    case SL.ModeCard{k, sc, text} Some{status}:
      failure = Bool.pick(String, en, "Answer not accepted.", "回答未獲接受。")
      SL.ModeCard{k, sc, Bool.pick(String, String.eq(status, "ok"), text, failure)}
    case u _: clear_notice(u)

def answer_notice(+en: Bool, +ui: SL.UiMode, +receipt: Maybe<&2,String>, now: Nat, app: M.AppState) -> SL.UiMode:
  match ui receipt app:
    case SL.ModeCard{k,sc,_} Some{+status} M.AppState{+core,M.CMeta{last,_,_,_},_,_,_,_,_,_}:
      expired = Bool.not(Nat.is_lt(Nat.max(last,now),M.core_sunset(core)))
      note = Bool.pick(String,en,"Answer not accepted. Term expired.","授權已到期，回答未獲接受。")
      explain = Bool.and(Bool.not(String.eq(status,"ok")),expired)
      Bool.pick(SL.UiMode,explain,SL.ModeCard{k,sc,note},after_answer(en,ui,receipt))
    case _ _ _: after_answer(en,ui,receipt)

def card_in(+en: Bool, app: M.AppState, job_key: String, +notice: String, cols: Nat) -> SL.VBuf:
  +b : SL.VBuf = SL.VBuf{Nil{}, Nil{}, Nil{}, 0n}
  intro = Bool.pick(SL.VBuf, String.is_empty(notice), b, SL.push_line(b, SL.SLine{SL.StyWarn{}, local_notice(en, notice)}))
  detail(en, intro, cols, B.card_for(en, app, job_key))

def build_card_vbuf(app: M.AppState, key: String, notice: String, cols: Nat) -> SL.VBuf:
  card_in(False{}, app, key, notice, cols)

def pad_lines(n: Nat, xs: +List<SL.ScreenLine>, +cols: Nat) -> +List<SL.ScreenLine>:
  match n:
    case 0n:
      Nil{}
    case 1n+p:
      match xs:
        case Nil{}:
          Con{SL.clean_line(SL.StyNorm{}, "", cols), pad_lines(p, Nil{}, cols)}
        case Con{SL.SLine{style, text}, t}:
          Con{SL.clean_line(style, text, cols), pad_lines(p, t, cols)}

def shift_hits_cons(vis: Bool, sy0: Nat, sy1: Nat, t: SL.HitTarget, rest: +List<SL.HitRow>) -> +List<SL.HitRow>:
  match vis:
    case True{}:
      Con{SL.HitAt{sy0, sy1, t}, rest}
    case False{}:
      rest

def shift_hits(hs: +List<SL.HitRow>, +scroll: Nat, +max_y: Nat) -> +List<SL.HitRow>:
  match hs:
    case Nil{}:
      Nil{}
    case Con{SL.HitAt{+y0, +y1, t}, rest}:
      visible = Bool.and(Nat.is_le(scroll, y1), Nat.is_lt(y0, Nat.add(scroll, max_y)))
      sy0 = Nat.add(2n, Nat.sub(y0, scroll))
      sy1 = Nat.add(2n, Nat.sub(y1, scroll))
      shift_hits_cons(visible, sy0, sy1, t, shift_hits(rest, scroll, max_y))

def max_scroll(total: Nat, rows: Nat) -> Nat:
  Nat.sub(total, Nat.sub(rows, 1n))

def clamp_scroll(+sc: Nat, total: Nat, rows: Nat) -> Nat:
  +lim = max_scroll(total, rows)
  Bool.pick(Nat, Nat.is_le(sc, lim), sc, lim)

def slice_vbuf(hdr: String, vb: SL.VBuf, scroll: Nat, +cols: Nat, +rows: Nat, with_back: Bool) -> SL.Frame:
  match vb:
    case SL.VBuf{rls, rhs, _, total}:
      +body_h = Nat.sub(rows, 1n)
      +sc = clamp_scroll(scroll, total, rows)
      vls = List.reverse(&2, SL.ScreenLine, rls)
      vis = pad_lines(body_h, List.drop(&2, SL.ScreenLine, vls, sc), cols)
      +shs = shift_hits(List.reverse(&2, SL.HitRow, rhs), sc, body_h)
      hits = Bool.pick(+List<SL.HitRow>, with_back, Con{SL.HitAt{1n, 1n, SL.HitBack{}}, shs}, shs)
      SL.Frame{Con{SL.clean_line(SL.StyHead{}, hdr, cols), vis}, hits, cols, rows}

def list_title(+en: Bool, app: M.AppState) -> String:
  match app:
    case M.AppState{core, _, _, _, _, _, _, _}:
      title = Profile.heading(en)
      stop = Profile.title(en) ++ Bool.pick(String, en, "  [Stopped]", " [已停止]")
      Bool.pick(String, M.core_stopped(core), stop, title)

def card_title(en: Bool, app: M.AppState, +jk: String) -> String:
  match app:
    case M.AppState{_, _, jobs, _, _, _, _, _}:
      Bool.pick(String, en, "← b Back  ", "← b 回清單  ") ++ M.job_name_or(jobs, jk, jk)

def render_in(+en: Bool, +app: M.AppState, ui: SL.UiMode, +cols: Nat, rows: Nat) -> SL.Frame:
  match ui:
    case SL.ModeList{sel, scroll, done_open}:
      vb = SL.from_view(B.view(en, app), cols, sel, done_open)
      slice_vbuf(list_title(en, app), vb, scroll, cols, rows, False{})
    case SL.ModeCard{+jk, scroll, notice}:
      vb = card_in(en, app, jk, notice, cols)
      slice_vbuf(card_title(en, app, jk), vb, scroll, cols, rows, True{})

def render_frame(app: M.AppState, ui: SL.UiMode, cols: Nat, rows: Nat) -> SL.Frame:
  render_in(False{}, app, ui, cols, rows)

# Pure hit-map lookup and tap handling (acts on the drawn hit-map!).
def hit_lookup_chk(hit: Bool, t: SL.HitTarget, rest: Unit -> Maybe<&2, SL.HitTarget>) -> Maybe<&2, SL.HitTarget>:
  match hit:
    case True{}:
      Some{t}
    case False{}:
      rest(Unit{})

def hit_lookup(hs: +List<SL.HitRow>, +y: Nat) -> Maybe<&2, SL.HitTarget>:
  match hs:
    case Nil{}:
      None{}
    case Con{SL.HitAt{y0, y1, t}, rest}:
      hit_lookup_chk(Rule.hit(y0, y1, y), t, _ => hit_lookup(rest, y))

def apply_tap_target(mt: Maybe<&2, SL.HitTarget>, ui: SL.UiMode) -> SL.UiMode:
  match mt:
    case None{}:
      ui
    case Some{SL.HitJob{k}}:
      SL.ModeCard{k, 0n, ""}
    case Some{SL.HitBack{}}:
      SL.ModeList{0n, 0n, False{}}
    case Some{SL.HitToggleDone{}}:
      match ui:
        case SL.ModeList{sel, sc, d}:
          SL.ModeList{sel, sc, Bool.not(d)}
        case other:
          other
    case Some{_}:
      ui

def apply_tap(ui: SL.UiMode, hits: +List<SL.HitRow>, y: Nat) -> SL.UiMode:
  apply_tap_target(hit_lookup(hits, y), ui)

def open_job_of(ui: SL.UiMode) -> Maybe<&2, String>:
  match ui:
    case SL.ModeCard{k, _, _}:
      Some{k}
    case SL.ModeList{_, _, _}:
      None{}

def frame_lines_clean_go(ls: +List<SL.ScreenLine>) -> Bool:
  match ls:
    case Nil{}:
      True{}
    case Con{SL.SLine{_, txt}, t}:
      Bool.and(Bool.not(U.has_ctrl(txt)), frame_lines_clean_go(t))

def frame_lines_clean(f: SL.Frame) -> Bool:
  match f:
    case SL.Frame{ls, _, _, _}:
      frame_lines_clean_go(ls)
