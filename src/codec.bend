# SPDX-License-Identifier: CC0-1.0
import Base
import ./escape.bend as E
import ./scan.bend as S

# Pure human-readable append-only ledger & inbox record definitions + formatter.

type LedgerEvent is Data:
  EvSetup{ts: Nat, eid: String, sunset: Nat}
  EvBoardId{ts: Nat, eid: String, board_id: String}
  EvOwnerNote{ts: Nat, eid: String, key: String, title: String, parent: String, source: String, body: String}
  EvJob{ts: Nat, eid: String, key: String, name: String, state: String, asked: String, report: String, next_step: String}
  EvAsk{ts: Nat, eid: String, job_key: String, kind: String, title: String, body: String, details: String, rec: String, why: String, meanwhile: String, cost: String}
  EvReplace{ts: Nat, eid: String, old_qid: Nat, kind: String, title: String, body: String, details: String, rec: String, why: String, meanwhile: String, cost: String}
  EvAnswer{ts: Nat, eid: String, qid: Nat, seal: Nat, choice: String, signed: Bool}
  EvDismiss{ts: Nat, eid: String, qid: Nat}
  EvWithdraw{ts: Nat, eid: String, qid: Nat, reason: Nat}
  EvSeen{ts: Nat, eid: String, job_key: String}
  EvStop{ts: Nat, eid: String}
  EvResume{ts: Nat, eid: String}
  EvRenew{ts: Nat, eid: String, sunset: Nat}
  EvClockReset{ts: Nat, eid: String, target: Nat}
  EvReject{ts: Nat, eid: String, reason: String}
  EvPolicy{ts: Nat, eid: String, scope: String, key: String, level: String}
  EvHoldStart{ts: Nat, eid: String, op: String, qid: Nat, seal: Nat, card_rev: Nat, ctx_sha: String, delay: Nat, sign_text: String}
  EvHoldShown{ts: Nat, eid: String, hold_eid: String, has_tty: Bool, total_lines: Nat, bottom_shown: Nat}
  EvHoldCancel{ts: Nat, eid: String, hold_eid: String, reason: String}
  EvHoldCommit{ts: Nat, eid: String, hold_eid: String}

def tab() -> String:
  SCon{Chr{9}, SNil{}}

def f_str(s: String, rest: String) -> String:
  S.encode(s) ++ tab() ++ rest

def f_nat(n: Nat, rest: String) -> String:
  E.show_nat(n) ++ tab() ++ rest

def f_bool(b: Bool, rest: String) -> String:
  E.show_bool(b) ++ tab() ++ rest

def f_head(tag: String, ts: Nat, eid: String, body: String) -> String:
  tag ++ tab() ++ f_nat(ts, f_str(eid, body))

def format_line(ev: LedgerEvent) -> String:
  match ev:
    case EvSetup{ts, eid, sun}:
      f_head("setup", ts, eid, f_nat(sun, "."))
    case EvBoardId{ts, eid, bid}:
      f_head("board", ts, eid, f_str(bid, "."))
    case EvOwnerNote{ts, eid, k, ti, par, src, bd}:
      f_head("note", ts, eid, f_str(k, f_str(ti, f_str(par, f_str(src, f_str(bd, "."))))))
    case EvJob{ts, eid, k, nm, st, ask, rep, nxt}:
      f_head("job", ts, eid,
        f_str(k, f_str(nm, f_str(st, f_str(ask, f_str(rep, f_str(nxt, ".")))))))
    case EvAsk{ts, eid, jk, kd, ti, bd, dt, rc, wh, mw, cs}:
      f_head("ask", ts, eid,
        f_str(jk, f_str(kd, f_str(ti, f_str(bd, f_str(dt, f_str(rc, f_str(wh, f_str(mw, f_str(cs, "."))))))))))
    case EvReplace{ts, eid, oq, kd, ti, bd, dt, rc, wh, mw, cs}:
      f_head("replace", ts, eid,
        f_nat(oq, f_str(kd, f_str(ti, f_str(bd, f_str(dt, f_str(rc, f_str(wh, f_str(mw, f_str(cs, "."))))))))))
    case EvAnswer{ts, eid, q, sl, ch, sg}:
      f_head("answer", ts, eid, f_nat(q, f_nat(sl, f_str(ch, f_bool(sg, ".")))))
    case EvDismiss{ts, eid, q}:
      f_head("dismiss", ts, eid, f_nat(q, "."))
    case EvWithdraw{ts, eid, q, r}:
      f_head("withdraw", ts, eid, f_nat(q, f_nat(r, ".")))
    case EvSeen{ts, eid, jk}:
      f_head("seen", ts, eid, f_str(jk, "."))
    case EvStop{ts, eid}:
      f_head("stop", ts, eid, ".")
    case EvResume{ts, eid}:
      f_head("resume", ts, eid, ".")
    case EvRenew{ts, eid, sun}:
      f_head("renew", ts, eid, f_nat(sun, "."))
    case EvClockReset{ts, eid, tgt}:
      f_head("clock_reset", ts, eid, f_nat(tgt, "."))
    case EvReject{ts, eid, r}:
      f_head("reject", ts, eid, f_str(r, "."))
    case EvPolicy{ts, eid, sc, k, lv}:
      f_head("policy", ts, eid, f_str(sc, f_str(k, f_str(lv, "."))))
    case EvHoldStart{ts, eid, op, q, sl, rev, ctx, dly, txt}:
      f_head("hold_start", ts, eid, f_str(op, f_nat(q, f_nat(sl, f_nat(rev, f_str(ctx, f_nat(dly, f_str(txt, "."))))))))
    case EvHoldShown{ts, eid, hid, tty, tot, bot}:
      f_head("hold_shown", ts, eid, f_str(hid, f_bool(tty, f_nat(tot, f_nat(bot, ".")))))
    case EvHoldCancel{ts, eid, hid, r}:
      f_head("hold_cancel", ts, eid, f_str(hid, f_str(r, ".")))
    case EvHoldCommit{ts, eid, hid}:
      f_head("hold_commit", ts, eid, f_str(hid, "."))

