# SPDX-License-Identifier: CC0-1.0
import Base
import ../rules/kernel.bend as Rule
import ./action.bend as AC

type Role is Data:
  Home{}
  Follow{}

type Input is Data:
  Start{needs_setup: Bool}
  PollFiles{}
  KeyAction{act: AC.UiAction}

type Effect is Data:
  Nothing{}
  AppendLedger{}
  AppendInbox{}
  ReadLedger{}
  DrainInbox{}

def on_action(act: AC.UiAction, dest: Effect) -> Effect:
  match act:
    case AC.ActNone{_}: Nothing{}
    case AC.ActOpen{_, _}: Nothing{}
    case AC.ActQuit{}: Nothing{}
    case AC.ActSeen{_, _}: dest
    case AC.ActApprove{_, _, _}: dest
    case AC.ActDecline{_, _, _}: dest
    case AC.ActDismiss{_, _}: dest
    case AC.ActCancelHold{_, _}: dest
    case AC.ActStop{_}: dest

# Includes boot and polling: forbidding only writes from keypresses would
# still let an empty replica synthesize setup, or admit its local inbox.
def key_target(follower: Bool) -> Effect:
  Bool.pick(Effect, Rule.writer(True{}, follower), AppendLedger{}, AppendInbox{})

def effect(role: Role, input: Input) -> Effect:
  match role input:
    case Home{} Start{needed}: Bool.pick(Effect, needed, AppendLedger{}, Nothing{})
    case Home{} PollFiles{}: DrainInbox{}
    case Home{} KeyAction{act}: on_action(act, key_target(False{}))
    case Follow{} Start{_}: ReadLedger{}
    case Follow{} PollFiles{}: ReadLedger{}
    case Follow{} KeyAction{act}: on_action(act, key_target(True{}))

def writes_ledger(e: Effect) -> Bool:
  match e:
    case AppendLedger{}: True{}
    case DrainInbox{}: True{}
    case _: False{}
