# SPDX-License-Identifier: CC0-1.0
import Base
import ../rules/hold/kernel.bend as Hold
import ./escape.bend as E
import ./codec.bend as C
import ./fold.bend as F
import ./inbox_gate.bend as IG
import ./model.bend as M
import ../flow/attention/kernel.bend as A
import ./card_request.bend as CR
import ../rules/review/kernel.bend as Review

type Request is Data:
  Normal{ev: C.LedgerEvent}
  Signed{sr: IG.SignedReq}
  Ack{eid: String, key: String, revision: Nat}
  Card{c: CR.Card}

def revision_m(m: Maybe<&2, M.JobRec>) -> Nat:
  match m:
    case None{}: 0n
    case Some{M.JobRec{_,_,_,_,_,_,_,v,_}}: v

def revision(app: M.AppState, key: String) -> Nat:
  match app:
    case M.AppState{_,_,jobs,_,_,_,_,_}: revision_m(M.get_job(jobs,key))

def seen_if(eid: String, key: String, rev: Nat) -> String:
  C.f_head("seen_if",rev,eid,C.f_str(key,"."))

def relay(app: M.AppState, ev: C.LedgerEvent) -> String:
  match ev:
    case C.EvSeen{_,id,+k}: seen_if(id,k,revision(app,k))
    case other: C.format_line(other)

def ack_key(rev: Nat, id: String, p: C.Pull<&2, String>) -> Maybe<&2, Request>:
  match p:
    case C.PNone{}: None{}
    case C.POk{k,r}: Bool.pick(Maybe<&2, Request>, String.eq(r,"."), Some{Ack{id,k,rev}}, None{})

def ack_body(rev: Nat, p: C.Pull<&2, String>) -> Maybe<&2, Request>:
  match p:
    case C.PNone{}: None{}
    case C.POk{id,s}: ack_key(rev,id,C.pull_str(s))

def ack_rev(p: C.Pull<&2, Nat>) -> Maybe<&2, Request>:
  match p:
    case C.PNone{}: None{}
    case C.POk{r,s}: ack_body(r,C.pull_str(s))

def normal(ev: Maybe<&2, C.LedgerEvent>) -> Maybe<&2, Request>:
  match ev:
    case None{}: None{}
    case Some{C.EvSeen{_,id,key}}: Some{Ack{id,key,0n}}
    case Some{e}: Some{Normal{e}}

def classify(sr: Maybe<&2, IG.SignedReq>, line: String) -> Maybe<&2, Request>:
  match sr:
    case None{}: normal(IG.admit_inbox(0n, line))
    case Some{req}: Some{Signed{req}}

def classify_48(sr: Maybe<&2, IG.SignedReq>, line: String) -> Maybe<&2, Request>:
  match sr:
    case None{}: normal(IG.admit_inbox_48(0n, line))
    case Some{req}: Some{Signed{req}}

def classify_owner_48(sr: Maybe<&2, IG.SignedReq>, line: String) -> Maybe<&2, Request>:
  match sr:
    case None{}: normal(IG.admit_owner_inbox_48(0n, line))
    case Some{req}: Some{Signed{req}}

def tagged(tag: C.Pull<&2, String>, +line: String) -> Maybe<&2, Request>:
  match tag:
    case C.PNone{}: None{}
    case C.POk{_, _}: classify(IG.parse_sig_req(line), line)

def tagged_48(tag: C.Pull<&2, String>, +line: String) -> Maybe<&2, Request>:
  match tag:
    case C.PNone{}: None{}
    case C.POk{_, _}: classify_48(IG.parse_sig_req(line), line)

def tagged_owner_48(tag: C.Pull<&2, String>, +line: String) -> Maybe<&2, Request>:
  match tag:
    case C.PNone{}: None{}
    case C.POk{t,s}:
      Bool.pick(Maybe<&2, Request>, String.eq(t,"seen_if"), ack_rev(C.pull_nat_48(s)), classify_owner_48(IG.parse_sig_req(line), line))

def from_card(c: Maybe<&2, CR.Card>, +line: String) -> Maybe<&2, Request>:
  match c:
    case Some{v}: Some{Card{v}}
    case None{}: tagged(C.pull_str(line),line)

def from_card_48(c: Maybe<&2, CR.Card>, +line: String) -> Maybe<&2, Request>:
  match c:
    case Some{v}: Some{Card{v}}
    case None{}: tagged_48(C.pull_str(line),line)

def from_card_owner_48(c: Maybe<&2, CR.Card>, +line: String) -> Maybe<&2, Request>:
  match c:
    case Some{v}: Some{Card{v}}
    case None{}: tagged_owner_48(C.pull_str(line),line)

def eid(req: Request) -> String:
  match req:
    case Normal{ev}: C.ev_eid(ev)
    case Signed{sr}: IG.sr_eid(sr)
    case Ack{id,_,_}: id
    case Card{c}: CR.eid(c)