# Pull helpers for parser (shared by codec_parse.bend and proofs).
type Pull<a, -A: Kind(a)> is Kind(a):
  PNone{}
  POk{val: A, rest: String}

def pull_str_u(m: Maybe<&2, String>, rest: String) -> Pull<&2, String>:
  match m:
    case None{}:
      PNone{}
    case Some{v}:
      POk{v, rest}

def pull_str_sp(sp: E.SplitRes) -> Pull<&2, String>:
  match sp:
    case E.SpNone{}:
      PNone{}
    case E.SpOk{raw, rest}:
      pull_str_u(S.decode(raw), rest)

def pull_str(s: String) -> Pull<&2, String>:
  pull_str_sp(S.field(s))

def pull_nat_r(m: Maybe<&2, Nat>, rest: String) -> Pull<&2, Nat>:
  match m:
    case None{}:
      PNone{}
    case Some{n}:
      POk{n, rest}

def pull_nat_sp(sp: E.SplitRes) -> Pull<&2, Nat>:
  match sp:
    case E.SpNone{}:
      PNone{}
    case E.SpOk{raw, rest}:
      pull_nat_r(E.read_nat(raw), rest)

def pull_nat(s: String) -> Pull<&2, Nat>:
  pull_nat_sp(S.field(s))

def pull_nat_sp48(sp: E.SplitRes) -> Pull<&2, Nat>:
  match sp:
    case E.SpNone{}:
      PNone{}
    case E.SpOk{raw, rest}:
      pull_nat_r(E.read_nat_48(raw), rest)

def pull_nat_48(s: String) -> Pull<&2, Nat>:
  pull_nat_sp48(S.field(s))

def pull_bool_r(m: Maybe<&2, Bool>, rest: String) -> Pull<&2, Bool>:
  match m:
    case None{}:
      PNone{}
    case Some{b}:
      POk{b, rest}

def pull_bool_sp(sp: E.SplitRes) -> Pull<&2, Bool>:
  match sp:
    case E.SpNone{}:
      PNone{}
    case E.SpOk{raw, rest}:
      pull_bool_r(E.read_bool(raw), rest)

def pull_bool(s: String) -> Pull<&2, Bool>:
  pull_bool_sp(S.field(s))

def fin_ev(rest: String, ev: LedgerEvent) -> Maybe<&2, LedgerEvent>:
  Bool.pick(Maybe<&2, LedgerEvent>, String.eq(rest, "."), Some{ev}, None{})

def ev_eid(ev: LedgerEvent) -> String:
  match ev:
    case EvSetup{_, e, _}: e
    case EvBoardId{_, e, _}: e
    case EvOwnerNote{_, e, _, _, _, _, _}: e
    case EvJob{_, e, _, _, _, _, _, _}: e
    case EvAsk{_, e, _, _, _, _, _, _, _, _, _}: e
    case EvReplace{_, e, _, _, _, _, _, _, _, _, _}: e
    case EvAnswer{_, e, _, _, _, _}: e
    case EvDismiss{_, e, _}: e
    case EvWithdraw{_, e, _, _}: e
    case EvSeen{_, e, _}: e
    case EvStop{_, e}: e
    case EvResume{_, e}: e
    case EvRenew{_, e, _}: e
    case EvClockReset{_, e, _}: e
    case EvReject{_, e, _}: e
    case EvPolicy{_, e, _, _, _}: e
    case EvHoldStart{_, e, _, _, _, _, _, _, _}: e
    case EvHoldShown{_, e, _, _, _, _}: e
    case EvHoldCancel{_, e, _, _}: e
    case EvHoldCommit{_, e, _}: e
