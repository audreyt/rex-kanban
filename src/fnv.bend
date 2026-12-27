# SPDX-License-Identifier: CC0-1.0
import Base

# 32-bit FNV-1a over UTF-8 bytes of a String, matching JS/Python canonical hash.

def fnv_byte(h: U32, b: U32) -> U32:
  U32.mul(U32.xor(h, b), 16777619)

def fnv_utf8_4(h: U32, +c: U32) -> U32:
  b0 = U32.or(240, U32.and(U32.shrn(c, 18n), 7))
  b1 = U32.or(128, U32.and(U32.shrn(c, 12n), 63))
  b2 = U32.or(128, U32.and(U32.shrn(c, 6n), 63))
  b3 = U32.or(128, U32.and(c, 63))
  fnv_byte(fnv_byte(fnv_byte(fnv_byte(h, b0), b1), b2), b3)

def fnv_utf8_3(h: U32, +c: U32) -> U32:
  b0 = U32.or(224, U32.and(U32.shrn(c, 12n), 15))
  b1 = U32.or(128, U32.and(U32.shrn(c, 6n), 63))
  b2 = U32.or(128, U32.and(c, 63))
  fnv_byte(fnv_byte(fnv_byte(h, b0), b1), b2)

def fnv_utf8_2(h: U32, +c: U32) -> U32:
  b0 = U32.or(192, U32.and(U32.shrn(c, 6n), 31))
  b1 = U32.or(128, U32.and(c, 63))
  fnv_byte(fnv_byte(h, b0), b1)

def fnv_char_hi(h: U32, +c: U32, lt3: Bool) -> U32:
  match lt3:
    case True{}:
      fnv_utf8_3(h, c)
    case False{}:
      fnv_utf8_4(h, c)

def fnv_char_mid(h: U32, +c: U32, lt2: Bool) -> U32:
  match lt2:
    case True{}:
      fnv_utf8_2(h, c)
    case False{}:
      fnv_char_hi(h, c, U32.is_lt(c, 65536))

def fnv_char(h: U32, +c: U32, lt1: Bool) -> U32:
  match lt1:
    case True{}:
      fnv_byte(h, c)
    case False{}:
      fnv_char_mid(h, c, U32.is_lt(c, 2048))

def fnv_go(s: String, h: U32) -> U32:
  match s:
    case SNil{}:
      h
    case SCon{Chr{+c}, t}:
      fnv_go(t, fnv_char(h, c, U32.is_lt(c, 128)))

def fnv32(s: String) -> U32:
  fnv_go(s, 2166136261)

def hex_nib(+n: U32) -> Char:
  Bool.pick(Char, U32.is_lt(n, 10), Chr{U32.add(48, n)}, Chr{U32.add(87, n)})

def hex8(+v: U32) -> String:
  c0 = hex_nib(U32.and(U32.shrn(v, 28n), 15))
  c1 = hex_nib(U32.and(U32.shrn(v, 24n), 15))
  c2 = hex_nib(U32.and(U32.shrn(v, 20n), 15))
  c3 = hex_nib(U32.and(U32.shrn(v, 16n), 15))
  c4 = hex_nib(U32.and(U32.shrn(v, 12n), 15))
  c5 = hex_nib(U32.and(U32.shrn(v, 8n), 15))
  c6 = hex_nib(U32.and(U32.shrn(v, 4n), 15))
  c7 = hex_nib(U32.and(v, 15))
  SCon{c0, SCon{c1, SCon{c2, SCon{c3, SCon{c4, SCon{c5, SCon{c6, SCon{c7, SNil{}}}}}}}}}

def hash_hex(s: String) -> String:
  hex8(fnv32(s))
