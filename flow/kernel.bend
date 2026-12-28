# SPDX-License-Identifier: CC0-1.0
import Base

type Lane is Data:
  Waiting{}
  ReviewLane{}
  Stopped{}
  Working{}
  DoneLane{}

def lane_of(waiting: Bool, +state: String, news: Nat, seen: Nat) -> Lane:
  match waiting:
    case True{}: Waiting{}
    case False{}:
      Bool.pick(Lane, String.eq(state, "done"),
        Bool.pick(Lane, Nat.is_lt(seen, news), ReviewLane{}, DoneLane{}),
        Bool.pick(Lane, String.eq(state, "running"), Working{}, Stopped{}))

type Row is Data:
  Card{idx: Nat, since: Nat, lane: Lane}

type Rows is Data:
  End{}
  More{head: Row, tail: Rows}

def stamp(r: Row) -> Nat:
  match r:
    case Card{_, s, _}: s

def lane(r: Row) -> Lane:
  match r:
    case Card{_, _, g}: g

def goes_first(r: Row, xs: Rows) -> Bool:
  match xs:
    case End{}: True{}
    case More{h, _}: Bool.not(Nat.is_lt(stamp(h), stamp(r)))

# The Boolean is carried into the match so the unchosen recursion is not run.
def insert_at(xs: Rows, +r: Row, front: Bool) -> Rows:
  match xs front:
    case End{} _: More{r, End{}}
    case More{h, t} True{}: More{r, More{h, t}}
    case More{h, +t} False{}: More{h, insert_at(t, r, goes_first(r, t))}

def ordered(xs: Rows) -> Rows:
  match xs:
    case End{}: End{}
    case More{+r, rest}:
      +tail = ordered(rest)
      insert_at(tail, r, goes_first(r, tail))

type Piles is Data:
  Five{waiting: Rows, ready: Rows, stopped: Rows, working: Rows, done: Rows}

def push(g: Lane, r: Row, p: Piles) -> Piles:
  match g p:
    case Waiting{} Five{a,b,c,d,e}: Five{More{r,a},b,c,d,e}
    case ReviewLane{} Five{a,b,c,d,e}: Five{a,More{r,b},c,d,e}
    case Stopped{} Five{a,b,c,d,e}: Five{a,b,More{r,c},d,e}
    case Working{} Five{a,b,c,d,e}: Five{a,b,c,More{r,d},e}
    case DoneLane{} Five{a,b,c,d,e}: Five{a,b,c,d,More{r,e}}

def partition(xs: Rows) -> Piles:
  match xs:
    case End{}: Five{End{},End{},End{},End{},End{}}
    case More{+r, t}: push(lane(r), r, partition(t))

def order_piles(p: Piles) -> Piles:
  match p:
    case Five{a,b,c,d,e}: Five{ordered(a),ordered(b),ordered(c),ordered(d),ordered(e)}

def lanes(xs: Rows) -> Piles:
  order_piles(partition(xs))

def fresh(+now: Nat, +as_of: Nat, limit: Nat) -> Bool:
  Bool.and(Nat.is_le(as_of, now), Nat.is_le(Nat.sub(now, as_of), limit))

type Stays is Data:
  NoStay{}
  Stay{enter: Nat, leave: Nat, rest: Stays}

def active(enter: Nat, leave: Nat, +t: Nat) -> Nat:
  Bool.pick(Nat, Bool.and(Nat.is_le(enter, t), Nat.is_lt(t, leave)), 1n, 0n)

def wip(xs: Stays, +t: Nat) -> Nat:
  match xs:
    case NoStay{}: 0n
    case Stay{e,l,rest}: Nat.add(active(e,l,t), wip(rest,t))

# WIP at low already reflects both events there. Count events in (low, high].
def crossed(+e: Nat, +l: Nat, low: Nat, high: Nat, entering: Bool) -> Nat:
  +at = Bool.pick(Nat,entering,e,l)
  Bool.pick(Nat,Bool.and(Nat.is_lt(e,l),Bool.and(Nat.is_lt(low,at),Nat.is_le(at,high))),1n,0n)

