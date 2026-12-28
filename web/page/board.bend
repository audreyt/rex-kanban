# SPDX-License-Identifier: CC0-1.0
import Base
import ../../core/kernel.bend as K
import ../../rules/channel/kernel.bend as Ch
import ../../rules/hold/kernel.bend as Hold
import ../../rules/review/kernel.bend as Review
import ../../src/codec.bend as C
import ../../src/codec_parse.bend as CP
import ../../src/model.bend as M
import ../../src/fold.bend as F
import ../../src/sign_text.bend as ST
import ../../src/inbox_gate.bend as IG
import ../../src/board.bend as B
import ../../src/order.bend as Ord
import ../../src/json.bend as ID
import ../../src/delivery.bend as D
import ../../src/receipts.bend as RS
import ../../src/width.bend as U
import ../../flow/attention/kernel.bend as A

# The browser keeps one FoldAcc and feeds it only the new lines: by law fold_append this is the state of the whole ledger.

def visible_text(s: String) -> String:
  U.visible_text(s)

def approval_lines(s: String) -> +List<String>:
  U.approval_lines(s)

def review_rows(s: String, cells: Nat) -> +List<String>:
  U.wrap_document(s, cells)

def expand_escaped_nl(s: String) -> String:
  U.expand_escaped_nl(s)

def scan_hidden(s: String, found: Bool) -> Bool:
  match s:
    case SNil{}: found
    case SCon{c, tail}: scan_hidden(tail, Bool.or(found, U.is_hidden_char(c)))

def has_hidden(s: String) -> Bool:
  scan_hidden(s, False{})

def start() -> F.FoldAcc:
  F.empty_fold()

def feed(acc: F.FoldAcc, text: String) -> F.FoldAcc:
  F.fold_lines_48(B.split_lines_go(text, SNil{}, Nil{}), acc)

def enc_question(mq: Maybe<&2, B.QuestionView>) -> String:
  match mq:
    case None{}: "null"
    case Some{B.QView{qid, seal, kind, kl, ti, bd, _, dt, rc, wh, mw, cs, ns, _}}:
      ID.jobj(Con{ID.jkv("qid", ID.jnat(qid)),
        Con{ID.jkv("seal", ID.jnat(seal)),
          Con{ID.jkv("kind", ID.jstr(kind)),
            Con{ID.jkv("kindLabel", ID.jstr(kl)),
              Con{ID.jkv("title", ID.jstr(ti)),
                Con{ID.jkv("body", ID.jstr(bd)),
                  Con{ID.jkv("details", ID.jstr(dt)),
                    Con{ID.jkv("recommend", ID.jstr(rc)),
                      Con{ID.jkv("why", ID.jstr(wh)),
                        Con{ID.jkv("meanwhile", ID.jstr(mw)),
                          Con{ID.jkv("cost", ID.jstr(cs)),
                            Con{ID.jkv("needsSig", ID.jbool(ns)), Nil{}}}}}}}}}}}}})

def fields(j: M.JobRec, qs: +List<M.QRec>) -> +List<String>:
  match j:
    case M.JobRec{key, _, st, ask, rep, nxt, M.Times{+upd,+news,seen,prior}, rev, read_rev}:
      +mq = M.q_open_for_job(qs, key)
      Con{ID.jkv("revision", ID.jnat(rev)),
      Con{ID.jkv("seenRevision", ID.jnat(read_rev)),
      Con{ID.jkv("uniqueNews", ID.jbool(Nat.is_lt(prior,news))),
      Con{ID.jkv("state", ID.jstr(st)),
        Con{ID.jkv("asked", ID.jstr(ask)),
          Con{ID.jkv("report", ID.jstr(rep)),
            Con{ID.jkv("next", ID.jstr(nxt)),
              Con{ID.jkv("updatedAt", ID.jnat(upd)),
                Con{ID.jkv("newsAt", ID.jnat(news)),
                  Con{ID.jkv("seenAt", ID.jnat(seen)),
                    Con{ID.jkv("since", ID.jnat(Ord.since(mq, upd))),
                      Con{ID.jkv("waiting", ID.jbool(M.opt_is_some(mq))), Nil{}}}}}}}}}}}}}

