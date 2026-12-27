# SPDX-License-Identifier: CC0-1.0
import Base
import ./snapshot.bend as S
import ./proof_arith.bend as A

def keep(+current: S.Snapshot, +offered: S.Snapshot,
  no: {Nat.is_le(S.revision(offered), S.revision(current)) == True{} : Bool}) ->
  {S.select(current, offered) == current : S.Snapshot}:
  %Equal.sym(Bool, Nat.is_lt(S.revision(current), S.revision(offered)), False{},
    A.nat_le_not_lt(S.revision(offered), S.revision(current), no)) :
    {Bool.pick(S.Snapshot, _, offered, current) == current : S.Snapshot}
  {==}

def advance(+current: S.Snapshot, +offered: S.Snapshot,
  yes: {Nat.is_lt(S.revision(current), S.revision(offered)) == True{} : Bool}) ->
  {S.select(current, offered) == offered : S.Snapshot}:
  %Equal.sym(Bool, Nat.is_lt(S.revision(current), S.revision(offered)), True{}, yes) :
    {Bool.pick(S.Snapshot, _, offered, current) == offered : S.Snapshot}
  {==}
