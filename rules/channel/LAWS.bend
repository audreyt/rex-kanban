# SPDX-License-Identifier: CC0-1.0
import Base
import ./kernel.bend as K

# Join-semilattice laws on Channel
law leq_refl:
  for +a: K.Channel
  {K.leq(a, a) == True{} : Bool}

law leq_antisym:
  for +a: K.Channel
  for +b: K.Channel
  for ab: {K.leq(a, b) == True{} : Bool}
  for ba: {K.leq(b, a) == True{} : Bool}
  {a == b : K.Channel}

law leq_trans:
  for +a: K.Channel
  for +b: K.Channel
  for +c: K.Channel
  for ab: {K.leq(a, b) == True{} : Bool}
  for bc: {K.leq(b, c) == True{} : Bool}
  {K.leq(a, c) == True{} : Bool}

law join_comm:
  for +a: K.Channel
  for +b: K.Channel
  {K.join(a, b) == K.join(b, a) : K.Channel}

law join_assoc:
  for +a: K.Channel
  for +b: K.Channel
  for +c: K.Channel
  {K.join(K.join(a, b), c) == K.join(a, K.join(b, c)) : K.Channel}

law join_idem:
  for +a: K.Channel
  {K.join(a, a) == a : K.Channel}

law join_upper_l:
  for +a: K.Channel
  for +b: K.Channel
  {K.leq(a, K.join(a, b)) == True{} : Bool}

law join_upper_r:
  for +a: K.Channel
  for +b: K.Channel
  {K.leq(b, K.join(a, b)) == True{} : Bool}

law join_least:
  for +a: K.Channel
  for +b: K.Channel
  for +u: K.Channel
  for a_le_u: {K.leq(a, u) == True{} : Bool}
  for b_le_u: {K.leq(b, u) == True{} : Bool}
  {K.leq(K.join(a, b), u) == True{} : Bool}

# Admission and non-interference laws (including seen, dismiss, stop)
law admits_exact:
  for +ch: K.Channel
  for +k: K.EventKind
  {K.admits(ch, k) == K.leq(K.required(k), ch) : Bool}

law owner_admits_all:
  for +k: K.EventKind
  {K.admits(K.ChOwner{}, k) == True{} : Bool}

law agent_step_noop:
  for +p: K.OwnerProjection
  for +k: K.EventKind
  {K.apply_step(p, K.Arrive{K.ChAgent{}, k}) == p : K.OwnerProjection}

law agent_trace_noninterference:
  for +xs: K.Trace
  for +p: K.OwnerProjection
  for only: {K.agent_only(xs) == True{} : Bool}
  {K.run_trace(xs, p) == p : K.OwnerProjection}

law noninterference_erase_agent:
  for +xs: K.Trace
  for +p: K.OwnerProjection
  {K.run_trace(xs, p) == K.run_trace(K.owner_subtrace(xs), p) : K.OwnerProjection}

# Monotonic risk floor: an agent's chosen kind cannot lower board or card floors.
law agent_cannot_lower_board_floor:
  for +bf: K.RiskLevel
  for +cf: K.RiskLevel
  for +ak: K.RiskLevel
  {K.risk_leq(bf, K.effective_risk(bf, cf, ak)) == True{} : Bool}

law agent_cannot_lower_card_floor:
  for +bf: K.RiskLevel
  for +cf: K.RiskLevel
  for +ak: K.RiskLevel
  {K.risk_leq(cf, K.effective_risk(bf, cf, ak)) == True{} : Bool}

law protected_board_requires_sig:
  for +cf: K.RiskLevel
  for +ak: K.RiskLevel
  {K.risk_needs_sig(K.effective_risk(K.RlProtected{}, cf, ak)) == True{} : Bool}

law protected_card_requires_sig:
  for +bf: K.RiskLevel
  for +ak: K.RiskLevel
  {K.risk_needs_sig(K.effective_risk(bf, K.RlProtected{}, ak)) == True{} : Bool}
