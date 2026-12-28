# SPDX-License-Identifier: CC0-1.0
import Base
import ./kernel.bend as K

def lane_id(g: K.Lane) -> Nat:
  match g:
    case K.Waiting{}: 0n
    case K.ReviewLane{}: 1n
    case K.Stopped{}: 2n
    case K.Working{}: 3n
    case K.DoneLane{}: 4n

def group(w: Bool, +state: Nat, news: Nat, seen: Nat) -> Nat:
  s = Bool.pick(String,Nat.is_eq(state,0n),"running",Bool.pick(String,Nat.is_eq(state,1n),"done","paused"))
  lane_id(K.lane_of(w,s,news,seen))

def head_id(xs: K.Rows) -> Nat:
  match xs:
    case K.End{}: 99n
    case K.More{K.Card{i,_,_},_}: i

def waiting_id(p: K.Piles) -> Nat:
  match p:
    case K.Five{a,_,_,_,_}: head_id(a)

def first(a: Nat, b: Nat) -> Nat:
  waiting_id(K.lanes(K.More{K.Card{7n,a,K.Waiting{}},K.More{K.Card{9n,b,K.Waiting{}},K.End{}}}))

def clock(n: Nat, s: Nat, lim: Nat) -> Bool:
  K.fresh(n,s,lim)

def two(e: Nat, l: Nat, a: Nat, b: Nat) -> K.Stays:
  K.Stay{e,l,K.Stay{a,b,K.NoStay{}}}

def point(e: Nat, l: Nat, a: Nat, b: Nat, t: Nat) -> Nat:
  K.wip(two(e,l,a,b),t)

# Two stays, so a single scalar can show arrivals (tens) and departures (units).
def movements(e: Nat, l: Nat, a: Nat, b: Nat, +low: Nat, +high: Nat) -> Nat:
  +xs = two(e,l,a,b)
  Nat.add(Nat.mul(10n,K.crossings(xs,low,high,True{})),K.crossings(xs,low,high,False{}))

def duration(e: Nat, l: Nat, low: Nat, high: Nat) -> Nat:
  K.inside(e,l,low,high)

def integrated(e: Nat, l: Nat, a: Nat, b: Nat, low: Nat, high: Nat) -> Nat:
  K.area(two(e,l,a,b),low,high)

def per_card(e: Nat, l: Nat, a: Nat, b: Nat, low: Nat, high: Nat) -> Nat:
  K.total(two(e,l,a,b),low,high)

def ticks(e: Nat, l: Nat, a: Nat, b: Nat, low: Nat, n: Nat) -> Nat:
  K.tick_area(n,two(e,l,a,b),low)

def can(d: Bool, x: Bool, y: Bool) -> Bool:
  K.actionable(d,K.blockers(K.Edge{4n,x,K.Edge{7n,y,K.NoEdge{}}}))

def reason(xs: +List<Nat>) -> Nat:
  match xs:
    case Nil{}: 99n
    case Con{h,_}: h

def first_reason(x: Bool, y: Bool) -> Nat:
  reason(K.blockers(K.Edge{4n,x,K.Edge{7n,y,K.NoEdge{}}}))

def table(a: Bool, b: Bool) -> K.Roster:
  K.ForkAt{20n,K.Person{10n,a},K.Person{20n,b}}

def start(v: K.Availability) -> Bool:
  match v:
    case K.Verdict{yes,_}: yes

def why(v: K.Availability) -> Nat:
  match v:
    case K.Verdict{_,keys}: reason(keys)

def from_keys(a: Bool, b: Bool, k: Nat, need: Nat) -> Bool:
  start(K.assess(table(a,b),k,[need]))

def why_key(a: Bool, b: Bool, k: Nat, need: Nat) -> Nat:
  why(K.assess(table(a,b),k,[need]))