def crossings(xs: Stays, +low: Nat, +high: Nat, +entering: Bool) -> Nat:
  match xs:
    case NoStay{}: 0n
    case Stay{e,l,rest}: Nat.add(crossed(e,l,low,high,entering), crossings(rest,low,high,entering))

def inside(enter: Nat, leave: Nat, low: Nat, high: Nat) -> Nat:
  Nat.sub(Nat.min(leave, high), Nat.max(enter, low))

def total(xs: Stays, +low: Nat, +high: Nat) -> Nat:
  match xs:
    case NoStay{}: 0n
    case Stay{e,l,rest}: Nat.add(inside(e,l,low,high), total(rest,low,high))

# Elapsed occupied time up to t; the two ramps cancel once the stay ends.
def elapsed(enter: Nat, leave: Nat, +t: Nat) -> Nat:
  Nat.sub(Nat.sub(t, enter), Nat.sub(t, leave))

def area(xs: Stays, +low: Nat, +high: Nat) -> Nat:
  match xs:
    case NoStay{}: 0n
    case Stay{+e,+l,rest}:
      Nat.add(Nat.sub(elapsed(e,l,high), elapsed(e,l,low)), area(rest,low,high))

# The independent tick-by-tick specification; the browser uses area instead.
def tick_area(n: Nat, +xs: Stays, +low: Nat) -> Nat:
  match n:
    case 0n: 0n
    case 1n++prev: Nat.add(tick_area(prev,xs,low), wip(xs,Nat.add(low,prev)))

type Edges is Data:
  NoEdge{}
  Edge{key: Nat, done: Bool, rest: Edges}

def keep_blocker(done: Bool, key: Nat, rest: +List<Nat>) -> +List<Nat>:
  match done:
    case True{}: rest
    case False{}: Con{key, rest}

def blockers(xs: Edges) -> +List<Nat>:
  match xs:
    case NoEdge{}: Nil{}
    case Edge{k,d,rest}: keep_blocker(d,k,blockers(rest))

def actionable(done: Bool, missing: +List<Nat>) -> Bool:
  match done missing:
    case False{} Nil{}: True{}
    case _ _: False{}

# A directory over interned keys. The host balances the tree; absent leaves
# are checked by exact key, so even a lookup outside its range cannot alias.
type Roster is Data:
  Nobody{}
  Person{key: Nat, done: Bool}
  ForkAt{split: Nat, left: Roster, right: Roster}

type CardStatus is Data:
  MissingKey{}
  Listed{done: Bool}

def left_of(tree: Roster, k: Nat) -> Bool:
  match tree:
    case ForkAt{split,_,_}: Nat.is_lt(k,split)
    case _: False{}

def seek(tree: Roster, +k: Nat, left: Bool) -> CardStatus:
  match tree left:
    case Nobody{} _: MissingKey{}
    case Person{j,d} _: Bool.pick(CardStatus,Nat.is_eq(k,j),Listed{d},MissingKey{})
    case ForkAt{_,+a,_} True{}: seek(a,k,left_of(a,k))
    case ForkAt{_,_,+b} False{}: seek(b,k,left_of(b,k))

def status(+tree: Roster, +k: Nat) -> CardStatus:
  seek(tree,k,left_of(tree,k))

def present(s: CardStatus) -> Bool:
  match s:
    case Listed{_}: True{}
    case MissingKey{}: False{}

def finished(s: CardStatus) -> Bool:
  match s:
    case Listed{d}: d
    case MissingKey{}: False{}

def resolve(xs: +List<Nat>, +tree: Roster) -> Edges:
  match xs:
    case Nil{}: NoEdge{}
    case Con{+k,t}: Edge{k,finished(status(tree,k)),resolve(t,tree)}

type Availability is Data:
  Verdict{start: Bool, held: +List<Nat>}

def assess_status(s: CardStatus, +bad: +List<Nat>) -> Availability:
  match s:
    case Listed{False{}}: Verdict{actionable(False{},bad),bad}
    case _: Verdict{False{},Nil{}}

def assess(+tree: Roster, k: Nat, keys: +List<Nat>) -> Availability:
  assess_status(status(tree,k),blockers(resolve(keys,tree)))
