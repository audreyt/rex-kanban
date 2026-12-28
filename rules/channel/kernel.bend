# SPDX-License-Identifier: CC0-1.0
import Base

# Two-point join-semilattice of input channels: ChAgent < ChOwner.
type Channel is Data:
  ChAgent{}
  ChOwner{}

def leq(a: Channel, b: Channel) -> Bool:
  match a b:
    case ChAgent{} _: True{}
    case ChOwner{} ChOwner{}: True{}
    case ChOwner{} ChAgent{}: False{}

def join(a: Channel, b: Channel) -> Channel:
  match a b:
    case ChAgent{} x: x
    case ChOwner{} _: ChOwner{}

type EventKind is Data:
  EkWork{}
  EkAnswerYes{}
  EkAnswerNo{}
  EkOwnerNote{}
  EkSeen{}
  EkDismiss{}
  EkStop{}
  EkGovern{}

def required(k: EventKind) -> Channel:
  match k:
    case EkWork{}: ChAgent{}
    case EkAnswerYes{}: ChOwner{}
    case EkAnswerNo{}: ChOwner{}
    case EkOwnerNote{}: ChOwner{}
    case EkSeen{}: ChOwner{}
    case EkDismiss{}: ChOwner{}
    case EkStop{}: ChOwner{}
    case EkGovern{}: ChOwner{}

def admits(offered: Channel, kind: EventKind) -> Bool:
  leq(required(kind), offered)

type OwnerProjection is Data:
  Proj{answers: Nat, choices: Nat, seens: Nat, dismisses: Nat, stops: Nat, renewals: Nat}

type Step is Data:
  Arrive{chan: Channel, kind: EventKind}

type Trace is Data:
  End{}
  More{head: Step, tail: Trace}

def record_kind(ok: Bool, k: EventKind, p: OwnerProjection) -> OwnerProjection:
  match ok k p:
    case False{} _ pr: pr
    case True{} EkWork{} Proj{a, c, sn, dm, st, r}: Proj{a, c, sn, dm, st, r}
    case True{} EkAnswerYes{} Proj{a, c, sn, dm, st, r}: Proj{1n+a, c, sn, dm, st, r}
    case True{} EkAnswerNo{} Proj{a, c, sn, dm, st, r}: Proj{1n+a, c, sn, dm, st, r}
    case True{} EkOwnerNote{} Proj{a, c, sn, dm, st, r}: Proj{a, 1n+c, sn, dm, st, r}
    case True{} EkSeen{} Proj{a, c, sn, dm, st, r}: Proj{a, c, 1n+sn, dm, st, r}
    case True{} EkDismiss{} Proj{a, c, sn, dm, st, r}: Proj{a, c, sn, 1n+dm, st, r}
    case True{} EkStop{} Proj{a, c, sn, dm, st, r}: Proj{a, c, sn, dm, 1n+st, r}
    case True{} EkGovern{} Proj{a, c, sn, dm, st, r}: Proj{a, c, sn, dm, st, 1n+r}

def apply_step(p: OwnerProjection, s: Step) -> OwnerProjection:
  match s:
    case Arrive{ch, +k}: record_kind(admits(ch, k), k, p)

def run_trace(xs: Trace, p: OwnerProjection) -> OwnerProjection:
  match xs:
    case End{}: p
    case More{h, t}: run_trace(t, apply_step(p, h))

def agent_only(xs: Trace) -> Bool:
  match xs:
    case End{}: True{}
    case More{Arrive{ChAgent{}, _}, t}: agent_only(t)
    case More{Arrive{ChOwner{}, _}, _}: False{}

def owner_subtrace(xs: Trace) -> Trace:
  match xs:
    case End{}: End{}
    case More{Arrive{ChAgent{}, _}, t}: owner_subtrace(t)
    case More{Arrive{ChOwner{}, k}, t}: More{Arrive{ChOwner{}, k}, owner_subtrace(t)}

# Monotonic risk floor: RlLocal < RlProtected < RlUnknown.
# An agent-supplied kind can raise the required assurance level, never lower it
# below the board floor or card floor.
type RiskLevel is Data:
  RlLocal{}
  RlProtected{}
  RlUnknown{}

def risk_leq(a: RiskLevel, b: RiskLevel) -> Bool:
  match a b:
    case RlLocal{} _: True{}
    case RlProtected{} RlLocal{}: False{}
    case RlProtected{} _: True{}
    case RlUnknown{} RlUnknown{}: True{}
    case RlUnknown{} _: False{}

def risk_join(a: RiskLevel, b: RiskLevel) -> RiskLevel:
  match a b:
    case RlLocal{} x: x
    case RlProtected{} RlUnknown{}: RlUnknown{}
    case RlProtected{} _: RlProtected{}
    case RlUnknown{} _: RlUnknown{}

def effective_risk(board_floor: RiskLevel, card_floor: RiskLevel, agent_kind: RiskLevel) -> RiskLevel:
  risk_join(board_floor, risk_join(card_floor, agent_kind))

def risk_needs_sig(r: RiskLevel) -> Bool:
  match r:
    case RlLocal{}: False{}
    case RlProtected{}: True{}
    case RlUnknown{}: True{}
