# SPDX-License-Identifier: CC0-1.0
import Base
import ../core/kernel.bend as K
import ../rules/channel/kernel.bend as Ch
import ./codec.bend as C
import ./codec_parse.bend as CP
import ./model.bend as M
import ./inbox_gate.bend as IG
import ./fold_ops.bend as O
import ./law_vocab.bend as LV
import ./proof_arith.bend as A
import ./proof_events.bend as PE

# Round-3 proofs part 1: inbox clock ownership & arithmetic helpers for mandate-active proof.

def maybe_disc(m: Maybe<&2, C.LedgerEvent>) -> Type:
  match m:
    case None{}: Unit
    case Some{_}: Empty

def none_ne_some(x: C.LedgerEvent, e: {None{} == Some{x} : Maybe<&2, C.LedgerEvent>}) -> Empty:
  %e : maybe_disc(_)
  Unit{}

def un_some(dflt: C.LedgerEvent, m: Maybe<&2, C.LedgerEvent>) -> C.LedgerEvent:
  match m:
    case None{}: dflt
    case Some{x}: x

def some_inj(+a: C.LedgerEvent, +b: C.LedgerEvent, e: {Some{a} == Some{b} : Maybe<&2, C.LedgerEvent>}) -> {a == b : C.LedgerEvent}:
  Equal.cong(Maybe<&2, C.LedgerEvent>, C.LedgerEvent, m => un_some(a, m), Some{a}, Some{b}, e)

def admit_ts_ans(b: Bool, +now: Nat, eid: String, q: Nat, sl: Nat, ch: String, sg: Bool, +ev: C.LedgerEvent,
  h: {Bool.pick(Maybe<&2, C.LedgerEvent>, Bool.not(Ch.admits(Ch.ChAgent{}, Bool.pick(Ch.EventKind, b, Ch.EkAnswerYes{}, Ch.EkAnswerNo{}))), None{}, Some{C.EvAnswer{now, eid, q, sl, ch, sg}}) == Some{ev} : Maybe<&2, C.LedgerEvent>}) -> {IG.ev_ts(ev) == now : Nat}:
  match b h:
    case True{} bad: A.absurd({IG.ev_ts(ev) == now : Nat}, none_ne_some(ev, bad))
    case False{} bad: A.absurd({IG.ev_ts(ev) == now : Nat}, none_ne_some(ev, bad))

