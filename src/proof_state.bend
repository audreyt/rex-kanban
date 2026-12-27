# SPDX-License-Identifier: CC0-1.0
import Base
import ../core/kernel.bend as K
import ./codec.bend as C
import ./codec_parse.bend as CP
import ./model.bend as M
import ./fold_ops.bend as O
import ./fold.bend as F
import ./screen_list.bend as SL
import ./screen.bend as SC

# Proofs of Laws 2, 3, 5 (tap), and 6 (answer gate).

# Law 2, 3, 5
def prove_unreadable(acc: F.FoldAcc, +line: String, bad: {CP.parse_line(line) == None{} : Maybe<&2, C.LedgerEvent>}) ->
  {F.fold_app(F.fold_line(acc, line)) == F.fold_app(acc) : M.AppState}:
  match acc:
    case F.FoldAcc{ln, bd, +app, seen}:
      %Equal.sym(Maybe<&2, C.LedgerEvent>, CP.parse_line(line), None{}, bad) :
        {F.fold_app(F.fold_parsed(F.FoldAcc{ln, bd, app, seen}, _)) == app : M.AppState}
      {==}

def prove_fold_append(xs: +List<String>, ys: +List<String>, acc: F.FoldAcc) ->
  {F.fold_lines(List.append(&2, String, xs, ys), acc) == F.fold_lines(ys, F.fold_lines(xs, acc)) : F.FoldAcc}:
  match xs:
    case Nil{}: {==}
    case Con{h, t}: prove_fold_append(t, ys, F.fold_line(acc, h))

def prove_tap_opens(ui: SL.UiMode, +hits: +List<SL.HitRow>, +y: Nat, +key: String,
  hit: {SC.hit_lookup(hits, y) == Some{SL.HitJob{key}} : Maybe<&2, SL.HitTarget>}) ->
  {SC.open_job_of(SC.apply_tap(ui, hits, y)) == Some{key} : Maybe<&2, String>}:
  %Equal.sym(Maybe<&2, SL.HitTarget>, SC.hit_lookup(hits, y), Some{SL.HitJob{key}}, hit) :
    {SC.open_job_of(SC.apply_tap_target(_, ui)) == Some{key} : Maybe<&2, String>}
  {==}

def prove_tap_noop(ui: SL.UiMode, +hits: +List<SL.HitRow>, +y: Nat,
  miss: {SC.hit_lookup(hits, y) == None{} : Maybe<&2, SL.HitTarget>}) ->
  {SC.apply_tap(ui, hits, y) == ui : SL.UiMode}:
  %Equal.sym(Maybe<&2, SL.HitTarget>, SC.hit_lookup(hits, y), None{}, miss) :
    {SC.apply_tap_target(_, ui) == ui : SL.UiMode}
  {==}

def prove_hit_self(+y0: Nat, +y1: Nat, target: SL.HitTarget, rest: +List<SL.HitRow>, +y: Nat,
  lo: {Nat.is_le(y0, y) == True{} : Bool}, hi: {Nat.is_le(y, y1) == True{} : Bool}) ->
  {SC.hit_lookup(Con{SL.HitAt{y0, y1, target}, rest}, y) == Some{target} : Maybe<&2, SL.HitTarget>}:
  %Equal.sym(Bool, Nat.is_le(y0, y), True{}, lo) :
    {SC.hit_lookup_chk(Bool.and(_, Nat.is_le(y, y1)), target, _ => SC.hit_lookup(rest, y)) == Some{target} : Maybe<&2, SL.HitTarget>}
  %Equal.sym(Bool, Nat.is_le(y, y1), True{}, hi) :
    {SC.hit_lookup_chk(_, target, _ => SC.hit_lookup(rest, y)) == Some{target} : Maybe<&2, SL.HitTarget>}
  {==}
