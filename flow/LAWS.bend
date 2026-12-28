# SPDX-License-Identifier: CC0-1.0
import Base
import ./kernel.bend as K

law waiting_wins:
  for state: String
  for news: Nat
  for seen: Nat
  {K.lane_of(True{},state,news,seen) == K.Waiting{} : K.Lane}

def same_lane(a: K.Lane, b: K.Lane) -> Bool:
  match a b:
    case K.Waiting{} K.Waiting{}: True{}
    case K.ReviewLane{} K.ReviewLane{}: True{}
    case K.Stopped{} K.Stopped{}: True{}
    case K.Working{} K.Working{}: True{}
    case K.DoneLane{} K.DoneLane{}: True{}
    case _ _: False{}

def keep_lane(want: K.Lane, g: K.Lane, r: K.Row, +xs: K.Rows) -> K.Rows:
  Bool.pick(K.Rows,same_lane(want,g),K.More{r,xs},xs)

def members(xs: K.Rows, +want: K.Lane) -> K.Rows:
  match xs:
    case K.End{}: K.End{}
    case K.More{+h,t}: keep_lane(want,K.lane(h),h,members(t,want))

def bucket(g: K.Lane, p: K.Piles) -> K.Rows:
  match g p:
    case K.Waiting{} K.Five{a,_,_,_,_}: a
    case K.ReviewLane{} K.Five{_,b,_,_,_}: b
    case K.Stopped{} K.Five{_,_,c,_,_}: c
    case K.Working{} K.Five{_,_,_,d,_}: d
    case K.DoneLane{} K.Five{_,_,_,_,e}: e

law push_lane:
  for +want: K.Lane
  for +g: K.Lane
  for +r: K.Row
  for +p: K.Piles
  {bucket(want,K.push(g,r,p)) == keep_lane(want,g,r,bucket(want,p)) : K.Rows}

law partition_lane:
  for +xs: K.Rows
  for +want: K.Lane
  {bucket(want,K.partition(xs)) == members(xs,want) : K.Rows}

law ordered_lane:
  for +want: K.Lane
  for +p: K.Piles
  {bucket(want,K.order_piles(p)) == K.ordered(bucket(want,p)) : K.Rows}

law lanes_exact:
  for +xs: K.Rows
  for +want: K.Lane
  {bucket(want,K.lanes(xs)) == K.ordered(members(xs,want)) : K.Rows}

law waiting_first:
  for +xs: K.Rows
  {bucket(K.Waiting{},K.lanes(xs)) == K.ordered(members(xs,K.Waiting{})) : K.Rows}

def row_count(xs: K.Rows) -> Nat:
  match xs:
    case K.End{}: 0n
    case K.More{_,t}: 1n+row_count(t)

def piles_count(p: K.Piles) -> Nat:
  match p:
    case K.Five{a,b,c,d,e}: Nat.add(row_count(a),Nat.add(row_count(b),Nat.add(row_count(c),Nat.add(row_count(d),row_count(e)))))

law count_insert:
  for +xs: K.Rows
  for r: K.Row
  for front: Bool
  {row_count(K.insert_at(xs,r,front)) == 1n+row_count(xs) : Nat}

law count_sort:
  for +xs: K.Rows
  {row_count(K.ordered(xs)) == row_count(xs) : Nat}

law count_push:
  for g: K.Lane
  for r: K.Row
  for +p: K.Piles
  {piles_count(K.push(g,r,p)) == 1n+piles_count(p) : Nat}

law count_partition:
  for +xs: K.Rows
  {piles_count(K.partition(xs)) == row_count(xs) : Nat}

law count_order_piles:
  for +p: K.Piles
  {piles_count(K.order_piles(p)) == piles_count(p) : Nat}

law counts_exact:
  for +xs: K.Rows
  {piles_count(K.lanes(xs)) == row_count(xs) : Nat}

def sorted(xs: K.Rows) -> Bool:
  match xs:
    case K.End{}: True{}
    case K.More{h,+t}: Bool.and(K.goes_first(h,t),sorted(t))

