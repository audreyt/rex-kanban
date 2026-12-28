# SPDX-License-Identifier: CC0-1.0
import Base
import ./escape.bend as E

def pair(+n: Nat) -> String:
  Bool.pick(String, Nat.is_lt(n,10n), "0", "") ++ E.show_nat(n)

# Gregorian cycles start on March 1, so the extra day is at the end of a year.
def date(days: Nat) -> String:
  +z = Nat.add(days,719468n)
  era = Nat.div(z,146097n)
  +d = Nat.mod(z,146097n)
  +y = Nat.div(Nat.sub(Nat.add(Nat.sub(d,Nat.div(d,1460n)), Nat.div(d,36524n)), Nat.div(d,146096n)),365n)
  +day = Nat.sub(d,Nat.sub(Nat.add(Nat.mul(y,365n),Nat.div(y,4n)),Nat.div(y,100n)))
  +m = Nat.div(Nat.add(Nat.mul(day,5n),2n),153n)
  +early = Nat.is_le(10n,m)
  year = Nat.add(Nat.add(Nat.mul(era,400n),y),Bool.pick(Nat,early,1n,0n))
  month = Bool.pick(Nat,early,Nat.sub(m,9n),Nat.add(m,3n))
  md : Nat = 1n+Nat.sub(day,Nat.div(Nat.add(Nat.mul(m,153n),2n),5n))
  E.show_nat(year) ++ "-" ++ pair(month) ++ "-" ++ pair(md)

def utc(+ms: Nat) -> String:
  +s = Nat.div(ms,1000n)
  date(Nat.div(s,86400n)) ++ "T" ++ pair(Nat.mod(Nat.div(s,3600n),24n)) ++ ":"
    ++ pair(Nat.mod(Nat.div(s,60n),60n)) ++ ":" ++ pair(Nat.mod(s,60n)) ++ "."
    ++ E.show_nat(Nat.mod(Nat.div(ms,100n),10n)) ++ pair(Nat.mod(ms,100n)) ++ "Z"

def show(label: String, n: Maybe<&2, Nat>) -> String:
  match n:
    case Some{1n+p}: label ++ utc(1n+p) ++ "\n"
    case _: ""

def field(+label: String, +row: String) -> String:
  match label row:
    case SNil{} data: data
    case SCon{h,t} SCon{c,s}: Bool.pick(String, Char.is_eq(h,c), field(t,s), "")
    case _ _: ""

def stamp(+key: String, row: String) -> String:
  show(key, E.read_nat_48(field(key,row)))

def guide(lines: +List<String>) -> String:
  match lines:
    case Nil{}: ""
    case Con{+row,tail}:
      stamp("expires: ", row) ++ stamp("new_sunset: ", row) ++ stamp("current_sunset: ", row)
        ++ stamp("from_last_at: ", row) ++ stamp("to_time: ", row) ++ guide(tail)
