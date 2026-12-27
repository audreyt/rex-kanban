# SPDX-License-Identifier: CC0-1.0
import Base
import ./kernel.bend as A
import ../../src/codec.bend as C
import ../../src/delivery.bend as D
import ../../src/fold.bend as F
import ../../src/model.bend as M
import ../../src/proof_arith.bend as P
import ../../src/proof_delivery.bend as PD

def older_differs(r: Nat, v: Nat, h: {Nat.is_lt(r,v) == True{} : Bool}) ->
  {A.current(r,v) == False{} : Bool}:
  match r v h:
    case 0n 0n bad: P.absurd({True{} == False{} : Bool}, P.false_ne_true(bad))
    case 0n 1n+_ _: {==}
    case 1n+_ 0n _: {==}
    case 1n+p 1n+q less: older_differs(p,q,less)

def older_refused(+r: Nat, +v: Nat, h: {Nat.is_lt(r,v) == True{} : Bool}) ->
  {D.accepts(r,v) == False{} : Bool}:
  match r h:
    case 0n _: {==}
    case 1n+p less: older_differs(1n+p,v,less)

def writer_refuses(+app: M.AppState, +id: String, +key: String, +r: Nat, +now: Nat, check: D.Check,
  h: {Nat.is_lt(r,D.revision(app,key)) == True{} : Bool}) ->
  {D.outcome(D.Ack{id,key,r},now,check,app) == C.EvReject{now,id,"stale_revision"} : C.LedgerEvent}:
  %Equal.sym(Bool,D.accepts(r,D.revision(app,key)),False{},older_refused(r,D.revision(app,key),h)) :
    {D.ack_event(_,now,id,key) == C.EvReject{now,id,"stale_revision"} : C.LedgerEvent}
  {==}

def replay_preserves_app(+acc: F.FoldAcc, +original: C.LedgerEvent, +middle: +List<String>, +ev: C.LedgerEvent,
  same: {C.ev_eid(original) == C.ev_eid(ev) : String}) ->
  {F.fold_app(F.fold_parsed(F.fold_lines(middle,F.fold_line(acc,C.format_line(original))),Some{ev})) ==
     F.fold_app(F.fold_lines(middle,F.fold_line(acc,C.format_line(original)))) : M.AppState}:
  PD.replay_restored(acc,original,middle,ev,same)
