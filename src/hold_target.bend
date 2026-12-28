# SPDX-License-Identifier: CC0-1.0
import Base
import ../rules/hold/kernel.bend as Hold
import ../rules/review/kernel.bend as Review
import ./model.bend as M
import ./codec.bend as C

def interrupted(prev_wall: Nat, +prev_tick: Nat, now: Nat, +tick: Nat) -> Bool:
  Bool.or(Nat.is_lt(tick, prev_tick), Bool.not(Review.clock_ok(prev_wall, now, Nat.sub(tick, prev_tick))))

def same(+op: String, arg: Nat, other: String, value: Nat) -> Bool:
  Bool.and(String.eq(op, other), Bool.or(Bool.not(String.eq(op, "answer")), Nat.is_eq(arg, value)))

def free(hs: +List<M.HoldRec>, +op: String, +arg: Nat) -> Bool:
  match hs:
    case Nil{}: True{}
    case Con{M.HoldRec{_, name, value, _, _, _, _, st}, rest}:
      Bool.and(Review.available(Hold.is_active(st), same(op, arg, name, value)), free(rest, op, arg))

def admit(app: M.AppState, +event: C.LedgerEvent) -> C.LedgerEvent:
  match app event:
    case M.AppState{_, M.CMeta{_, _, _, _, _, pol}, _, _, _, _, _, _} C.EvHoldStart{ts, id, op, q, _, _, _, _, _}:
      Bool.pick(C.LedgerEvent, free(M.policy_holds(pol), op, q), event, C.EvReject{ts, id, "already_pending"})
    case _ other: other

def cancel(hs: +List<M.HoldRec>, +op: String, +arg: Nat, +restart: Bool) -> +List<M.HoldRec>:
  match hs:
    case Nil{}: Nil{}
    case Con{M.HoldRec{id, +name, +value, sl, rev, ctx, txt, +st}, rest}:
      stop = Bool.pick(Hold.HoldState, restart, Hold.restart(st), Hold.withdraw(st))
      next = Bool.pick(Hold.HoldState, Review.remains(Hold.is_active(st), same(op, arg, name, value)), st, stop)
      Con{M.HoldRec{id, name, value, sl, rev, ctx, txt, next}, cancel(rest, op, arg, restart)}

def state_of(m: Maybe<&2, M.HoldRec>) -> Hold.HoldState:
  match m:
    case None{}: Hold.HNone{}
    case Some{M.HoldRec{_, _, _, _, _, _, _, st}}: st

def progressed(after: M.AppState, event: C.LedgerEvent) -> Bool:
  match after:
    case M.AppState{_, M.CMeta{_, _, _, _, _, pol}, _, _, _, _, _, _}:
      match event:
        case C.EvHoldShown{_, _, id, _, _, _}:
          M.hold_is_shown(state_of(M.hold_find(M.policy_holds(pol), id)))
        case C.EvHoldCommit{_, _, id}:
          Hold.is_effective(state_of(M.hold_find(M.policy_holds(pol), id)))
        case C.EvHoldCancel{_, _, id, _}:
          Hold.is_withdrawn(state_of(M.hold_find(M.policy_holds(pol), id)))
        case _: True{}
