# SPDX-License-Identifier: CC0-1.0
import Base
import ./b64.bend as B
import ./fnv.bend as F

# Pure FIPS 180-4 SHA-256 over UTF-8 String -> 64-char lowercase hex (for OSC 7577 MAC).

def rotr(+x: U32, +n: Nat) -> U32:
  U32.or(U32.shrn(x, n), U32.shln(x, Nat.sub(32n, n)))

def s0(+x: U32) -> U32:
  U32.xor(U32.xor(rotr(x, 7n), rotr(x, 18n)), U32.shrn(x, 3n))

def s1(+x: U32) -> U32:
  U32.xor(U32.xor(rotr(x, 17n), rotr(x, 19n)), U32.shrn(x, 10n))

def bsig0(+x: U32) -> U32:
  U32.xor(U32.xor(rotr(x, 2n), rotr(x, 13n)), rotr(x, 22n))

def bsig1(+x: U32) -> U32:
  U32.xor(U32.xor(rotr(x, 6n), rotr(x, 11n)), rotr(x, 25n))

def ch(+x: U32, y: U32, z: U32) -> U32:
  U32.xor(U32.and(x, y), U32.and(U32.not(x), z))

def maj(+x: U32, +y: U32, +z: U32) -> U32:
  U32.xor(U32.xor(U32.and(x, y), U32.and(x, z)), U32.and(y, z))

def k_consts() -> +List<U32>:
  [
    1116352408, 1899447441, 3049323471, 3921009573, 961987163, 1508970993, 2453635748, 2870763221,
    3624381080, 310598401, 607225278, 1426881987, 1925078388, 2162078206, 2614888103, 3248222580,
    3835390401, 4022224774, 264347078, 604807628, 770255983, 1249150122, 1555081692, 1996064986,
    2554220882, 2821834349, 2952996808, 3210313671, 3336571891, 3584528711, 113926993, 338241895,
    666307205, 773529912, 1294757372, 1396182291, 1695183700, 1986661051, 2177026350, 2456956037,
    2730485921, 2820302411, 3259730800, 3345764771, 3516065817, 3600352804, 4094571909, 275423344,
    430227734, 506948616, 659060556, 883997877, 958139571, 1322822218, 1537002063, 1747873779,
    1955562222, 2024104815, 2227730452, 2361852424, 2428436474, 2756734187, 3204031479, 3329325298
  ]

type H8 is Data:
  H8{a: U32, b: U32, c: U32, d: U32, e: U32, f: U32, g: U32, h: U32}

def init_h() -> H8:
  H8{1779033703, 3144134277, 1013904242, 2773480762, 1359893119, 2600822924, 528734635, 1541459225}

def nth_u32(xs: +List<U32>, i: Nat) -> U32:
  match xs i:
    case Nil{} _:
      0
    case Con{h, _} 0n:
      h
    case Con{_, t} 1n+p:
      nth_u32(t, p)

def pad_zeros(n: Nat, acc: +List<U32>) -> +List<U32>:
  match n:
    case 0n:
      acc
    case 1n+p:
      pad_zeros(p, Con{0, acc})

def pad_msg(+bs: +List<U32>) -> +List<U32>:
  +len = List.length(&2, U32, bs)
  +rem = Nat.mod(Nat.add(len, 9n), 64n)
  +z = Bool.pick(Nat, Nat.is_eq(rem, 0n), 0n, Nat.sub(64n, rem))
  +bits = U32.from_nat(Nat.mul(len, 8n))
  +hi = U32.from_nat(Nat.div(len, 536870912n))
  List.append(&2, U32, bs, Con{128, pad_zeros(z, [
    U32.and(U32.shrn(hi, 24n), 255), U32.and(U32.shrn(hi, 16n), 255),
    U32.and(U32.shrn(hi, 8n), 255), U32.and(hi, 255),
    U32.and(U32.shrn(bits, 24n), 255), U32.and(U32.shrn(bits, 16n), 255),
    U32.and(U32.shrn(bits, 8n), 255), U32.and(bits, 255)
  ])})

def pack16(n: Nat, bs: +List<U32>, acc: +List<U32>) -> +List<U32> & +List<U32>:
  match n bs:
    case 0n rest:
      (acc, rest)
    case 1n+p Con{b0, Con{b1, Con{b2, Con{b3, rest}}}}:
      w = U32.or(U32.shln(b0, 24n), U32.or(U32.shln(b1, 16n), U32.or(U32.shln(b2, 8n), b3)))
      pack16(p, rest, Con{w, acc})
    case _ rest:
      (acc, rest)

# rev_w holds words in reverse order (head is w[i-1]), so w[i-2] is idx 1, w[i-7] is 6, w[i-15] is 14, w[i-16] is 15.
def expand_w(rem: Nat, +rev_w: +List<U32>) -> +List<U32>:
  match rem:
    case 0n:
      List.reverse(&2, U32, rev_w)
    case 1n+p:
      w2 = nth_u32(rev_w, 1n)
      w7 = nth_u32(rev_w, 6n)
      w15 = nth_u32(rev_w, 14n)
      w16 = nth_u32(rev_w, 15n)
      nw = U32.add(U32.add(s1(w2), w7), U32.add(s0(w15), w16))
      expand_w(p, Con{nw, rev_w})

def round_step(st: H8, kw: U32, w: U32) -> H8:
  match st:
    case H8{+a, +b, +c, d, +e, +f, +g, h}:
      +t1 = U32.add(U32.add(U32.add(h, bsig1(e)), ch(e, f, g)), U32.add(kw, w))
      t2 = U32.add(bsig0(a), maj(a, b, c))
      H8{U32.add(t1, t2), a, b, c, U32.add(d, t1), e, f, g}

def rounds(ks: +List<U32>, ws: +List<U32>, st: H8) -> H8:
  match ks ws:
    case Con{k, kt} Con{w, wt}:
      rounds(kt, wt, round_step(st, k, w))
    case _ _:
      st

def add_h8(x: H8, y: H8) -> H8:
  match x y:
    case H8{a0, b0, c0, d0, e0, f0, g0, h0} H8{a1, b1, c1, d1, e1, f1, g1, h1}:
      H8{U32.add(a0, a1), U32.add(b0, b1), U32.add(c0, c1), U32.add(d0, d1),
        U32.add(e0, e1), U32.add(f0, f1), U32.add(g0, g1), U32.add(h0, h1)}

def blocks_next(pair: +List<U32> & +List<U32>, +st: H8, rec: +List<U32> -> H8 -> H8) -> H8:
  match pair:
    case (rev16, rest):
      ws = expand_w(48n, rev16)
      st2 = add_h8(st, rounds(k_consts(), ws, st))
      rec(rest, st2)

def run_blocks(fuel: Nat, bs: +List<U32>, st: H8) -> H8:
  match fuel bs:
    case 0n _:
      st
    case 1n+f Nil{}:
      st
    case 1n+f Con{h, t}:
      blocks_next(pack16(16n, Con{h, t}, Nil{}), st, rr => ss => run_blocks(f, rr, ss))

def hex_h8(x: H8) -> String:
  match x:
    case H8{a, b, c, d, e, f, g, h}:
      F.hex8(a) ++ F.hex8(b) ++ F.hex8(c) ++ F.hex8(d) ++ F.hex8(e) ++ F.hex8(f) ++ F.hex8(g) ++ F.hex8(h)

def sha256_hex(s: String) -> String:
  hex_h8(run_blocks(100000n, pad_msg(B.str_to_utf8(s)), init_h()))
