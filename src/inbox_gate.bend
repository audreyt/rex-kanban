# SPDX-License-Identifier: CC0-1.0
import Base
import ./escape.bend as E
import ./codec.bend as C
import ./codec_parse.bend as CP
import ./scan.bend as S
import ../rules/channel/kernel.bend as Ch

# Pure untrusted inbox admission door and signed-request parser (zero IO).
# admit_inbox stamps every admitted event with kanban's own clock `now` (ignoring any
# timestamp in the inbox line) and NEVER yields a privileged event.

def ev_ts(ev: C.LedgerEvent) -> Nat:
  match ev:
    case C.EvSetup{t, _, _}: t
    case C.EvBoardId{t, _, _}: t
    case C.EvOwnerNote{t, _, _, _, _, _, _}: t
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
    case C.EvPolicy{t, _, _, _, _}: t
    case C.EvHoldStart{t, _, _, _, _, _, _, _, _}: t
    case C.EvHoldShown{t, _, _, _, _, _}: t
    case C.EvHoldCancel{t, _, _, _}: t
    case C.EvHoldCommit{t, _, _}: t

def stamp_ev(now: Nat, ev: C.LedgerEvent) -> C.LedgerEvent:
  match ev:
    case C.EvSetup{_, eid, sun}: C.EvSetup{now, eid, sun}
    case C.EvBoardId{_, eid, bid}: C.EvBoardId{now, eid, bid}
    case C.EvOwnerNote{_, eid, k, ti, par, src, bd}: C.EvOwnerNote{now, eid, k, ti, par, src, bd}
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
    case C.EvPolicy{_, eid, sc, k, lv}: C.EvPolicy{now, eid, sc, k, lv}
    case C.EvHoldStart{_, eid, op, q, sl, rev, ctx, dly, txt}: C.EvHoldStart{now, eid, op, q, sl, rev, ctx, dly, txt}
    case C.EvHoldShown{_, eid, hid, tty, tot, bot}: C.EvHoldShown{now, eid, hid, tty, tot, bot}
    case C.EvHoldCancel{_, eid, hid, rsn}: C.EvHoldCancel{now, eid, hid, rsn}
    case C.EvHoldCommit{_, eid, hid}: C.EvHoldCommit{now, eid, hid}

def channel_kind(ev: C.LedgerEvent) -> Ch.EventKind:
  match ev:
    case C.EvSetup{_, _, _}: Ch.EkGovern{}
    case C.EvBoardId{_, _, _}: Ch.EkGovern{}
    case C.EvOwnerNote{_, _, _, _, _, _, _}: Ch.EkOwnerNote{}
    case C.EvAnswer{_, _, _, _, ch, sg}:
      Bool.pick(Ch.EventKind, Bool.or(sg, String.eq(ch, "yes")), Ch.EkAnswerYes{}, Ch.EkAnswerNo{})
    case C.EvDismiss{_, _, _}: Ch.EkDismiss{}
    case C.EvWithdraw{_, _, _, _}: Ch.EkDismiss{}
    case C.EvSeen{_, _, _}: Ch.EkSeen{}
    case C.EvStop{_, _}: Ch.EkStop{}
    case C.EvPolicy{_, _, _, _, _}: Ch.EkStop{}
    case C.EvHoldCancel{_, _, _, _}: Ch.EkDismiss{}
    case C.EvHoldStart{_, _, _, _, _, _, _, _, _}: Ch.EkGovern{}
    case C.EvHoldShown{_, _, _, _, _, _}: Ch.EkGovern{}
    case C.EvHoldCommit{_, _, _}: Ch.EkGovern{}
    case C.EvRenew{_, _, _}: Ch.EkGovern{}
    case C.EvResume{_, _}: Ch.EkGovern{}
    case C.EvClockReset{_, _, _}: Ch.EkGovern{}
    case C.EvReject{_, _, _}: Ch.EkGovern{}
    case _: Ch.EkWork{}

def is_privileged_ev(ev: C.LedgerEvent) -> Bool:
  Bool.not(Ch.admits(Ch.ChAgent{}, channel_kind(ev)))

def is_owner_unsigned_ok(k: Ch.EventKind) -> Bool:
  match k:
    case Ch.EkWork{}: True{}
    case Ch.EkOwnerNote{}: True{}
    case Ch.EkAnswerNo{}: True{}
    case Ch.EkSeen{}: True{}
    case Ch.EkDismiss{}: True{}
    case Ch.EkStop{}: True{}
    case Ch.EkAnswerYes{}: False{}
    case Ch.EkGovern{}: False{}

def admit_parsed(now: Nat, mev: Maybe<&2, C.LedgerEvent>) -> Maybe<&2, C.LedgerEvent>:
  match mev:
    case None{}: None{}
    case Some{+ev}:
      Bool.pick(Maybe<&2, C.LedgerEvent>, is_privileged_ev(ev), None{}, Some{stamp_ev(now, ev)})