def enc_card(c: B.CardView, mj: Maybe<&2, M.JobRec>, qs: +List<M.QRec>, rest: +List<String>) -> +List<String>:
  match c mj:
    case B.CView{key, nm, g, summary, _, mq} Some{j}:
      text = ID.jobj(Con{ID.jkv("key", ID.jstr(key)),
        Con{ID.jkv("name", ID.jstr(nm)),
          Con{ID.jkv("lane", ID.jstr(Ord.name(g))),
            Con{ID.jkv("summary", ID.jstr(summary)),
              Con{ID.jkv("question", enc_question(mq)), fields(j, qs)}}}}})
      Con{text, rest}
    case _ None{}: rest

def enc_cards(cs: +List<B.CardView>, +jobs: +Map<&2, M.JobRec>, +qs: +List<M.QRec>, rest: +List<String>) -> +List<String>:
  match cs:
    case Nil{}: rest
    case Con{+c, t}:
      match c:
        case B.CView{k, _, _, _, _, _}: enc_card(c, M.get_job(jobs, k), qs, enc_cards(t, jobs, qs, rest))

def enc_groups(gs: +List<B.GroupView>, +jobs: +Map<&2, M.JobRec>, +qs: +List<M.QRec>) -> +List<String>:
  match gs:
    case Nil{}: Nil{}
    case Con{B.GView{_, _, _, _, cs}, t}: enc_cards(cs, jobs, qs, enc_groups(t, jobs, qs))

def groups_of(view: B.BoardView) -> +List<B.GroupView>:
  match view:
    case B.BView{_, _, _, _, _, groups}: groups

def risk_name(r: Ch.RiskLevel) -> String:
  match r:
    case Ch.RlLocal{}: "local"
    case Ch.RlProtected{}: "protected"
    case Ch.RlUnknown{}: "unknown"

def enc_hold_state(st: Hold.HoldState) -> +List<String>:
  match st:
    case Hold.HNone{}:
      Con{ID.jkv("state", ID.jstr("none")), Nil{}}
    case Hold.HPending{r_at, dly}:
      Con{ID.jkv("state", ID.jstr("pending")),
        Con{ID.jkv("receivedAt", ID.jnat(r_at)),
          Con{ID.jkv("delay", ID.jnat(dly)), Nil{}}}}
    case Hold.HShown{s_at, dly}:
      Con{ID.jkv("state", ID.jstr("shown")),
        Con{ID.jkv("shownAt", ID.jnat(s_at)),
          Con{ID.jkv("delay", ID.jnat(dly)), Nil{}}}}
    case Hold.HWithdrawn{}:
      Con{ID.jkv("state", ID.jstr("withdrawn")), Nil{}}
    case Hold.HEffective{s_at, dly, at}:
      Con{ID.jkv("state", ID.jstr("effective")),
        Con{ID.jkv("shownAt", ID.jnat(s_at)),
          Con{ID.jkv("delay", ID.jnat(dly)),
            Con{ID.jkv("at", ID.jnat(at)), Nil{}}}}}

def enc_holds(hs: +List<M.HoldRec>) -> +List<String>:
  match hs:
    case Nil{}: Nil{}
    case Con{M.HoldRec{hid, op, qid, sl, rev, ctx, txt, st}, t}:
      item = ID.jobj(Con{ID.jkv("holdEid", ID.jstr(hid)),
        Con{ID.jkv("op", ID.jstr(op)),
          Con{ID.jkv("qid", ID.jnat(qid)),
            Con{ID.jkv("seal", ID.jnat(sl)),
              Con{ID.jkv("cardRev", ID.jnat(rev)),
                Con{ID.jkv("contextSha256", ID.jstr(ctx)),
                  Con{ID.jkv("signText", ID.jstr(txt)), enc_hold_state(st)}}}}}}})
      Con{item, enc_holds(t)}