def fresh(m: Maybe<&2, Request>, acc: F.FoldAcc) -> Maybe<&2, Request>:
  match m:
    case None{}: None{}
    case Some{+r}: Bool.pick(Maybe<&2, Request>, F.recorded(acc, eid(r)), None{}, Some{r})

def reserved(+id: String) -> Bool:
  Bool.or(String.starts_with(id, "wr_"),
    Bool.or(String.starts_with(id, "hs_"),
      Bool.or(String.starts_with(id, "hx_"),
        Bool.or(String.starts_with(id, "hc_"),
          Bool.or(String.starts_with(id, "boot_c_"),
            Bool.or(String.starts_with(id, "pol_signers_"),
              Bool.or(String.eq(id, "init"), String.eq(id, "board_init"))))))))

def external_id(+id: String, owner: Bool) -> Bool:
  Bool.and(Review.allowed(Review.space(id, reserved(id))),
    Bool.or(owner, Bool.not(Bool.or(String.starts_with(id, "wn"),
      Bool.or(String.starts_with(id, "wf_"), String.starts_with(id, "web_"))))))

def admit_id(m: Maybe<&2, Request>, owner: Bool) -> Maybe<&2, Request>:
  match m:
    case None{}: None{}
    case Some{+r}: Bool.pick(Maybe<&2, Request>, external_id(eid(r), owner), Some{r}, None{})

def request(+line: String) -> Maybe<&2, Request>:
  admit_id(from_card(CR.parse(line),line), False{})

def request_48(+line: String) -> Maybe<&2, Request>:
  admit_id(from_card_48(CR.parse(line),line), False{})

def request_owner_48(+line: String) -> Maybe<&2, Request>:
  admit_id(from_card_owner_48(CR.parse(line),line), True{})

def pending(line: String, acc: F.FoldAcc) -> Maybe<&2, Request>:
  fresh(request(line), acc)

def pending_48(line: String, acc: F.FoldAcc) -> Maybe<&2, Request>:
  fresh(request_48(line), acc)

def pending_owner_48(line: String, acc: F.FoldAcc) -> Maybe<&2, Request>:
  fresh(request_owner_48(line), acc)

# Verification is the effectful boundary. Neither its result nor the clock
# supplies the receipt identity: that comes only from the parsed line.
type Check is Data:
  Valid{answer_seal: Nat}
  ValidHeld{op: String, qid: Nat, answer_seal: Nat, card_rev: Nat, ctx_sha: String, delay: Nat, sign_text: String}
  Refused{reason: String}

def signed_event(check: Check, sr: IG.SignedReq, +now: Nat) -> C.LedgerEvent:
  match check:
    case Refused{reason}: C.EvReject{now, IG.sr_eid(sr), reason}
    case Valid{seal}:
      match sr:
        case IG.SrAnswer{id, q, ch, _}: C.EvAnswer{now, id, q, seal, ch, True{}}
        case IG.SrAnswerBound{+id, q, _, _, +ch, _}:
          Bool.pick(C.LedgerEvent, String.eq(ch, "no"),
            C.EvAnswer{now, id, q, seal, "no", True{}},
            C.EvReject{now, id, "web_yes_requires_hold"})
        case IG.SrRenew{id, sun, _}: C.EvRenew{now, id, sun}
        case IG.SrRenewBound{id, _, _, _}: C.EvReject{now, id, "web_op_requires_hold"}
        case IG.SrResume{id, _, _}: C.EvResume{now, id}
        case IG.SrResumeBound{id, _, _, _}: C.EvReject{now, id, "web_op_requires_hold"}
        case IG.SrClockReset{id, target, _}: C.EvClockReset{now, id, target}
        case IG.SrClockResetBound{id, _, _, _}: C.EvReject{now, id, "web_op_requires_hold"}
    case ValidHeld{op, q, seal, rev, ctx, dly, txt}:
      match sr:
        case IG.SrAnswerBound{id, _, _, _, _, _}: C.EvHoldStart{now, id, op, q, seal, rev, ctx, dly, txt}
        case IG.SrRenewBound{id, _, _, _}: C.EvHoldStart{now, id, op, q, seal, rev, ctx, dly, txt}
        case IG.SrResumeBound{id, _, _, _}: C.EvHoldStart{now, id, op, q, seal, rev, ctx, dly, txt}
        case IG.SrClockResetBound{id, _, _, _}: C.EvHoldStart{now, id, op, q, seal, rev, ctx, dly, txt}
        case IG.SrAnswer{id, _, _, _}: C.EvReject{now, id, "bad_check"}
        case IG.SrRenew{id, _, _}: C.EvReject{now, id, "bad_check"}
        case IG.SrResume{id, _, _}: C.EvReject{now, id, "bad_check"}
        case IG.SrClockReset{id, _, _}: C.EvReject{now, id, "bad_check"}

def ack_event(ok: Bool, now: Nat, id: String, key: String) -> C.LedgerEvent:
  match ok:
    case True{}: C.EvSeen{now,id,key}
    case False{}: C.EvReject{now,id,"stale_revision"}

