# SPDX-License-Identifier: CC0-1.0
import Base

# Pure arithmetic, Bool, U32, and Nat.divmod lemmas for PROOF.bend.

def absurd(-A: Type, e: Empty) -> A:
  match e:

def bool_disc(b: Bool) -> Type:
  match b:
    case False{}: Unit
    case True{}: Empty
def false_ne_true(e: {False{} == True{} : Bool}) -> Empty:
  %e : bool_disc(_)
  Unit{}
def true_ne_false(e: {True{} == False{} : Bool}) -> Empty:
  false_ne_true(Equal.sym(Bool, True{}, False{}, e))
def cmp_eq_disc(c: Cmp) -> Type:
  match c:
    case EQ{}: Unit
    case _: Empty

def lt_ne_eq(e: {LT{} == EQ{} : Cmp}) -> Empty:
  e2 = Equal.sym(Cmp, LT{}, EQ{}, e)
  %e2 : cmp_eq_disc(_)
  Unit{}

def gt_ne_eq(e: {GT{} == EQ{} : Cmp}) -> Empty:
  e2 = Equal.sym(Cmp, GT{}, EQ{}, e)
  %e2 : cmp_eq_disc(_)
  Unit{}

def cmp_is_eq_true(c: Cmp, e: {Cmp.is_eq(c) == True{} : Bool}) -> {c == EQ{} : Cmp}:
  match c e:
    case EQ{} _:
      {==}
    case LT{} h:
      absurd({LT{} == EQ{} : Cmp}, false_ne_true(h))
    case GT{} h:
      absurd({GT{} == EQ{} : Cmp}, false_ne_true(h))

def bool_cmp_eq(a: Bool, b: Bool, e: {Bool.cmp(a, b) == EQ{} : Cmp}) -> {a == b : Bool}:
  match a b e:
    case False{} False{} _:
      {==}
    case True{} True{} _:
      {==}
    case False{} True{} h:
      absurd({False{} == True{} : Bool}, lt_ne_eq(h))
    case True{} False{} h:
      absurd({True{} == False{} : Bool}, gt_ne_eq(h))

def word_cmp_step(+p: Nat, +ab: Bool, +bb: Bool, +at: Word(p), +bt: Word(p),
  ih: {Word.cmp(p, at, bt) == EQ{} : Cmp} -> {at == bt : Word(p)},
  c: Cmp, ce: {Word.cmp(p, at, bt) == c : Cmp},
  e: {Word.cmp.fin(ab, bb, c) == EQ{} : Cmp}) -> {WCon{ab, at} == WCon{bb, bt} : Word(1n+p)}:
  match c ce e:
    case LT{} _ h:
      absurd({WCon{ab, at} == WCon{bb, bt} : Word(1n+p)}, lt_ne_eq(h))
    case GT{} _ h:
      absurd({WCon{ab, at} == WCon{bb, bt} : Word(1n+p)}, gt_ne_eq(h))
    case EQ{} h1 h2:
      eb = bool_cmp_eq(ab, bb, h2)
      et = ih(h1)
      %eb : {WCon{ab, at} == WCon{_, bt} : Word(1n+p)}
      %et : {WCon{ab, at} == WCon{ab, _} : Word(1n+p)}
      {==}

def word_cmp_eq(+n: Nat, +a: Word(n), +b: Word(n), e: {Word.cmp(n, a, b) == EQ{} : Cmp}) -> {a == b : Word(n)}:
  match n a b e:
    case 0n WNil{} WNil{} _:
      {==}
    case 1n+p WCon{+ab, +at} WCon{+bb, +bt} h:
      word_cmp_step(p, ab, bb, at, bt, eq => word_cmp_eq(p, at, bt, eq), Word.cmp(p, at, bt), {==}, h)

def u32_eq_sound(+a: U32, +b: U32, e: {U32.is_eq(a, b) == True{} : Bool}) -> {a == b : U32}:
  match a b e:
    case U32{+aw} U32{+bw} h:
      ew = word_cmp_eq(32n, aw, bw, cmp_is_eq_true(Word.cmp(32n, aw, bw), h))
      %ew : {U32{aw} == U32{_} : U32}
      {==}