def board_json(acc: F.FoldAcc) -> String:
  match acc:
    case F.FoldAcc{ln, bad, +app, _}:
      match app:
        case M.AppState{+core, M.CMeta{la, sl, _, _, bid, +pol}, jobs, order, qs, _, _, _}:
          groups = groups_of(B.build_board(app))
          ID.jobj(Con{ID.jkv("lines", ID.jnat(ln)),
            Con{ID.jkv("unreadable", ID.jnat(bad)),
              Con{ID.jkv("boardId", ID.jstr(bid)),
                Con{ID.jkv("lastAt", ID.jnat(la)),
                  Con{ID.jkv("stopLine", ID.jnat(sl)),
                    Con{ID.jkv("sunset", ID.jnat(M.core_sunset(core))),
                      Con{ID.jkv("stopped", ID.jbool(M.core_stopped(core))),
                        Con{ID.jkv("boardFloor", ID.jstr(risk_name(M.policy_board_floor(pol)))),
                          Con{ID.jkv("holds", ID.jarr(enc_holds(M.policy_holds(pol)))),
                            Con{ID.jkv("signers", ID.jstr(M.policy_signers(pol))),
                              Con{ID.jkv("keys", ID.jstr_list(order)),
                                Con{ID.jkv("jobs", ID.jarr(enc_groups(groups, jobs, qs))), Nil{}}}}}}}}}}}}})

def cons_event(mev: Maybe<&2, C.LedgerEvent>, rest: +List<String>) -> +List<String>:
  match mev:
    case Some{C.EvJob{ts, _, k, _, st, _, rep, _}}:
      Con{ID.jobj(Con{ID.jkv("at", ID.jnat(ts)),
        Con{ID.jkv("key", ID.jstr(k)),
          Con{ID.jkv("state", ID.jstr(st)),
            Con{ID.jkv("report", ID.jstr(rep)), Nil{}}}}}), rest}
    case _: rest

def enc_events(lines: +List<String>) -> +List<String>:
  match lines:
    case Nil{}: Nil{}
    case Con{h, t}: cons_event(CP.parse_line_48(h), enc_events(t))

def history_json(text: String) -> String:
  ID.jarr(enc_events(B.split_lines_go(text, SNil{}, Nil{})))

def history_item(d: A.Dispatch, ev: C.LedgerEvent, rest: +List<String>) -> +List<String>:
  match d ev:
    case A.Skip{} _: rest
    case _ C.EvSetup{t,_,_}: Con{ID.jobj([ID.jkv("setup",ID.jnat(t))]),rest}
    case _ C.EvClockReset{_,_,t}: Con{ID.jobj([ID.jkv("reset",ID.jnat(t))]),rest}
    case _ other: cons_event(Some{other},rest)

def delta_item(ev: Maybe<&2, C.LedgerEvent>, +ix: RS.Index, tail: RS.Index -> +List<String>) -> +List<String>:
  match ev:
    case None{}: tail(ix)
    case Some{+event}:
      +id = C.ev_eid(event)
      history_item(A.dispatch(RS.recorded(ix,id)),event,tail(RS.record(ix,id)))

def delta(lines: +List<String>, ix: RS.Index) -> +List<String>:
  match lines:
    case Nil{}: Nil{}
    case Con{h,t}: delta_item(CP.parse_line_48(h),ix,seen => delta(t,seen))

def history_delta(acc: F.FoldAcc, text: String) -> String:
  match acc:
    case F.FoldAcc{_,_,_,ix}: ID.jarr(delta(B.split_lines_go(text,SNil{},Nil{}),ix))