def accepts(+requested: Nat, live: Nat) -> Bool:
  Bool.and(Nat.is_lt(0n,requested), A.current(requested,live))

def card_event(c: CR.Card, now: Nat, why: String) -> C.LedgerEvent:
  match why:
    case SNil{}: CR.event(c, now)
    case other: C.EvReject{now, CR.eid(c), other}

def outcome(req: Request, now: Nat, check: Check, app: M.AppState) -> C.LedgerEvent:
  match req:
    case Normal{ev}: IG.stamp_ev(now, ev)
    case Signed{sr}: signed_event(check, sr, now)
    case Ack{id,+k,r}: ack_event(accepts(r,revision(app,k)),now,id,k)
    case Card{+c}: card_event(c,now,CR.reason(c,app))

def is_stale_on_boot(req: Request) -> Bool:
  match req:
    case Signed{_}: True{}
    case Normal{C.EvAnswer{_, _, _, _, _, _}}: True{}
    case Normal{C.EvHoldStart{_, _, _, _, _, _, _, _, _}}: True{}
    case Normal{C.EvHoldCommit{_, _, _}}: True{}
    case _: False{}

def boot_outcome(+req: Request, +now: Nat, app: M.AppState) -> C.LedgerEvent:
  Bool.pick(C.LedgerEvent, is_stale_on_boot(req),
    C.EvReject{now, eid(req), "expired_in_queue"},
    outcome(req, now, Valid{0n}, app))

def after(req: Maybe<&2, Request>, +acc: F.FoldAcc, now: Nat, check: Check) -> F.FoldAcc:
  match req:
    case None{}: acc
    case Some{r}: F.fold_line(acc, C.format_line(outcome(r, now, check, F.fold_app(acc))))

def after_boot(req: Maybe<&2, Request>, +acc: F.FoldAcc, now: Nat) -> F.FoldAcc:
  match req:
    case None{}: acc
    case Some{r}: F.fold_line(acc, C.format_line(boot_outcome(r, now, F.fold_app(acc))))

def is_passkey_kind(k: Hold.KeyKind) -> Bool:
  match k:
    case Hold.KeyPasskey{}: True{}
    case Hold.KeySsh{}: False{}

def decide_signed_disp(disp: Hold.SigDisposition, +key: Hold.KeyKind,
  policy_ok: Bool, crypto_ok: Bool, op_str: String, q_or_arg: Nat, seal: Nat, card_rev: Nat,
  ctx_sha: String, req_delay: Nat, text: String) -> Check:
  match disp:
    case Hold.DispRefuse{}:
      Refused{Bool.pick(String, is_passkey_kind(key), "passkey_requires_web_hold", "web_nonce_required")}
    case Hold.DispDirect{}:
      Bool.pick(Check, policy_ok,
        Bool.pick(Check, crypto_ok, Valid{seal}, Refused{"bad_signature"}),
        Refused{"bad_webauthn_policy"})
    case Hold.DispHold{}:
      Bool.pick(Check, policy_ok,
        Bool.pick(Check, crypto_ok,
          ValidHeld{op_str, q_or_arg, seal, card_rev, ctx_sha, Hold.effective_delay(req_delay), text},
          Refused{"bad_signature"}),
        Refused{"bad_webauthn_policy"})

# Pure single-door signature admission decision wired directly to Hold.sig_disposition.
def decide_signed_check(op: Hold.SigOp, fmt: Hold.SigFormat, +key: Hold.KeyKind, server_nonce: Bool,
  policy_ok: Bool, crypto_ok: Bool, op_str: String, q_or_arg: Nat, seal: Nat, card_rev: Nat,
  ctx_sha: String, req_delay: Nat, text: String) -> Check:
  decide_signed_disp(Hold.sig_disposition(op, fmt, key, server_nonce), key, policy_ok, crypto_ok,
    op_str, q_or_arg, seal, card_rev, ctx_sha, req_delay, text)

def drop_nl_head_d(s: String) -> String:
  match s:
    case SCon{Chr{10}, t}: drop_nl_head_d(t)
    case SCon{Chr{13}, t}: drop_nl_head_d(t)
    case other: other

def issued_nonce_matches(mi: Maybe<&2, String>, origin: String, eid: String, expires: Nat) -> Bool:
  match mi:
    case None{}: False{}
    case Some{raw}:
      expected = origin ++ "\n" ++ eid ++ "\n" ++ E.show_nat(expires)
      String.eq(String.reverse(drop_nl_head_d(String.reverse(raw))), expected)

def deliver(+line: String, +acc: F.FoldAcc, now: Nat, check: Check) -> F.FoldAcc:
  after(pending(line, acc), acc, now, check)

def deliver_boot(+line: String, +acc: F.FoldAcc, now: Nat) -> F.FoldAcc:
  after_boot(pending(line, acc), acc, now)