def admit_owner_parsed(now: Nat, mev: Maybe<&2, C.LedgerEvent>) -> Maybe<&2, C.LedgerEvent>:
  match mev:
    case None{}: None{}
    case Some{+ev}:
      +k = channel_kind(ev)
      ok = Bool.and(Ch.admits(Ch.ChOwner{}, k), is_owner_unsigned_ok(k))
      Bool.pick(Maybe<&2, C.LedgerEvent>, ok, Some{stamp_ev(now, ev)}, None{})

type CliChannel is Data:
  CliAgent{}
  CliOwner{}
  CliRefuse{}

def route_unsigned(use_owner: Bool, ev: C.LedgerEvent) -> CliChannel:
  match use_owner:
    case True{}:
      +k = channel_kind(ev)
      Bool.pick(CliChannel, Bool.and(Ch.admits(Ch.ChOwner{}, k), is_owner_unsigned_ok(k)), CliOwner{}, CliRefuse{})
    case False{}:
      Bool.pick(CliChannel, Ch.admits(Ch.ChAgent{}, channel_kind(ev)), CliAgent{}, CliRefuse{})

def admit_inbox(now: Nat, line: String) -> Maybe<&2, C.LedgerEvent>:
  admit_parsed(now, CP.parse_line(line))

def admit_inbox_48(now: Nat, line: String) -> Maybe<&2, C.LedgerEvent>:
  admit_parsed(now, CP.parse_line_48(line))

def admit_owner_inbox_48(now: Nat, line: String) -> Maybe<&2, C.LedgerEvent>:
  admit_owner_parsed(now, CP.parse_line_48(line))

# Signed requests carry NO trusted timestamp: kanban supplies its own clock at commit time.
type SignedReq is Data:
  SrAnswer{eid: String, qid: Nat, choice: String, sig_path: String}
  SrAnswerBound{eid: String, qid: Nat, card_rev: Nat, expires: Nat, choice: String, sig_path: String}
  SrRenew{eid: String, sunset: Nat, sig_path: String}
  SrRenewBound{eid: String, sunset: Nat, expires: Nat, sig_path: String}
  SrResume{eid: String, stop_line: Nat, sig_path: String}
  SrResumeBound{eid: String, stop_line: Nat, expires: Nat, sig_path: String}
  SrClockReset{eid: String, target: Nat, sig_path: String}
  SrClockResetBound{eid: String, target: Nat, expires: Nat, sig_path: String}

def format_sig_answer(ts: Nat, eid: String, qid: Nat, choice: String, sig_path: String) -> String:
  C.f_head("sig_answer", ts, eid, C.f_nat(qid, C.f_str(choice, C.f_str(sig_path, "."))))

def format_sig_answer_bound(ts: Nat, eid: String, qid: Nat, card_rev: Nat, expires: Nat, choice: String, sig_path: String) -> String:
  C.f_head("sig_answer_n", ts, eid, C.f_nat(qid, C.f_nat(card_rev, C.f_nat(expires, C.f_str(choice, C.f_str(sig_path, "."))))))

def format_sig_renew(ts: Nat, eid: String, sunset: Nat, sig_path: String) -> String:
  C.f_head("sig_renew", ts, eid, C.f_nat(sunset, C.f_str(sig_path, ".")))

def format_sig_renew_bound(ts: Nat, eid: String, sunset: Nat, expires: Nat, sig_path: String) -> String:
  C.f_head("sig_renew_n", ts, eid, C.f_nat(sunset, C.f_nat(expires, C.f_str(sig_path, "."))))

def format_sig_resume(ts: Nat, eid: String, stop_line: Nat, sig_path: String) -> String:
  C.f_head("sig_resume", ts, eid, C.f_nat(stop_line, C.f_str(sig_path, ".")))

def format_sig_resume_bound(ts: Nat, eid: String, stop_line: Nat, expires: Nat, sig_path: String) -> String:
  C.f_head("sig_resume_n", ts, eid, C.f_nat(stop_line, C.f_nat(expires, C.f_str(sig_path, "."))))

def format_sig_clock_reset(ts: Nat, eid: String, target: Nat, sig_path: String) -> String:
  C.f_head("sig_clock_reset", ts, eid, C.f_nat(target, C.f_str(sig_path, ".")))

def format_sig_clock_reset_bound(ts: Nat, eid: String, target: Nat, expires: Nat, sig_path: String) -> String:
  C.f_head("sig_clock_reset_n", ts, eid, C.f_nat(target, C.f_nat(expires, C.f_str(sig_path, "."))))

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
  b_nat(C.pull_nat_48(s), qid => s1 =>
  b_str(C.pull_str(s1), ch => s2 =>
  b_str(C.pull_str(s2), sp => r => fin_sr(r, SrAnswer{eid, qid, ch, sp}))))

