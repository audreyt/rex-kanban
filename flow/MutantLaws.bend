# SPDX-License-Identifier: CC0-1.0
import Base
import ./kernel.bend as K

law waits_even_when_done:
  {K.lane_of(True{},"done",1n,1n) == K.Waiting{} : K.Lane}

law working_card_not_lost:
  {K.lanes(K.More{K.Card{7n,1n,K.Working{}},K.End{}}) == K.Five{K.End{},K.End{},K.End{},K.More{K.Card{7n,1n,K.Working{}},K.End{}},K.End{}} : K.Piles}

def two_ties() -> K.Rows:
  K.More{K.Card{0n,5n,K.Stopped{}},K.More{K.Card{1n,5n,K.Stopped{}},K.End{}}}

law tie_order:
  {K.ordered(two_ties()) == two_ties() : K.Rows}

law leave_not_occupied:
  {K.wip(K.Stay{1n,3n,K.NoStay{}},3n) == 0n : Nat}

def handoff() -> K.Stays:
  K.Stay{1n,3n,K.Stay{3n,6n,K.NoStay{}}}

law handoff_counts_both:
  {[K.crossings(handoff(),2n,3n,True{}),K.crossings(handoff(),2n,3n,False{})] == [1n,1n] : +List<Nat>}

law clipped_not_whole:
  {K.inside(2n,10n,4n,6n) == 2n : Nat}

law not_live_from_future:
  {K.fresh(5n,6n,10n) == False{} : Bool}

law actual_blocker:
  {K.blockers(K.Edge{3n,True{},K.Edge{5n,False{},K.NoEdge{}}}) == Con{5n,Nil{}} : +List<Nat>}

law nonzero_between_samples:
  {K.area(K.Stay{1n,2n,K.NoStay{}},0n,3n) == 1n : Nat}

law missing_key_blocks:
  {K.assess(K.Person{1n,False{}},1n,[0n]) == K.Verdict{False{},[0n]} : K.Availability}
