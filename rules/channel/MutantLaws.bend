# SPDX-License-Identifier: CC0-1.0
import Base
import ./kernel.bend as K

law agent_no_yes:
  {K.admits(K.ChAgent{}, K.EkAnswerYes{}) == False{} : Bool}

law agent_no_no:
  {K.admits(K.ChAgent{}, K.EkAnswerNo{}) == False{} : Bool}

law agent_no_note:
  {K.admits(K.ChAgent{}, K.EkOwnerNote{}) == False{} : Bool}

law agent_no_seen:
  {K.admits(K.ChAgent{}, K.EkSeen{}) == False{} : Bool}

law agent_no_dismiss:
  {K.admits(K.ChAgent{}, K.EkDismiss{}) == False{} : Bool}

law agent_no_stop:
  {K.admits(K.ChAgent{}, K.EkStop{}) == False{} : Bool}

law agent_no_govern:
  {K.admits(K.ChAgent{}, K.EkGovern{}) == False{} : Bool}

law owner_above_agent:
  {K.leq(K.ChOwner{}, K.ChAgent{}) == False{} : Bool}

law unadmitted_noop:
  {K.apply_step(K.Proj{0n, 0n, 0n, 0n, 0n, 0n}, K.Arrive{K.ChAgent{}, K.EkOwnerNote{}}) == K.Proj{0n, 0n, 0n, 0n, 0n, 0n} : K.OwnerProjection}

law board_floor_kept:
  {K.risk_needs_sig(K.effective_risk(K.RlProtected{}, K.RlLocal{}, K.RlLocal{})) == True{} : Bool}

law card_floor_kept:
  {K.risk_needs_sig(K.effective_risk(K.RlLocal{}, K.RlProtected{}, K.RlLocal{})) == True{} : Bool}