# Inbox lines and signed texts for the server. The writer stamps every line with its own clock, so the time here is 0.

def job_line(eid: String, key: String, name: String, state: String, asked: String, report: String, next: String) -> String:
  C.format_line(C.EvJob{0n, eid, key, name, state, asked, report, next})

def note_line(eid: String, key: String, title: String, parent: String, source: String, body: String) -> String:
  C.format_line(C.EvOwnerNote{0n, eid, key, title, parent, source, body})

def enc_note(mev: Maybe<&2, C.LedgerEvent>) -> String:
  match mev:
    case Some{C.EvOwnerNote{ts, eid, k, ti, par, src, bd}}:
      ID.jobj(Con{ID.jkv("at", ID.jnat(ts)),
        Con{ID.jkv("eid", ID.jstr(eid)),
          Con{ID.jkv("key", ID.jstr(k)),
            Con{ID.jkv("title", ID.jstr(ti)),
              Con{ID.jkv("parent", ID.jstr(par)),
                Con{ID.jkv("source", ID.jstr(src)),
                  Con{ID.jkv("body", ID.jstr(bd)), Nil{}}}}}}}})
    case _: ""

def parse_note_json(line: String) -> String:
  enc_note(CP.parse_line_48(line))

def seen_line(eid: String, key: String, revision: Nat) -> String:
  D.seen_if(eid,key,revision)

def dismiss_line(eid: String, qid: Nat) -> String:
  C.format_line(C.EvDismiss{0n, eid, qid})

def hold_cancel_line(eid: String, hold_eid: String, reason: String) -> String:
  C.format_line(C.EvHoldCancel{0n, eid, hold_eid, reason})

def stop_line(eid: String) -> String:
  C.format_line(C.EvStop{0n, eid})

def matches_view_str(given: Nat, +live: Nat, shown: Nat, seal: Nat, shown_rev: Nat, live_rev: Nat, shown_ctx: String, live_ctx: String) -> Bool:
  M.match_view_str(given, live, live, shown, seal, shown_rev, live_rev, shown_ctx, live_ctx)

def answer_line(eid: String, qid: Nat, seal: Nat, choice: String) -> String:
  C.format_line(C.EvAnswer{0n, eid, qid, seal, choice, False{}})

def signed_answer_line(eid: String, qid: Nat, choice: String, file: String) -> String:
  IG.format_sig_answer(0n, eid, qid, choice, file)

def signed_answer_bound_line(eid: String, qid: Nat, card_rev: Nat, expires: Nat, choice: String, file: String) -> String:
  IG.format_sig_answer_bound(0n, eid, qid, card_rev, expires, choice, file)

def signed_renew_line(eid: String, sunset: Nat, file: String) -> String:
  IG.format_sig_renew(0n, eid, sunset, file)

def signed_renew_bound_line(eid: String, sunset: Nat, expires: Nat, file: String) -> String:
  IG.format_sig_renew_bound(0n, eid, sunset, expires, file)

def signed_resume_bound_line(eid: String, stop_line: Nat, expires: Nat, file: String) -> String:
  IG.format_sig_resume_bound(0n, eid, stop_line, expires, file)

def signed_clock_reset_bound_line(eid: String, target: Nat, expires: Nat, file: String) -> String:
  IG.format_sig_clock_reset_bound(0n, eid, target, expires, file)

def open_text_view(+bid: String, mq: Maybe<&2, M.QRec>, jobs: +Map<&2, M.JobRec>, choice: String, ctx_sha: String, context: String, nonce: String, expires: Nat) -> String:
  match mq:
    case Some{+q}:
      match q:
        case M.QRec{_, _, _, _, jk, _, _, _, _, _, _, _, _, _, _}:
          Bool.pick(String, Bool.and(Bool.not(String.is_empty(bid)), M.q_is_open(q)),
            ST.approval(bid, q, choice, ST.card_snap_of(M.get_job(jobs, jk), ctx_sha), context, nonce, expires), "")
    case None{}: ""

