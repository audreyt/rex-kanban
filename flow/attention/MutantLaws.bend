# SPDX-License-Identifier: CC0-1.0
import Base
import ./kernel.bend as K

law different_row:
  {K.tap("A",2n,"B",2n) == False{} : Bool}

law refreshed_under_finger:
  {K.tap("A",2n,"A",3n) == False{} : Bool}

law intervening_report:
  {K.current(2n,3n) == False{} : Bool}

law same_tick:
  {K.advance(2n) == 3n : Nat}

law restored_receipt:
  {K.dispatch(True{}) == K.Skip{} : K.Dispatch}

law missing_is_not_zero:
  {K.observe(False{},1n,5n,2n,4n,0n) == K.Unknown{} : K.Sample}

law partial_is_not_whole:
  {K.observe(True{},1n,3n,2n,4n,0n) == K.Unknown{} : K.Sample}
