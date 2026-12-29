# SPDX-License-Identifier: CC0-1.0
import Base
import ../core/kernel.bend as K
import ./codec.bend as C
import ./codec_parse.bend as CP
import ./model.bend as M
import ./fold_ops.bend as O
import ./receipts.bend as RS
import ../flow/attention/kernel.bend as A

# Pure ledger fold: FoldAcc tracks physical line_no (for seal & stop_line), bad_lines, and AppState.

def apply_job_res(c: K.State, cm: M.ClockMeta, eid: String, u: O.UpsertRes, qs: +List<M.QRec>, se: +Map<&2, String>, eq: +Map<&2, Nat>, rej: +Map<&2, String>) -> M.AppState:
  match u:
    case O.URes{jobs2, order2}:
      M.AppState{c, cm, jobs2, order2, qs, Map.set(&2, String, se, eid, "ok"), eq, rej}

def apply_event(+app: M.AppState, line_no: Nat, ev: C.LedgerEvent) -> M.AppState:
  match app:
    case M.AppState{+c, M.CMeta{+la, +sl_cur, +rseq, +cseq, +bid, +pol}, jobs, order, +qs, se, eq, rej}:
      match ev:
        case C.EvSetup{raw_ts, eid, sun}:
          +ts = O.clamp_now(raw_ts, la)
          M.AppState{O.apply_setup(c, ts, sun), M.CMeta{ts, 0n, 0n, 0n, bid, pol}, jobs, order, qs, Map.set(&2, String, se, eid, "ok"), eq, rej}
        case C.EvBoardId{raw_ts, eid, new_bid}:
          +ts = O.clamp_now(raw_ts, la)
          bid2 = Bool.pick(String, String.is_empty(bid), new_bid, bid)
          M.AppState{c, M.CMeta{ts, sl_cur, rseq, cseq, bid2, pol}, jobs, order, qs, Map.set(&2, String, se, eid, "ok"), eq, rej}
        case C.EvOwnerNote{raw_ts, eid, k, ti, +par, src, bd}:
          +ts = O.clamp_now(raw_ts, la)
          nxt = Bool.pick(String, String.is_empty(par), "", "Card: " ++ par)
          apply_job_res(c, M.CMeta{ts, sl_cur, rseq, cseq, bid, pol}, eid, O.upsert_job(jobs, order, k, ti, "stopped", bd, src, nxt, ts), qs, se, eq, rej)
        case C.EvJob{raw_ts, eid, +k, nm, st, ask, rep, nxt}:
          +ts = O.clamp_now(raw_ts, la)
          c2 = O.amend_open_qs(qs, c, k, ts)
          apply_job_res(c2, M.CMeta{ts, sl_cur, rseq, cseq, bid, pol}, eid, O.upsert_job(jobs, order, k, nm, st, ask, rep, nxt, ts), qs, se, eq, rej)
        case C.EvAsk{raw_ts, eid, jk, kd, ti, bd, dt, rc, wh, mw, cs}:
          +ts = O.clamp_now(raw_ts, la)
          O.apply_ask(app, ts, eid, line_no, jk, kd, ti, bd, dt, rc, wh, mw, cs)
        case C.EvReplace{raw_ts, eid, oq, kd, ti, bd, dt, rc, wh, mw, cs}:
          +ts = O.clamp_now(raw_ts, la)
          O.apply_replace(app, ts, eid, line_no, oq, kd, ti, bd, dt, rc, wh, mw, cs)
        case C.EvAnswer{raw_ts, eid, +qid, +sl, +ch, +sg}:
          +ts = O.clamp_now(raw_ts, la)
          O.apply_answer_res(app, eid, qid, ch, sg, ts, O.try_answer(app, qid, sl, ch, sg, ts))
        case C.EvDismiss{raw_ts, eid, qid}:
          O.apply_dismiss(app, O.clamp_now(raw_ts, la), eid, qid)
        case C.EvWithdraw{raw_ts, eid, qid, r}:
          O.apply_withdraw(app, O.clamp_now(raw_ts, la), eid, qid, r)
        case C.EvSeen{raw_ts, eid, jk}:
          +ts = O.clamp_now(raw_ts, la)
          M.AppState{c, M.CMeta{ts, sl_cur, rseq, cseq, bid, pol}, O.mark_seen_job(jobs, jk, ts), order, qs, Map.set(&2, String, se, eid, "ok"), eq, rej}
        case C.EvStop{raw_ts, eid}:
          +ts = O.clamp_now(raw_ts, la)
          c2 = O.core_step_state(K.step(c, K.Brake{0n, K.Stop{}}))
          sl2 = Bool.pick(Nat, Nat.is_eq(sl_cur, 0n), line_no, sl_cur)
          M.AppState{c2, M.CMeta{ts, sl2, rseq, cseq, bid, pol}, jobs, order, qs, Map.set(&2, String, se, eid, "ok"), eq, rej}
        case C.EvResume{raw_ts, eid}:
          +ts = O.clamp_now(raw_ts, la)
          c2 = O.core_step_state(K.step(c, K.Owner{0n, O.core_next(c), ts, K.Resume{}}))
          M.AppState{c2, M.CMeta{ts, 0n, rseq, cseq, bid, pol}, jobs, order, qs, Map.set(&2, String, se, eid, "ok"), eq, rej}
        case C.EvRenew{raw_ts, eid, sun}:
          +ts = O.clamp_now(raw_ts, la)
          c2 = O.core_step_state(K.step(c, K.Owner{0n, O.core_next(c), ts, K.Renew{sun}}))
          M.AppState{c2, M.CMeta{ts, sl_cur, 1n+rseq, cseq, bid, pol}, jobs, order, qs, Map.set(&2, String, se, eid, "ok"), eq, rej}
        case C.EvClockReset{raw_ts, eid, target}:
          ts = O.clamp_now(raw_ts, la)
          c2 = O.apply_clock_reset(c, ts)
          M.AppState{c2, M.CMeta{target, sl_cur, rseq, 1n+cseq, bid, pol}, jobs, order, qs, Map.set(&2, String, se, eid, "ok"), eq, rej}
        case C.EvReject{raw_ts, +eid, r}:
          +ts = O.clamp_now(raw_ts, la)
          M.AppState{c, M.CMeta{ts, sl_cur, rseq, cseq, bid, pol}, jobs, order, qs, Map.set(&2, String, se, eid, "refused"), eq, Map.set(&2, String, rej, eid, r)}
        case C.EvPolicy{raw_ts, eid, sc, k, lv}:
          O.apply_policy(app, O.clamp_now(raw_ts, la), eid, sc, k, lv)
        case C.EvHoldStart{raw_ts, eid, op, qid, sl, rev, ctx, dly, txt}:
          O.apply_hold_start(app, O.clamp_now(raw_ts, la), eid, op, qid, sl, rev, ctx, dly, txt)
        case C.EvHoldShown{raw_ts, eid, hid, tty, tot, bot}:
          O.apply_hold_shown(app, O.clamp_now(raw_ts, la), eid, hid, tty, tot, bot)
        case C.EvHoldCancel{raw_ts, eid, hid, rsn}:
          O.apply_hold_cancel(app, O.clamp_now(raw_ts, la), eid, hid, rsn)
        case C.EvHoldCommit{raw_ts, eid, hid}:
          O.apply_hold_commit(app, O.clamp_now(raw_ts, la), eid, hid)