def admit_ts_m(+now: Nat, mev: Maybe<&2, C.LedgerEvent>, +ev: C.LedgerEvent,
  ok: {IG.admit_parsed(now, mev) == Some{ev} : Maybe<&2, C.LedgerEvent>}) -> {IG.ev_ts(ev) == now : Nat}:
  match mev ok:
    case None{} bad: A.absurd({IG.ev_ts(ev) == now : Nat}, none_ne_some(ev, bad))
    case Some{ev0} h:
      match ev0 h:
        case C.EvSetup{_, _, _} bad: A.absurd({IG.ev_ts(ev) == now : Nat}, none_ne_some(ev, bad))
        case C.EvBoardId{_, _, _} bad: A.absurd({IG.ev_ts(ev) == now : Nat}, none_ne_some(ev, bad))
        case C.EvOwnerNote{_, _, _, _, _, _, _} bad: A.absurd({IG.ev_ts(ev) == now : Nat}, none_ne_some(ev, bad))
        case C.EvAnswer{_, eid, q, sl, +ch, +sg} h0:
          admit_ts_ans(Bool.or(sg, String.eq(ch, "yes")), now, eid, q, sl, ch, sg, ev, h0)
        case C.EvRenew{_, _, _} bad: A.absurd({IG.ev_ts(ev) == now : Nat}, none_ne_some(ev, bad))
        case C.EvResume{_, _} bad: A.absurd({IG.ev_ts(ev) == now : Nat}, none_ne_some(ev, bad))
        case C.EvClockReset{_, _, _} bad: A.absurd({IG.ev_ts(ev) == now : Nat}, none_ne_some(ev, bad))
        case C.EvReject{_, _, _} bad: A.absurd({IG.ev_ts(ev) == now : Nat}, none_ne_some(ev, bad))
        case C.EvJob{_, eid, k, nm, st, ask, rep, nxt} h0:
          Equal.sym(Nat, now, IG.ev_ts(ev), Equal.cong(C.LedgerEvent, Nat, IG.ev_ts, C.EvJob{now, eid, k, nm, st, ask, rep, nxt}, ev, some_inj(C.EvJob{now, eid, k, nm, st, ask, rep, nxt}, ev, h0)))
        case C.EvAsk{_, eid, jk, kd, ti, bd, dt, rc, wh, mw, cs} h0:
          Equal.sym(Nat, now, IG.ev_ts(ev), Equal.cong(C.LedgerEvent, Nat, IG.ev_ts, C.EvAsk{now, eid, jk, kd, ti, bd, dt, rc, wh, mw, cs}, ev, some_inj(C.EvAsk{now, eid, jk, kd, ti, bd, dt, rc, wh, mw, cs}, ev, h0)))
        case C.EvReplace{_, eid, oq, kd, ti, bd, dt, rc, wh, mw, cs} h0:
          Equal.sym(Nat, now, IG.ev_ts(ev), Equal.cong(C.LedgerEvent, Nat, IG.ev_ts, C.EvReplace{now, eid, oq, kd, ti, bd, dt, rc, wh, mw, cs}, ev, some_inj(C.EvReplace{now, eid, oq, kd, ti, bd, dt, rc, wh, mw, cs}, ev, h0)))
        case C.EvDismiss{_, _, _} bad: A.absurd({IG.ev_ts(ev) == now : Nat}, none_ne_some(ev, bad))
        case C.EvWithdraw{_, _, _, _} bad: A.absurd({IG.ev_ts(ev) == now : Nat}, none_ne_some(ev, bad))
        case C.EvSeen{_, _, _} bad: A.absurd({IG.ev_ts(ev) == now : Nat}, none_ne_some(ev, bad))
        case C.EvStop{_, _} bad: A.absurd({IG.ev_ts(ev) == now : Nat}, none_ne_some(ev, bad))
        case C.EvPolicy{_, _, _, _, _} bad: A.absurd({IG.ev_ts(ev) == now : Nat}, none_ne_some(ev, bad))
        case C.EvHoldStart{_, _, _, _, _, _, _, _, _} bad: A.absurd({IG.ev_ts(ev) == now : Nat}, none_ne_some(ev, bad))
        case C.EvHoldShown{_, _, _, _, _, _} bad: A.absurd({IG.ev_ts(ev) == now : Nat}, none_ne_some(ev, bad))
        case C.EvHoldCancel{_, _, _, _} bad: A.absurd({IG.ev_ts(ev) == now : Nat}, none_ne_some(ev, bad))
        case C.EvHoldCommit{_, _, _} bad: A.absurd({IG.ev_ts(ev) == now : Nat}, none_ne_some(ev, bad))

def prove_inbox_kanban_time(now: Nat, line: String, ev: C.LedgerEvent,
  ok: {IG.admit_inbox(now, line) == Some{ev} : Maybe<&2, C.LedgerEvent>}) -> {IG.ev_ts(ev) == now : Nat}:
  admit_ts_m(now, CP.parse_line(line), ev, ok)

def admit_stamp_eq(now: Nat, ev: C.LedgerEvent, t1: Nat, t2: Nat) ->
  {IG.admit_parsed(now, Some{IG.stamp_ev(t1, ev)}) == IG.admit_parsed(now, Some{IG.stamp_ev(t2, ev)}) : Maybe<&2, C.LedgerEvent>}:
  match ev:
    case C.EvSetup{_, _, _}: {==}
    case C.EvBoardId{_, _, _}: {==}
    case C.EvOwnerNote{_, _, _, _, _, _, _}: {==}
    case C.EvJob{_, _, _, _, _, _, _, _}: {==}
    case C.EvAsk{_, _, _, _, _, _, _, _, _, _, _}: {==}
    case C.EvReplace{_, _, _, _, _, _, _, _, _, _, _}: {==}
    case C.EvAnswer{_, _, _, _, _, _}: {==}
    case C.EvDismiss{_, _, _}: {==}
    case C.EvWithdraw{_, _, _, _}: {==}
    case C.EvSeen{_, _, _}: {==}
    case C.EvStop{_, _}: {==}
    case C.EvResume{_, _}: {==}
    case C.EvRenew{_, _, _}: {==}
    case C.EvClockReset{_, _, _}: {==}
    case C.EvReject{_, _, _}: {==}
    case C.EvPolicy{_, _, _, _, _}: {==}
    case C.EvHoldStart{_, _, _, _, _, _, _, _, _}: {==}
    case C.EvHoldShown{_, _, _, _, _, _}: {==}
    case C.EvHoldCancel{_, _, _, _}: {==}
    case C.EvHoldCommit{_, _, _}: {==}

