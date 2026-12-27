# SPDX-License-Identifier: CC0-1.0
import Base
import ./codec.bend as C
import ./fold.bend as F
import ./inbox_gate.bend as IG
import ./model.bend as M
import ../flow/attention/kernel.bend as A
import ./card_request.bend as CR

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

def tagged(tag: C.Pull<&2, String>, +line: String) -> Maybe<&2, Request>:
  match tag:
    case C.PNone{}: None{}
    case C.POk{t,s}:
      Bool.pick(Maybe<&2, Request>, String.eq(t,"seen_if"), ack_rev(C.pull_nat(s)), classify(IG.parse_sig_req(line), line))

def from_card(c: Maybe<&2, CR.Card>, +line: String) -> Maybe<&2, Request>:
  match c:
    case Some{v}: Some{Card{v}}
    case None{}: tagged(C.pull_str(line),line)

def request(+line: String) -> Maybe<&2, Request>:
  from_card(CR.parse(line),line)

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

def pending(line: String, acc: F.FoldAcc) -> Maybe<&2, Request>:
  fresh(request(line), acc)

# Verification is the effectful boundary. Neither its result nor the clock
# supplies the receipt identity: that comes only from the parsed line.
type Check is Data:
  Valid{answer_seal: Nat}
  Refused{reason: String}

def signed_event(check: Check, sr: IG.SignedReq, now: Nat) -> C.LedgerEvent:
  match check:
    case Refused{reason}: C.EvReject{now, IG.sr_eid(sr), reason}
    case Valid{seal}:
      match sr:
        case IG.SrAnswer{id, q, ch, _}: C.EvAnswer{now, id, q, seal, ch, True{}}
        case IG.SrRenew{id, sun, _}: C.EvRenew{now, id, sun}
        case IG.SrResume{id, _, _}: C.EvResume{now, id}
        case IG.SrClockReset{id, target, _}: C.EvClockReset{now, id, target}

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

def after(req: Maybe<&2, Request>, +acc: F.FoldAcc, now: Nat, check: Check) -> F.FoldAcc:
  match req:
    case None{}: acc
    case Some{r}: F.fold_line(acc, C.format_line(outcome(r, now, check, F.fold_app(acc))))

def deliver(+line: String, +acc: F.FoldAcc, now: Nat, check: Check) -> F.FoldAcc:
  after(pending(line, acc), acc, now, check)
