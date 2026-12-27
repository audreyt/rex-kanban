# SPDX-License-Identifier: CC0-1.0
import Base
import ./kernel.bend as K

law first_delivery:
  {K.contains(Nil{}, "a") == False{} : Bool}

law replay_behind_newer:
  {K.contains(["b","a"], "a") == True{} : Bool}

law unseen_in_bucket:
  {K.contains(["a"], "b") == False{} : Bool}