def nat_add_zero_r(a: Nat) -> {Nat.add(a, 0n) == a : Nat}:
  match a:
    case 0n:
      {==}
    case 1n+p:
      %nat_add_zero_r(p) : {1n+Nat.add(p, 0n) == 1n+_ : Nat}
      {==}

def nat_add_succ_r(a: Nat, b: Nat) -> {Nat.add(a, 1n+b) == 1n+Nat.add(a, b) : Nat}:
  match a:
    case 0n:
      {==}
    case 1n+p:
      %nat_add_succ_r(p, b) : {1n+Nat.add(p, 1n+b) == 1n+_ : Nat}
      {==}

def nat_add_assoc(a: Nat, b: Nat, c: Nat) -> {Nat.add(Nat.add(a, b), c) == Nat.add(a, Nat.add(b, c)) : Nat}:
  match a:
    case 0n:
      {==}
    case 1n+p:
      %nat_add_assoc(p, b, c) : {1n+Nat.add(Nat.add(p, b), c) == 1n+_ : Nat}
      {==}

def nat_zero_le(c: Nat) -> {Nat.is_le(0n, c) == True{} : Bool}:
  match c:
    case 0n: {==}
    case 1n+_: {==}
def nat_not_lt_zero(b: Nat) -> {Nat.is_lt(b, 0n) == False{} : Bool}:
  match b:
    case 0n: {==}
    case 1n+_: {==}
def nat_le_refl(a: Nat) -> {Nat.is_le(a, a) == True{} : Bool}:
  match a:
    case 0n: {==}
    case 1n+p: nat_le_refl(p)

def nat_le_trans(a: Nat, b: Nat, c: Nat, ab: {Nat.is_le(a, b) == True{} : Bool}, bc: {Nat.is_le(b, c) == True{} : Bool}) -> {Nat.is_le(a, c) == True{} : Bool}:
  match a b c ab bc:
    case 0n _ c0 _ _:
      nat_zero_le(c0)
    case 1n+ap 0n _ h _:
      absurd({Nat.is_le(1n+ap, c) == True{} : Bool}, false_ne_true(h))
    case 1n+ap 1n+bp 0n _ h:
      absurd({Nat.is_le(1n+ap, 0n) == True{} : Bool}, false_ne_true(h))
    case 1n+ap 1n+bp 1n+cp h1 h2:
      nat_le_trans(ap, bp, cp, h1, h2)

def nat_le_not_lt(a: Nat, b: Nat, le: {Nat.is_le(a, b) == True{} : Bool}) -> {Nat.is_lt(b, a) == False{} : Bool}:
  match a b le:
    case 0n b0 _:
      nat_not_lt_zero(b0)
    case 1n+ap 0n h:
      absurd({Nat.is_lt(0n, 1n+ap) == False{} : Bool}, false_ne_true(h))
    case 1n+ap 1n+bp h:
      nat_le_not_lt(ap, bp, h)

def nat_add_le_r(a: Nat, b: Nat) -> {Nat.is_le(a, Nat.add(a, b)) == True{} : Bool}:
  match a:
    case 0n:
      nat_zero_le(b)
    case 1n+p:
      nat_add_le_r(p, b)

def nat_le_succ_r(a: Nat, b: Nat, h: {Nat.is_le(a, b) == True{} : Bool}) -> {Nat.is_le(a, 1n+b) == True{} : Bool}:
  match a b h:
    case 0n _ _:
      {==}
    case 1n+ap 0n e:
      absurd({Nat.is_le(1n+ap, 1n) == True{} : Bool}, false_ne_true(e))
    case 1n+ap 1n+bp e:
      nat_le_succ_r(ap, bp, e)

