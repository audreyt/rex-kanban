# SPDX-License-Identifier: CC0-1.0
import Base
import ./escape.bend as E
import ./codec.bend as C
import ./codec_parse.bend as CP
import ./scan.bend as S

# Pure untrusted inbox admission door and signed-request parser (zero IO).
# admit_inbox stamps every admitted event with kanban's own clock `now` (ignoring any
# timestamp in the inbox line) and NEVER yields a privileged event.

def ev_ts(ev: C.LedgerEvent) -> Nat:
  match ev:
    case C.EvSetup{t, _, _}: t
    case C.EvJob{t, _, _, _, _, _, _, _}: t
    case C.EvAsk{t, _, _, _, _, _, _, _, _, _, _}: t
    case C.EvReplace{t, _, _, _, _, _, _, _, _, _, _}: t
    case C.EvAnswer{t, _, _, _, _, _}: t
    case C.EvDismiss{t, _, _}: t
    case C.EvWithdraw{t, _, _, _}: t
    case C.EvSeen{t, _, _}: t
    case C.EvStop{t, _}: t
    case C.EvResume{t, _}: t
    case C.EvRenew{t, _, _}: t
    case C.EvClockReset{t, _, _}: t
    case C.EvReject{t, _, _}: t

def stamp_ev(now: Nat, ev: C.LedgerEvent) -> C.LedgerEvent:
  match ev:
    case C.EvSetup{_, eid, sun}: C.EvSetup{now, eid, sun}
    case C.EvJob{_, eid, k, nm, st, ask, rep, nxt}: C.EvJob{now, eid, k, nm, st, ask, rep, nxt}
    case C.EvAsk{_, eid, jk, kd, ti, bd, dt, rc, wh, mw, cs}: C.EvAsk{now, eid, jk, kd, ti, bd, dt, rc, wh, mw, cs}
    case C.EvReplace{_, eid, oq, kd, ti, bd, dt, rc, wh, mw, cs}: C.EvReplace{now, eid, oq, kd, ti, bd, dt, rc, wh, mw, cs}
    case C.EvAnswer{_, eid, q, sl, ch, sg}: C.EvAnswer{now, eid, q, sl, ch, sg}
    case C.EvDismiss{_, eid, q}: C.EvDismiss{now, eid, q}
    case C.EvWithdraw{_, eid, q, r}: C.EvWithdraw{now, eid, q, r}
    case C.EvSeen{_, eid, jk}: C.EvSeen{now, eid, jk}
    case C.EvStop{_, eid}: C.EvStop{now, eid}
    case C.EvResume{_, eid}: C.EvResume{now, eid}
    case C.EvRenew{_, eid, sun}: C.EvRenew{now, eid, sun}
    case C.EvClockReset{_, eid, tgt}: C.EvClockReset{now, eid, tgt}
    case C.EvReject{_, eid, r}: C.EvReject{now, eid, r}

def is_privileged_ev(ev: C.LedgerEvent) -> Bool:
  match ev:
    case C.EvSetup{_, _, _}: True{}
    case C.EvAnswer{_, _, _, _, _, True{}}: True{}
    case C.EvRenew{_, _, _}: True{}
    case C.EvResume{_, _}: True{}
    case C.EvClockReset{_, _, _}: True{}
    case C.EvReject{_, _, _}: True{}
    case _: False{}

def admit_parsed(now: Nat, mev: Maybe<&2, C.LedgerEvent>) -> Maybe<&2, C.LedgerEvent>:
  match mev:
    case None{}: None{}
    case Some{+ev}:
      Bool.pick(Maybe<&2, C.LedgerEvent>, is_privileged_ev(ev), None{}, Some{stamp_ev(now, ev)})

def admit_inbox(now: Nat, line: String) -> Maybe<&2, C.LedgerEvent>:
  admit_parsed(now, CP.parse_line(line))

# Signed requests carry NO timestamp: kanban supplies its own clock at commit time.
type SignedReq is Data:
  SrAnswer{eid: String, qid: Nat, choice: String, sig_path: String}
  SrRenew{eid: String, sunset: Nat, sig_path: String}
  SrResume{eid: String, stop_line: Nat, sig_path: String}
  SrClockReset{eid: String, target: Nat, sig_path: String}

