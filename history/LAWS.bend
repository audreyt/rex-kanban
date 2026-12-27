# SPDX-License-Identifier: CC0-1.0
import Base
import ./kernel.bend as K

law empty_is_new:
  for id: String
  {K.contains(Nil{}, id) == False{} : Bool}

law keep_history:
  for ids: +List<String>
  for newer: String
  for id: String
  for old: {K.contains(ids, id) == True{} : Bool}
  {K.contains(Con{newer,ids}, id) == True{} : Bool}

law distinct_ids:
  {K.contains(["a"],"b") == False{} : Bool}
