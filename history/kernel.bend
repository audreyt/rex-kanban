# SPDX-License-Identifier: CC0-1.0
import Base

# The ledger fold and inbox both use this membership test. A bucket is
# a candidate list; finding its first key is not evidence for another key.
def contains(xs: +List<String>, +key: String) -> Bool:
  match xs:
    case Nil{}: False{}
    case Con{h, t}: Bool.or(String.eq(h, key), contains(t, key))
