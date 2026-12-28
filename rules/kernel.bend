# SPDX-License-Identifier: CC0-1.0
import Base

# These predicates are called by the board, not a model of a second board.
def waiting(blocked: Bool, question: Bool) -> Bool:
  Bool.or(blocked, question)

def review(news: Nat, seen: Nat) -> Bool:
  Nat.is_lt(seen, news)

# Insertion runs from the tail; on a tie the earlier input goes first.
def before(incoming: Nat, head: Nat) -> Bool:
  Nat.is_le(head, incoming)

def matches(+given: Nat, asked: Nat, current: Nat, shown: Nat, seal: Nat) -> Bool:
  Bool.and(Nat.is_eq(given, asked), Bool.and(Nat.is_eq(given, current), Nat.is_eq(shown, seal)))

def matches_view(+given: Nat, asked: Nat, current: Nat, shown: Nat, seal: Nat, shown_rev: Nat, live_rev: Nat, shown_ctx: Nat, live_ctx: Nat) -> Bool:
  Bool.and(matches(given, asked, current, shown, seal),
    Bool.and(Nat.is_eq(shown_rev, live_rev), Nat.is_eq(shown_ctx, live_ctx)))

def to_ledger(follower: Bool) -> Bool:
  Bool.not(follower)

def writer(locked: Bool, follower: Bool) -> Bool:
  Bool.and(locked, to_ledger(follower))

def complete(+lines: Nat, torn: Bool) -> Nat:
  Bool.pick(Nat, torn, Nat.sub(lines, 1n), lines)

def advance(current: Nat, offered: Nat) -> Bool:
  Nat.is_lt(current, offered)

def hit(first: Nat, last: Nat, +y: Nat) -> Bool:
  Bool.and(Nat.is_le(first, y), Nat.is_le(y, last))

def settled(+now: Nat, +changed_at: Nat, settle_ms: Nat) -> Bool:
  Bool.and(Nat.is_le(changed_at, now), Nat.is_le(settle_ms, Nat.sub(now, changed_at)))