def prove_inbox_ignores_ts(+now: Nat, +ev: C.LedgerEvent, +t1: Nat, +t2: Nat) ->
  {IG.admit_inbox(now, C.format_line(IG.stamp_ev(t1, ev))) == IG.admit_inbox(now, C.format_line(IG.stamp_ev(t2, ev))) : Maybe<&2, C.LedgerEvent>}:
  %Equal.sym(Maybe<&2, C.LedgerEvent>, CP.parse_line(C.format_line(IG.stamp_ev(t1, ev))), Some{IG.stamp_ev(t1, ev)}, PE.prove_codec_roundtrip(IG.stamp_ev(t1, ev))) :
    {IG.admit_parsed(now, _) == IG.admit_inbox(now, C.format_line(IG.stamp_ev(t2, ev))) : Maybe<&2, C.LedgerEvent>}
  %Equal.sym(Maybe<&2, C.LedgerEvent>, CP.parse_line(C.format_line(IG.stamp_ev(t2, ev))), Some{IG.stamp_ev(t2, ev)}, PE.prove_codec_roundtrip(IG.stamp_ev(t2, ev))) :
    {IG.admit_parsed(now, Some{IG.stamp_ev(t1, ev)}) == IG.admit_parsed(now, _) : Maybe<&2, C.LedgerEvent>}
  admit_stamp_eq(now, ev, t1, t2)

def nat_not_le_swap(a: Nat, b: Nat, h: {Nat.is_le(a, b) == False{} : Bool}) -> {Nat.is_le(b, a) == True{} : Bool}:
  match a b h:
    case 0n b0 bad:
      A.absurd({Nat.is_le(b0, 0n) == True{} : Bool},
        A.true_ne_false(Equal.trans(Bool, True{}, Nat.is_le(0n, b0), False{},
          Equal.sym(Bool, Nat.is_le(0n, b0), True{}, A.nat_zero_le(b0)), bad)))
    case 1n+_ 0n _: {==}
    case 1n+ap 1n+bp e: nat_not_le_swap(ap, bp, e)

def le_clamp_left_b(+raw: Nat, +la: Nat, b: Bool, eb: {Nat.is_le(la, raw) == b : Bool}) ->
  {Nat.is_le(raw, Bool.pick(Nat, b, raw, la)) == True{} : Bool}:
  match b eb:
    case True{} _: A.nat_le_refl(raw)
    case False{} h: nat_not_le_swap(la, raw, h)

def nat_le_lt_trans(a: Nat, b: Nat, c: Nat, le: {Nat.is_le(a, b) == True{} : Bool}, lt: {Nat.is_lt(b, c) == True{} : Bool}) -> {Nat.is_lt(a, c) == True{} : Bool}:
  match a b c le lt:
    case 0n b0 0n _ bad:
      A.absurd({False{} == True{} : Bool},
        A.false_ne_true(Equal.trans(Bool, False{}, Nat.is_lt(b0, 0n), True{},
          Equal.sym(Bool, Nat.is_lt(b0, 0n), False{}, A.nat_not_lt_zero(b0)), bad)))
    case 0n _ 1n+_ _ _: {==}
    case 1n+ap 0n _ bad _: A.absurd({Nat.is_lt(1n+ap, c) == True{} : Bool}, A.false_ne_true(bad))
    case 1n+ap 1n+bp 0n _ bad: A.absurd({False{} == True{} : Bool}, A.false_ne_true(bad))
    case 1n+ap 1n+bp 1n+cp h1 h2: nat_le_lt_trans(ap, bp, cp, h1, h2)

def bool_and_l(a: Bool, b: Bool, h: {Bool.and(a, b) == True{} : Bool}) -> {a == True{} : Bool}:
  match a h:
    case True{} _: {==}
    case False{} bad: A.absurd({False{} == True{} : Bool}, A.false_ne_true(bad))

def bool_and_r(a: Bool, b: Bool, h: {Bool.and(a, b) == True{} : Bool}) -> {b == True{} : Bool}:
  match a h:
    case True{} h2: h2
    case False{} bad: A.absurd({b == True{} : Bool}, A.false_ne_true(bad))

def active_down(p: K.Policy, +t0: Nat, +t1: Nat, le: {Nat.is_le(t0, t1) == True{} : Bool}, +act: {K.active(p, t1) == True{} : Bool}) ->
  {K.active(p, t0) == True{} : Bool}:
  match p act:
    case K.Guard{+h, +sun, _, _, _, _, _} +a1:
      e_nh = bool_and_l(Bool.not(h), Nat.is_lt(t1, sun), a1)
      e_lt = bool_and_r(Bool.not(h), Nat.is_lt(t1, sun), a1)
      %Equal.sym(Bool, Bool.not(h), True{}, e_nh) : {Bool.and(_, Nat.is_lt(t0, sun)) == True{} : Bool}
      nat_le_lt_trans(t0, t1, sun, le, e_lt)