def nat_le_lt10(+r: Nat, h: {Nat.is_le(r, 9n) == True{} : Bool}) -> {Nat.is_lt(r, 10n) == True{} : Bool}:
  match r h:
    case 0n _: {==}
    case 1n _: {==}
    case 2n _: {==}
    case 3n _: {==}
    case 4n _: {==}
    case 5n _: {==}
    case 6n _: {==}
    case 7n _: {==}
    case 8n _: {==}
    case 9n _: {==}
    case 10n+p e:
      absurd({Nat.is_lt(10n+p, 10n) == True{} : Bool}, false_ne_true(e))

def nat_add_eq9_lt10(+r: Nat, +m: Nat, h: {Nat.add(r, m) == 9n : Nat}) -> {Nat.is_lt(r, 10n) == True{} : Bool}:
  e1 = Equal.trans(Bool, Nat.is_le(r, 9n), Nat.is_le(r, Nat.add(r, m)), True{},
    Equal.cong(Nat, Bool, k => Nat.is_le(r, k), 9n, Nat.add(r, m), Equal.sym(Nat, Nat.add(r, m), 9n, h)),
    nat_add_le_r(r, m))
  nat_le_lt10(r, e1)

def dm_add_9_r(+b: Nat) -> {Nat.add(10n, b) == 1n+Nat.add(b, 9n) : Nat}:
  match b:
    case 0n:
      {==}
    case 1n+p:
      e1 = nat_add_succ_r(10n, p)
      e2 = Equal.cong(Nat, Nat, x => 1n+x, Nat.add(10n, p), 1n+Nat.add(p, 9n), dm_add_9_r(p))
      Equal.trans(Nat, Nat.add(10n, 1n+p), 1n+Nat.add(10n, p), 1n+1n+Nat.add(p, 9n), e1, e2)

def dm_ten_succ(+a: Nat, +b: Nat) -> {Nat.add(Nat.add(a, 10n), b) == 1n+Nat.add(a, Nat.add(b, 9n)) : Nat}:
  match a:
    case 0n:
      dm_add_9_r(b)
    case 1n+p:
      %dm_ten_succ(p, b) : {1n+Nat.add(Nat.add(p, 10n), b) == 1n+_ : Nat}
      {==}

def dm_pull10(+a: Nat, +b: Nat) -> {Nat.add(a, Nat.add(10n, b)) == Nat.add(1n+a, Nat.add(b, 9n)) : Nat}:
  e1 = Equal.sym(Nat, Nat.add(Nat.add(a, 10n), b), Nat.add(a, Nat.add(10n, b)), nat_add_assoc(a, 10n, b))
  Equal.trans(Nat, Nat.add(a, Nat.add(10n, b)), Nat.add(Nat.add(a, 10n), b), Nat.add(1n+a, Nat.add(b, 9n)), e1, dm_ten_succ(a, b))

def dm_rhs_m0(+np: Nat, +d: Nat, +r: Nat, hr: {Nat.add(r, 0n) == 9n : Nat}) ->
  {Nat.add(np, Nat.add(Nat.mul(1n+d, 10n), 0n)) == Nat.add(1n+np, Nat.add(Nat.mul(d, 10n), r)) : Nat}:
  r9 = Equal.trans(Nat, 9n, Nat.add(r, 0n), r, Equal.sym(Nat, Nat.add(r, 0n), 9n, hr), nat_add_zero_r(r))
  %r9 : {Nat.add(np, Nat.add(Nat.mul(1n+d, 10n), 0n)) == Nat.add(1n+np, Nat.add(Nat.mul(d, 10n), _)) : Nat}
  %Equal.sym(Nat, Nat.add(Nat.add(10n, Nat.mul(d, 10n)), 0n), Nat.add(10n, Nat.mul(d, 10n)), nat_add_zero_r(Nat.add(10n, Nat.mul(d, 10n)))) :
    {Nat.add(np, _) == Nat.add(1n+np, Nat.add(Nat.mul(d, 10n), 9n)) : Nat}
  dm_pull10(np, Nat.mul(d, 10n))

