# SPDX-License-Identifier: CC0-1.0
import Base
import ./kernel.bend as K

law hidden_question:
  {K.waiting(False{},True{}) == True{} : Bool}
law bury_update:
  {K.review(4n,3n) == True{} : Bool}
law tie:
  {K.before(7n,7n) == True{} : Bool}
law order:
  {K.before(8n,7n) == True{} : Bool}
law changed_plan:
  {K.matches(2n,2n,2n,41n,42n) == False{} : Bool}
law changed_version:
  {K.matches(2n,2n,3n,41n,41n) == False{} : Bool}
law changed_question:
  {K.matches(2n,3n,2n,41n,41n) == False{} : Bool}
law second_writer:
  {K.to_ledger(True{}) == False{} : Bool}
law torn_record:
  {K.complete(6n,True{}) == 5n : Nat}
law equal_revision:
  {K.advance(5n,5n) == False{} : Bool}
law bottom_edge:
  {K.hit(4n,5n,5n) == True{} : Bool}
law below:
  {K.hit(4n,5n,6n) == False{} : Bool}