def answer_text(acc: F.FoldAcc, qid: Nat, choice: String) -> String:
  match acc:
    case F.FoldAcc{_, _, M.AppState{_, M.CMeta{_, _, _, _, bid, _}, jobs, _, qs, _, _, _}, _}:
      open_text_view(bid, M.q_find(qs, qid), jobs, choice, "none", "", "", 0n)

def answer_text_bound(acc: F.FoldAcc, qid: Nat, choice: String, ctx_sha: String, context: String, nonce: String, expires: Nat) -> String:
  match acc:
    case F.FoldAcc{_, _, M.AppState{_, M.CMeta{_, _, _, _, bid, _}, jobs, _, qs, _, _, _}, _}:
      open_text_view(bid, M.q_find(qs, qid), jobs, choice, ctx_sha, context, nonce, expires)

def advance(seen: Nat, top: Nat, bottom: Nat) -> Nat:
  Review.advance(seen, top, bottom)

def complete(total: Nat, seen: Nat, fits: Bool) -> Bool:
  Review.complete(total, seen, fits)

def stream_slot(phone: Bool, desktop: Nat, mobile: Nat, own: Nat) -> Bool:
  Review.stream_slot(phone, desktop, mobile, own)

def phone_ready(socket: Bool, port: Bool) -> Bool:
  Review.phone_ready(socket, port)

def is_answer(choice: Bool, reply: Bool, legacy: Bool) -> Bool:
  Review.is_answer(choice, reply, legacy)

def renew_text(acc: F.FoldAcc, sunset: Nat) -> String:
  match acc:
    case F.FoldAcc{_, _, M.AppState{core, M.CMeta{_, _, rseq, _, +bid, _}, _, _, _, _, _, _}, _}:
      Bool.pick(String, String.is_empty(bid), "", ST.sign_text_renew(bid, rseq, M.core_sunset(core), sunset, "", 0n))

def renew_text_bound(acc: F.FoldAcc, sunset: Nat, nonce: String, expires: Nat) -> String:
  match acc:
    case F.FoldAcc{_, _, M.AppState{core, M.CMeta{_, _, rseq, _, +bid, _}, _, _, _, _, _, _}, _}:
      Bool.pick(String, String.is_empty(bid), "", ST.sign_text_renew(bid, rseq, M.core_sunset(core), sunset, nonce, expires))

def resume_text_bound(acc: F.FoldAcc, nonce: String, expires: Nat) -> String:
  match acc:
    case F.FoldAcc{_, _, M.AppState{core, M.CMeta{_, +sl, _, _, +bid, _}, _, _, _, _, _, _}, _}:
      ok = Bool.and(Bool.not(String.is_empty(bid)), Bool.and(M.core_stopped(core), Nat.is_lt(0n, sl)))
      Bool.pick(String, ok, ST.sign_text_resume(bid, sl, nonce, expires), "")

def clock_reset_text_bound(acc: F.FoldAcc, target: Nat, nonce: String, expires: Nat) -> String:
  match acc:
    case F.FoldAcc{_, _, M.AppState{_, M.CMeta{la, _, _, cseq, +bid, _}, _, _, _, _, _, _}, _}:
      Bool.pick(String, String.is_empty(bid), "", ST.sign_text_clock_reset(bid, cseq, la, target, nonce, expires))

def map_str(p: Map<&2, String> & String) -> String:
  match p:
    case (_, v): v

# "" while the writer has not taken the line, then ok, denied or refused, with the reason after a tab.
def outcome(acc: F.FoldAcc, +eid: String) -> String:
  match acc:
    case F.FoldAcc{_, _, M.AppState{_, _, _, _, _, se, _, rej}, _}:
      map_str(Map.get(String, "", se, eid)) ++ "\t" ++ map_str(Map.get(String, "", rej, eid))