law insert_sorted:
  for +xs: K.Rows
  for +r: K.Row
  for was: {sorted(xs) == True{} : Bool}
  {sorted(K.insert_at(xs,r,K.goes_first(r,xs))) == True{} : Bool}

law order_sorted:
  for xs: K.Rows
  {sorted(K.ordered(xs)) == True{} : Bool}

def all_sorted(p: K.Piles) -> Bool:
  match p:
    case K.Five{a,b,c,d,e}: Bool.and(sorted(a),Bool.and(sorted(b),Bool.and(sorted(c),Bool.and(sorted(d),sorted(e)))))

law sorted_piles:
  for p: K.Piles
  {all_sorted(K.order_piles(p)) == True{} : Bool}

law lanes_sorted:
  for xs: K.Rows
  {all_sorted(K.lanes(xs)) == True{} : Bool}

def ties(+t: Nat, xs: K.Rows) -> K.Rows:
  match xs:
    case K.End{}: K.End{}
    case K.More{+r,rest}:
      +tail = ties(t,rest)
      Bool.pick(K.Rows,Nat.is_eq(t,K.stamp(r)),K.More{r,tail},tail)

law insert_ties:
  for +xs: K.Rows
  for +r: K.Row
  for +t: Nat
  {ties(t,K.insert_at(xs,r,K.goes_first(r,xs))) == ties(t,K.More{r,xs}) : K.Rows}

law stable_ties:
  for +xs: K.Rows
  for +t: Nat
  {ties(t,K.ordered(xs)) == ties(t,xs) : K.Rows}

law clock_exact:
  for +now: Nat
  for +as_of: Nat
  for +limit: Nat
  {K.fresh(now,as_of,limit) == Bool.and(Nat.is_le(as_of,now),Nat.is_le(Nat.sub(now,as_of),limit)) : Bool}

law clock_before_snapshot:
  for +now: Nat
  for +as_of: Nat
  for limit: Nat
  for before: {Nat.is_lt(now,as_of) == True{} : Bool}
  {K.fresh(now,as_of,limit) == False{} : Bool}

law clock_too_old:
  for +now: Nat
  for +as_of: Nat
  for +limit: Nat
  for old: {Nat.is_lt(limit,Nat.sub(now,as_of)) == True{} : Bool}
  {K.fresh(now,as_of,limit) == False{} : Bool}

law inside_step:
  for +e: Nat
  for +l: Nat
  for +lo: Nat
  for +t: Nat
  for valid: {Nat.is_le(lo,t) == True{} : Bool}
  {K.inside(e,l,lo,1n+t) == Nat.add(K.inside(e,l,lo,t),K.active(e,l,t)) : Nat}

law zero_window:
  for +xs: K.Stays
  for +lo: Nat
  {K.total(xs,lo,lo) == 0n : Nat}

law total_step:
  for +xs: K.Stays
  for +lo: Nat
  for +t: Nat
  for valid: {Nat.is_le(lo,t) == True{} : Bool}
  {K.total(xs,lo,1n+t) == Nat.add(K.total(xs,lo,t),K.wip(xs,t)) : Nat}

law finite_little:
  for +n: Nat
  for +xs: K.Stays
  for +lo: Nat
  {K.tick_area(n,xs,lo) == K.total(xs,lo,Nat.add(lo,n)) : Nat}

law area_exact:
  for +xs: K.Stays
  for +lo: Nat
  for +hi: Nat
  {K.area(xs,lo,hi) == K.total(xs,lo,hi) : Nat}

def append_stays(xs: K.Stays, ys: K.Stays) -> K.Stays:
  match xs:
    case K.NoStay{}: ys
    case K.Stay{e,l,t}: K.Stay{e,l,append_stays(t,ys)}

law wip_chunks:
  for +xs: K.Stays
  for +ys: K.Stays
  for +t: Nat
  {K.wip(append_stays(xs,ys),t) == Nat.add(K.wip(xs,t),K.wip(ys,t)) : Nat}

law crossings_chunks:
  for +xs: K.Stays
  for +ys: K.Stays
  for +lo: Nat
  for +hi: Nat
  for +entering: Bool
  {K.crossings(append_stays(xs,ys),lo,hi,entering) == Nat.add(K.crossings(xs,lo,hi,entering),K.crossings(ys,lo,hi,entering)) : Nat}