def dm_rhs_ms(+np: Nat, +d: Nat, +r: Nat) ->
  {Nat.add(np, Nat.add(Nat.mul(d, 10n), 1n+r)) == 1n+Nat.add(np, Nat.add(Nat.mul(d, 10n), r)) : Nat}:
  %Equal.sym(Nat, Nat.add(Nat.mul(d, 10n), 1n+r), 1n+Nat.add(Nat.mul(d, 10n), r), nat_add_succ_r(Nat.mul(d, 10n), r)) :
    {Nat.add(np, _) == 1n+Nat.add(np, Nat.add(Nat.mul(d, 10n), r)) : Nat}
  nat_add_succ_r(np, Nat.add(Nat.mul(d, 10n), r))

def dm_spec_eq(+n: Nat, +m: Nat, +d: Nat, +r: Nat, +h: {Nat.add(r, m) == 9n : Nat}) ->
  {Nat.add(Nat.mul(Pair.fst(Nat, Nat, Nat.divmod.go(n, m, d, r)), 10n), Pair.snd(Nat, Nat, Nat.divmod.go(n, m, d, r)))
    == Nat.add(n, Nat.add(Nat.mul(d, 10n), r)) : Nat}:
  match n m d r h:
    case 0n _ _ _ _:
      {==}
    case 1n+np 0n d0 r0 hr:
      r9 = Equal.trans(Nat, r0, Nat.add(r0, 0n), 9n, Equal.sym(Nat, Nat.add(r0, 0n), r0, nat_add_zero_r(r0)), hr)
      ih = dm_spec_eq(np, r0, 1n+d0, 0n, r9)
      Equal.trans(Nat,
        Nat.add(Nat.mul(Pair.fst(Nat, Nat, Nat.divmod.go(np, r0, 1n+d0, 0n)), 10n), Pair.snd(Nat, Nat, Nat.divmod.go(np, r0, 1n+d0, 0n))),
        Nat.add(np, Nat.add(Nat.mul(1n+d0, 10n), 0n)),
        Nat.add(1n+np, Nat.add(Nat.mul(d0, 10n), r0)),
        ih, dm_rhs_m0(np, d0, r0, hr))
    case 1n+np 1n+mp d0 r0 hr:
      hr2 = Equal.trans(Nat, 1n+Nat.add(r0, mp), Nat.add(r0, 1n+mp), 9n,
        Equal.sym(Nat, Nat.add(r0, 1n+mp), 1n+Nat.add(r0, mp), nat_add_succ_r(r0, mp)), hr)
      ih = dm_spec_eq(np, mp, d0, 1n+r0, hr2)
      Equal.trans(Nat,
        Nat.add(Nat.mul(Pair.fst(Nat, Nat, Nat.divmod.go(np, mp, d0, 1n+r0)), 10n), Pair.snd(Nat, Nat, Nat.divmod.go(np, mp, d0, 1n+r0))),
        Nat.add(np, Nat.add(Nat.mul(d0, 10n), 1n+r0)),
        Nat.add(1n+np, Nat.add(Nat.mul(d0, 10n), r0)),
        ih, dm_rhs_ms(np, d0, r0))

def dm_spec_lt(+n: Nat, +m: Nat, +d: Nat, +r: Nat, h: {Nat.add(r, m) == 9n : Nat}) ->
  {Nat.is_lt(Pair.snd(Nat, Nat, Nat.divmod.go(n, m, d, r)), 10n) == True{} : Bool}:
  match n m d r h:
    case 0n m0 _ r0 hr:
      nat_add_eq9_lt10(r0, m0, hr)
    case 1n+np 0n d0 r0 hr:
      r9 = Equal.trans(Nat, r0, Nat.add(r0, 0n), 9n, Equal.sym(Nat, Nat.add(r0, 0n), r0, nat_add_zero_r(r0)), hr)
      dm_spec_lt(np, r0, 1n+d0, 0n, r9)
    case 1n+np 1n+mp d0 r0 hr:
      hr2 = Equal.trans(Nat, 1n+Nat.add(r0, mp), Nat.add(r0, 1n+mp), 9n,
        Equal.sym(Nat, Nat.add(r0, 1n+mp), 1n+Nat.add(r0, mp), nat_add_succ_r(r0, mp)), hr)
      dm_spec_lt(np, mp, d0, 1n+r0, hr2)