def parse_sr_answer_bound(eid: String, s: String) -> Maybe<&2, SignedReq>:
  b_nat(C.pull_nat_48(s), qid => s1 =>
  b_nat(C.pull_nat_48(s1), rev => s2 =>
  b_nat(C.pull_nat_48(s2), exp => s3 =>
  b_str(C.pull_str(s3), ch => s4 =>
  b_str(C.pull_str(s4), sp => r => fin_sr(r, SrAnswerBound{eid, qid, rev, exp, ch, sp}))))))

def parse_sr_renew(eid: String, s: String) -> Maybe<&2, SignedReq>:
  b_nat(C.pull_nat_48(s), sun => s1 =>
  b_str(C.pull_str(s1), sp => r => fin_sr(r, SrRenew{eid, sun, sp})))

def parse_sr_renew_bound(eid: String, s: String) -> Maybe<&2, SignedReq>:
  b_nat(C.pull_nat_48(s), sun => s1 =>
  b_nat(C.pull_nat_48(s1), exp => s2 =>
  b_str(C.pull_str(s2), sp => r => fin_sr(r, SrRenewBound{eid, sun, exp, sp}))))

def parse_sr_resume(eid: String, s: String) -> Maybe<&2, SignedReq>:
  b_nat(C.pull_nat_48(s), sl => s1 =>
  b_str(C.pull_str(s1), sp => r => fin_sr(r, SrResume{eid, sl, sp})))

def parse_sr_resume_bound(eid: String, s: String) -> Maybe<&2, SignedReq>:
  b_nat(C.pull_nat_48(s), sl => s1 =>
  b_nat(C.pull_nat_48(s1), exp => s2 =>
  b_str(C.pull_str(s2), sp => r => fin_sr(r, SrResumeBound{eid, sl, exp, sp}))))

def parse_sr_clock_reset(eid: String, s: String) -> Maybe<&2, SignedReq>:
  b_nat(C.pull_nat_48(s), tgt => s1 =>
  b_str(C.pull_str(s1), sp => r => fin_sr(r, SrClockReset{eid, tgt, sp})))

def parse_sr_clock_reset_bound(eid: String, s: String) -> Maybe<&2, SignedReq>:
  b_nat(C.pull_nat_48(s), tgt => s1 =>
  b_nat(C.pull_nat_48(s1), exp => s2 =>
  b_str(C.pull_str(s2), sp => r => fin_sr(r, SrClockResetBound{eid, tgt, exp, sp}))))

def parse_sr_body(+tag: String, +eid: String, +s: String) -> Maybe<&2, SignedReq>:
  Bool.pick(Maybe<&2, SignedReq>, String.eq(tag, "sig_answer"), parse_sr_answer(eid, s),
    Bool.pick(Maybe<&2, SignedReq>, String.eq(tag, "sig_answer_n"), parse_sr_answer_bound(eid, s),
      Bool.pick(Maybe<&2, SignedReq>, String.eq(tag, "sig_renew"), parse_sr_renew(eid, s),
        Bool.pick(Maybe<&2, SignedReq>, String.eq(tag, "sig_renew_n"), parse_sr_renew_bound(eid, s),
          Bool.pick(Maybe<&2, SignedReq>, String.eq(tag, "sig_resume"), parse_sr_resume(eid, s),
            Bool.pick(Maybe<&2, SignedReq>, String.eq(tag, "sig_resume_n"), parse_sr_resume_bound(eid, s),
              Bool.pick(Maybe<&2, SignedReq>, String.eq(tag, "sig_clock_reset"), parse_sr_clock_reset(eid, s),
                Bool.pick(Maybe<&2, SignedReq>, String.eq(tag, "sig_clock_reset_n"), parse_sr_clock_reset_bound(eid, s), None{}))))))))

def parse_sr_sp(sp: E.SplitRes) -> Maybe<&2, SignedReq>:
  match sp:
    case E.SpNone{}: None{}
    case E.SpOk{tag, s1}:
      # Line timestamp is parsed only for format compatibility and discarded immediately.
      b_nat(C.pull_nat_48(s1), _ => s2 =>
      b_str(C.pull_str(s2), eid => s3 => parse_sr_body(tag, eid, s3)))

def parse_sig_req(line: String) -> Maybe<&2, SignedReq>:
  parse_sr_sp(S.field(line))

def sr_eid(sr: SignedReq) -> String:
  match sr:
    case SrAnswer{e, _, _, _}: e
    case SrAnswerBound{e, _, _, _, _, _}: e
    case SrRenew{e, _, _}: e
    case SrRenewBound{e, _, _, _}: e
    case SrResume{e, _, _}: e
    case SrResumeBound{e, _, _, _}: e
    case SrClockReset{e, _, _}: e
    case SrClockResetBound{e, _, _, _}: e
