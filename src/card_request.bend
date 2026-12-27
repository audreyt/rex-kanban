# SPDX-License-Identifier: CC0-1.0
import Base
import ./codec.bend as C
import ./model.bend as M

type Card is Data:
  Seen{eid: String, key: String, news: Nat}
  Note{eid: String, key: String, words: String}

def eid(c: Card) -> String:
  match c:
    case Seen{id,_,_}: id
    case Note{id,_,_}: id

def parse(line: String) -> Maybe<&2,Card>:
  None{}

def reason(c: Card, app: M.AppState) -> String:
  "unsupported"

def event(c: Card, now: Nat) -> C.LedgerEvent:
  C.EvReject{now,eid(c),"unsupported"}
