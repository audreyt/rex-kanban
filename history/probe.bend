# SPDX-License-Identifier: CC0-1.0
import Base
import ./kernel.bend as K

def retry(+present: Bool, newer: Bool, other: Bool) -> Bool:
  +old = Bool.pick(+List<String>, present, ["a"], Nil{})
  K.contains(Bool.pick(+List<String>, newer, Con{"b", old}, old), Bool.pick(String, other, "b", "a"))
