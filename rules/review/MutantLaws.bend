# SPDX-License-Identifier: CC0-1.0
import Base
import ./kernel.bend as K

law full_text:
  {K.document("abc","def") == "abcdef" : String}
law edge:
  {K.complete(12n,12n,False{}) == False{} : Bool}
law gap:
  {K.advance(1n,3n,5n) == 1n : Nat}
law stale:
  {K.complete(5n,1n,True{}) == False{} : Bool}
law unique:
  {K.available(True{},True{}) == False{} : Bool}
law withdraw:
  {K.any_live(K.cancel_all([True{},True{}])) == False{} : Bool}
law separate:
  {K.allowed(K.space("id",True{})) == False{} : Bool}
law desktop:
  {K.stream_slot(False{},1n,12n,0n) == True{} : Bool}
law owner:
  {K.trusted(False{},False{},False{}) == False{} : Bool}
law signer:
  {K.sync_signers("first", "second") == True{} : Bool}
law no_input:
  {K.start_timer(False{},True{},1n,1n,True{}) == False{} : Bool}
law stale_key:
  {K.start_timer(True{},False{},1n,1n,True{}) == False{} : Bool}
law private_endpoint:
  {K.phone_ready(True{},True{}) == False{} : Bool}
law choice:
  {K.is_answer(True{},False{},False{}) == True{} : Bool}
law clock:
  {K.clock_ok(100n,99n,1n) == False{} : Bool}
law pause:
  {K.clock_ok(100n,4100n,4000n) == False{} : Bool}