type FoldAcc is Data:
  FoldAcc{line_no: Nat, bad_lines: Nat, app: M.AppState, receipts: RS.Index}

def empty_fold() -> FoldAcc:
  FoldAcc{0n, 0n, M.empty_app(), RS.EmptyIndex{}}

def fold_app(acc: FoldAcc) -> M.AppState:
  match acc:
    case FoldAcc{_, _, app, _}: app

def fold_line_no(acc: FoldAcc) -> Nat:
  match acc:
    case FoldAcc{ln, _, _, _}: ln

def fold_bad(acc: FoldAcc) -> Nat:
  match acc:
    case FoldAcc{_, bad, _, _}: bad

def record_damage(app: M.AppState, line_no: Nat) -> M.AppState:
  match app:
    case M.AppState{c, M.CMeta{la, +sl_cur, rseq, cseq, bid, pol}, jobs, order, qs, se, eq, rej}:
      c2 = O.core_step_state(K.step(c, K.Brake{0n, K.Stop{}}))
      sl2 = Bool.pick(Nat, Nat.is_eq(sl_cur, 0n), line_no, sl_cur)
      M.AppState{c2, M.CMeta{la, sl2, rseq, cseq, bid, M.inc_bad_lines(pol)}, jobs, order, qs, se, eq, rej}

def apply_once(d: A.Dispatch, app: M.AppState, line: Nat, ev: C.LedgerEvent) -> M.AppState:
  match d:
    case A.Skip{}: app
    case A.Apply{}: apply_event(app, line, ev)

def fold_parsed(acc: FoldAcc, parsed: Maybe<&2, C.LedgerEvent>) -> FoldAcc:
  match acc parsed:
    case FoldAcc{+ln, bad, app, seen} None{}:
      FoldAcc{1n+ln, 1n+bad, record_damage(app, 1n+ln), seen}
    case FoldAcc{+ln, bad, app, +seen} Some{+ev}:
      +eid = C.ev_eid(ev)
      d = A.dispatch(RS.recorded(seen, eid))
      FoldAcc{1n+ln, bad, apply_once(d, app, 1n+ln, ev), RS.record(seen, eid)}

def fold_line(acc: FoldAcc, line: String) -> FoldAcc:
  fold_parsed(acc, CP.parse_line(line))

def fold_line_48(acc: FoldAcc, line: String) -> FoldAcc:
  fold_parsed(acc, CP.parse_line_48(line))

def fold_lines(lines: +List<String>, acc: FoldAcc) -> FoldAcc:
  match lines:
    case Nil{}: acc
    case Con{h, t}: fold_lines(t, fold_line(acc, h))

def fold_lines_48(lines: +List<String>, acc: FoldAcc) -> FoldAcc:
  match lines:
    case Nil{}: acc
    case Con{h, t}: fold_lines_48(t, fold_line_48(acc, h))

def recorded(acc: FoldAcc, key: String) -> Bool:
  match acc:
    case FoldAcc{_, _, _, seen}: RS.recorded(seen, key)
