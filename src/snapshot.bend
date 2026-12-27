# SPDX-License-Identifier: CC0-1.0
import Base
import ../rules/kernel.bend as Rule
import ./fold.bend as F

# A fold of one append-only ledger, not a wall-clock observation.
type Snapshot is Data:
  Snap{acc: F.FoldAcc, partial: Bool}

# The disk loader counts a torn final record for diagnostics and recovery,
# but only LF-terminated records can advance the displayed revision.
def revision(s: Snapshot) -> Nat:
  match s:
    case Snap{F.FoldAcc{+lines, _, _, _}, partial}:
      Rule.complete(lines, partial)

def select(+current: Snapshot, +offered: Snapshot) -> Snapshot:
  Bool.pick(Snapshot, Rule.advance(revision(current), revision(offered)), offered, current)