law wip_balance:
  for +xs: K.Stays
  for +lo: Nat
  for +hi: Nat
  for valid: {Nat.is_le(lo,hi) == True{} : Bool}
  {Nat.add(K.wip(xs,lo),K.crossings(xs,lo,hi,True{})) == Nat.add(K.wip(xs,hi),K.crossings(xs,lo,hi,False{})) : Nat}

law total_chunks:
  for +xs: K.Stays
  for +ys: K.Stays
  for +lo: Nat
  for +hi: Nat
  {K.total(append_stays(xs,ys),lo,hi) == Nat.add(K.total(xs,lo,hi),K.total(ys,lo,hi)) : Nat}

law total_split_window:
  for +xs: K.Stays
  for +lo: Nat
  for +mid: Nat
  for +hi: Nat
  for a: {Nat.is_le(lo,mid) == True{} : Bool}
  for b: {Nat.is_le(mid,hi) == True{} : Bool}
  {K.total(xs,lo,hi) == Nat.add(K.total(xs,lo,mid),K.total(xs,mid,hi)) : Nat}

def every_done(xs: K.Edges) -> Bool:
  match xs:
    case K.NoEdge{}: True{}
    case K.Edge{_,d,t}: Bool.and(d,every_done(t))

law ready_exact:
  for +xs: K.Edges
  for +d: Bool
  {K.actionable(d,K.blockers(xs)) == Bool.and(Bool.not(d),every_done(xs)) : Bool}

def unmet_count(xs: K.Edges, +key: Nat) -> Nat:
  match xs:
    case K.NoEdge{}: 0n
    case K.Edge{k,d,t}: Nat.add(Bool.pick(Nat,Bool.and(Bool.not(d),Nat.is_eq(k,key)),1n,0n),unmet_count(t,key))

def key_count(xs: +List<Nat>, +key: Nat) -> Nat:
  match xs:
    case Nil{}: 0n
    case Con{k,t}: Nat.add(Bool.pick(Nat,Nat.is_eq(k,key),1n,0n),key_count(t,key))

law blockers_exact:
  for +xs: K.Edges
  for +key: Nat
  {key_count(K.blockers(xs),key) == unmet_count(xs,key) : Nat}

def start_report(v: K.Availability) -> Bool:
  match v:
    case K.Verdict{b,_}: b

def held_report(v: K.Availability) -> +List<Nat>:
  match v:
    case K.Verdict{_,keys}: keys

def all_keys_done(xs: +List<Nat>, +tree: K.Roster) -> Bool:
  match xs:
    case Nil{}: True{}
    case Con{k,t}: Bool.and(K.finished(K.status(tree,k)),all_keys_done(t,tree))

law resolve_done:
  for +xs: +List<Nat>
  for +tree: K.Roster
  {every_done(K.resolve(xs,tree)) == all_keys_done(xs,tree) : Bool}

law assessment_exact:
  for +tree: K.Roster
  for +k: Nat
  for +xs: +List<Nat>
  {start_report(K.assess(tree,k,xs)) == Bool.and(K.present(K.status(tree,k)),Bool.and(Bool.not(K.finished(K.status(tree,k))),all_keys_done(xs,tree))) : Bool}

def expected_blockers(xs: +List<Nat>, +tree: K.Roster) -> +List<Nat>:
  match xs:
    case Nil{}: Nil{}
    case Con{+k,t}:
      +tail = expected_blockers(t,tree)
      Bool.pick(+List<Nat>,K.finished(K.status(tree,k)),tail,Con{k,tail})

law resolve_reasons:
  for +xs: +List<Nat>
  for +tree: K.Roster
  {K.blockers(K.resolve(xs,tree)) == expected_blockers(xs,tree) : +List<Nat>}

law assessment_reasons:
  for +tree: K.Roster
  for +k: Nat
  for +xs: +List<Nat>
  for unfinished: {K.status(tree,k) == K.Listed{False{}} : K.CardStatus}
  {held_report(K.assess(tree,k,xs)) == expected_blockers(xs,tree) : +List<Nat>}