def format_sig_answer(ts: Nat, eid: String, qid: Nat, choice: String, sig_path: String) -> String:
  C.f_head("sig_answer", ts, eid, C.f_nat(qid, C.f_str(choice, C.f_str(sig_path, "."))))

def format_sig_renew(ts: Nat, eid: String, sunset: Nat, sig_path: String) -> String:
  C.f_head("sig_renew", ts, eid, C.f_nat(sunset, C.f_str(sig_path, ".")))

def format_sig_resume(ts: Nat, eid: String, stop_line: Nat, sig_path: String) -> String:
  C.f_head("sig_resume", ts, eid, C.f_nat(stop_line, C.f_str(sig_path, ".")))

def format_sig_clock_reset(ts: Nat, eid: String, target: Nat, sig_path: String) -> String:
  C.f_head("sig_clock_reset", ts, eid, C.f_nat(target, C.f_str(sig_path, ".")))

def fin_sr(rest: String, sr: SignedReq) -> Maybe<&2, SignedReq>:
  Bool.pick(Maybe<&2, SignedReq>, String.eq(rest, "."), Some{sr}, None{})

def b_nat(p: C.Pull<&2, Nat>, k: Nat -> String -> Maybe<&2, SignedReq>) -> Maybe<&2, SignedReq>:
  match p:
    case C.PNone{}: None{}
    case C.POk{v, r}: k(v, r)

def b_str(p: C.Pull<&2, String>, k: String -> String -> Maybe<&2, SignedReq>) -> Maybe<&2, SignedReq>:
  match p:
    case C.PNone{}: None{}
    case C.POk{v, r}: k(v, r)

def parse_sr_answer(eid: String, s: String) -> Maybe<&2, SignedReq>:
  b_nat(C.pull_nat(s), qid => s1 =>
  b_str(C.pull_str(s1), ch => s2 =>
  b_str(C.pull_str(s2), sp => r => fin_sr(r, SrAnswer{eid, qid, ch, sp}))))

def parse_sr_renew(eid: String, s: String) -> Maybe<&2, SignedReq>:
  b_nat(C.pull_nat(s), sun => s1 =>
  b_str(C.pull_str(s1), sp => r => fin_sr(r, SrRenew{eid, sun, sp})))

def parse_sr_resume(eid: String, s: String) -> Maybe<&2, SignedReq>:
  b_nat(C.pull_nat(s), sl => s1 =>
  b_str(C.pull_str(s1), sp => r => fin_sr(r, SrResume{eid, sl, sp})))

def parse_sr_clock_reset(eid: String, s: String) -> Maybe<&2, SignedReq>:
  b_nat(C.pull_nat(s), tgt => s1 =>
  b_str(C.pull_str(s1), sp => r => fin_sr(r, SrClockReset{eid, tgt, sp})))

def parse_sr_body(+tag: String, +eid: String, +s: String) -> Maybe<&2, SignedReq>:
  Bool.pick(Maybe<&2, SignedReq>, String.eq(tag, "sig_answer"), parse_sr_answer(eid, s),
    Bool.pick(Maybe<&2, SignedReq>, String.eq(tag, "sig_renew"), parse_sr_renew(eid, s),
      Bool.pick(Maybe<&2, SignedReq>, String.eq(tag, "sig_resume"), parse_sr_resume(eid, s),
        Bool.pick(Maybe<&2, SignedReq>, String.eq(tag, "sig_clock_reset"), parse_sr_clock_reset(eid, s), None{}))))

def parse_sr_sp(sp: E.SplitRes) -> Maybe<&2, SignedReq>:
  match sp:
    case E.SpNone{}: None{}
    case E.SpOk{tag, s1}:
      # Line timestamp is parsed only for format compatibility and discarded immediately.
      b_nat(C.pull_nat(s1), _ => s2 =>
      b_str(C.pull_str(s2), eid => s3 => parse_sr_body(tag, eid, s3)))

def parse_sig_req(line: String) -> Maybe<&2, SignedReq>:
  parse_sr_sp(S.field(line))

def sr_eid(sr: SignedReq) -> String:
  match sr:
    case SrAnswer{e, _, _, _}: e
    case SrRenew{e, _, _}: e
    case SrResume{e, _, _}: e
    case SrClockReset{e, _, _}: e
