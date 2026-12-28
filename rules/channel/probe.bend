# SPDX-License-Identifier: CC0-1.0
import Base
import ./kernel.bend as K

def chan(owner: Bool) -> K.Channel:
  match owner:
    case False{}: K.ChAgent{}
    case True{}: K.ChOwner{}

def kind(n: Nat) -> K.EventKind:
  match n:
    case 0n: K.EkWork{}
    case 1n: K.EkAnswerYes{}
    case 2n: K.EkAnswerNo{}
    case 3n: K.EkOwnerNote{}
    case 4n: K.EkSeen{}
    case 5n: K.EkDismiss{}
    case 6n: K.EkStop{}
    case _: K.EkGovern{}

def risk(n: Nat) -> K.RiskLevel:
  match n:
    case 0n: K.RlLocal{}
    case 1n: K.RlProtected{}
    case _: K.RlUnknown{}

def check_admits(owner: Bool, k: Nat) -> Bool:
  K.admits(chan(owner), kind(k))

def check_leq(a: Bool, b: Bool) -> Bool:
  K.leq(chan(a), chan(b))

def check_risk_sig(bf: Nat, cf: Nat, ak: Nat) -> Bool:
  K.risk_needs_sig(K.effective_risk(risk(bf), risk(cf), risk(ak)))

def proj_sum(p: K.OwnerProjection) -> Nat:
  match p:
    case K.Proj{a, c, sn, dm, st, r}: Nat.add(a, Nat.add(c, Nat.add(sn, Nat.add(dm, Nat.add(st, r)))))

def agent_burst_sum(k1: Nat, k2: Nat, k3: Nat) -> Nat:
  t : K.Trace = K.More{K.Arrive{K.ChAgent{}, kind(k1)},
        K.More{K.Arrive{K.ChAgent{}, kind(k2)},
          K.More{K.Arrive{K.ChAgent{}, kind(k3)}, K.End{}}}}
  proj_sum(K.run_trace(t, K.Proj{0n, 0n, 0n, 0n, 0n, 0n}))

def interleaved_sum(k_owner: Nat, +k_agent: Nat) -> Nat:
  t : K.Trace = K.More{K.Arrive{K.ChAgent{}, kind(k_agent)},
        K.More{K.Arrive{K.ChOwner{}, kind(k_owner)},
          K.More{K.Arrive{K.ChAgent{}, kind(k_agent)}, K.End{}}}}
  proj_sum(K.run_trace(t, K.Proj{0n, 0n, 0n, 0n, 0n, 0n}))
