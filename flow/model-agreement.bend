# SPDX-License-Identifier: CC0-1.0
import Base
import ./kernel.bend as K
import ../src/model.bend as M

def translate(g: M.GroupKind) -> K.Lane:
  match g:
    case M.GrpWaiting{}: K.Waiting{}
    case M.GrpReady{}: K.ReviewLane{}
    case M.GrpStopped{}: K.Stopped{}
    case M.GrpWorking{}: K.Working{}
    case M.GrpDone{}: K.DoneLane{}

def same_choices(+d: Bool, +r: Bool, +n: Bool) -> {Bool.pick(K.Lane,d,Bool.pick(K.Lane,n,K.ReviewLane{},K.DoneLane{}),Bool.pick(K.Lane,r,K.Working{},K.Stopped{})) == translate(Bool.pick(M.GroupKind,d,Bool.pick(M.GroupKind,n,M.GrpReady{},M.GrpDone{}),Bool.pick(M.GroupKind,r,M.GrpWorking{},M.GrpStopped{}))) : K.Lane}:
  match d r n:
    case True{} _ True{}: {==}
    case True{} _ False{}: {==}
    case False{} True{} _: {==}
    case False{} False{} _: {==}

def job_group_agrees(+w: Bool, +s: String, +n: Nat, +t: Nat) -> {K.lane_of(w,s,n,t) == translate(M.job_group_st(s,n,t,w)) : K.Lane}:
  match w:
    case True{}: {==}
    case False{}: same_choices(String.eq(s,"done"),String.eq(s,"running"),Nat.is_lt(t,n))

def job_lane(qs: +List<M.QRec>, job: M.JobRec) -> K.Lane:
  match job:
    case M.JobRec{k,_,s,_,_,_,_,n,t}: K.lane_of(M.job_has_open_q(qs,k),s,n,t)

def actual_job_group(+qs: +List<M.QRec>, +job: M.JobRec) -> {job_lane(qs,job) == translate(M.job_group(qs,job)) : K.Lane}:
  match job:
    case M.JobRec{k,_,s,_,_,_,_,n,t}: job_group_agrees(M.job_has_open_q(qs,k),s,n,t)
