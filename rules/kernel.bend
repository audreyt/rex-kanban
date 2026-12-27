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

def to_ledger(follower: Bool) -> Bool:
  Bool.not(follower)

def complete(+lines: Nat, torn: Bool) -> Nat:
  Bool.pick(Nat, torn, Nat.sub(lines, 1n), lines)

def advance(current: Nat, offered: Nat) -> Bool:
  Nat.is_lt(current, offered)

def hit(first: Nat, last: Nat, +y: Nat) -> Bool:
  Bool.and(Nat.is_le(first, y), Nat.is_le(y, last))
