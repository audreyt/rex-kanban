// SPDX-License-Identifier: CC0-1.0 AND Apache-2.0
function word_to_u32(w) {
  let x = 0;
  for (let i = 0; w.$ === "WCon"; i++) {
    x |= Number(w.head) << i;
    w = w.tail;
  }
  return x >>> 0;
}

function u32_to_word(x) {
  let w = {$: "WNil"};
  for (let i = 31; i >= 0; i--) {
    w = {$: "WCon", head: ((x >>> i) & 1) === 1, tail: w};
  }
  return w;
}

function cmp_new(a, b) {
  return {$: a < b ? "LT" : a === b ? "EQ" : "GT"};
}

function tup_new(a, b) {
  return {$: "Tuple", fst: a, snd: b};
}

function nat_divmod(a, b) {
  return tup_new(b && Math.trunc(a / b), b ? a % b : a);
}

function nat_chk(n) {
  if (n > 281474976710655) {
    throw "bend: a Nat past the largest immediate 2^48-1";
  }
  return n;
}

function nat_in(n) {
  if (!Number.isInteger(n) || n < 0 || n > 2 ** 53) {
    throw "bend: expected a Nat host number: an integer from 0 to 2^53";
  }
  return n;
}

function f32_show(x) {
  let s = "nan";
  for (let p = 1; x === x && p <= 9 && f32_round(s) !== x; p += 1) {
    s = String(Number(x.toExponential(p - 1)));
  }
  return (Object.is(x, -0) ? "-0" : s).replace("Infinity", "inf");
}

function f32_bits(x) {
  return new Uint32Array(new Float32Array([x]).buffer)[0];
}

function f32_from_bits(u) {
  return new Float32Array(new Uint32Array([u]).buffer)[0];
}

function f32_read(s) {
  const re = /^[\t\n\v\f\r ]*[+-]?((\d+(?:\.\d*)?|\.\d+)(e[+-]?\d+)?|inf(inity)?|nan)$/i;
  return re.test(s) ? {$: "Some", value: f32_round(
    s.replace(/inf\w*/i, "Infinity"))} : {$: "None"};
}

const f32_round = function f32_round(s) {
  const d = Number(s);
  const a = Math.abs(d);
  const f = Math.fround(a);
  const g = 2 * a - Math.min(f, 2 ** 128);
  if (g === f || Math.fround(g) !== g || g === Infinity) {
    return Math.sign(d) * f;
  }
  let k = 0;
  while (a * 2 ** k % 1 !== 0) {
    k += 1;
  }
  const [, i, r, e] = /(\d*)\.?(\d*)(?:e([+-]?\d+))?$/i.exec(s);
  const n = Number(e ?? 0) - r.length;
  const x = BigInt(i + r) * 2n ** BigInt(k) * 10n ** BigInt(Math.max(n, 0));
  const y = BigInt(a * 2 ** k) * 10n ** BigInt(Math.max(-n, 0));
  return Math.sign(d) * (x === y || x > y !== g > f ? f : g);
};

const char_new = function char_new(c) {
  return c < 55296 ? String.fromCharCode(c) : c >= 57344 && c <= 1114111 ? String.fromCodePoint(c) : String.fromCharCode(56320, c >>> 22, c >>> 11 & 2047, c & 2047);
};

function char_len(s, at = 0) {
  const c = s.codePointAt(at);
  return c === 0xDC00 ? 4 : c > 0xFFFF ? 2 : 1;
}

function char_code(s) {
  return s.length < 4 ? s.codePointAt(0)
    : (s.charCodeAt(1) << 22 | s.charCodeAt(2) << 11 | s.charCodeAt(3)) >>> 0;
}

function string_contains(s, p) {
  // A match starts at a Char, not inside a packed U32 code.
  for (let at = 0; at <= s.length; at += char_len(s, at)) {
    if (s.startsWith(p, at)) {
      return true;
    }
  }
  return false;
}

function str_out(s) {
  return s.replace(/\uDC00[^]{3}/gu, "\uFFFD");
}

function str_in(s) {
  return s.replace(/\p{Cs}/gu, "\uFFFD");
}

// Array
// =====

function array_new(d, v, lgs) {
  if (d > 31 - lgs) {
    throw "bend: an array past the deepest block class 31 (depth + log2 words per cell)";
  }
  return Array(2 ** d).fill(v);
}

function array_node(a, b) {
  if (a.length !== b.length) {
    throw "bend: runtime fail-stop";
  }
  return a.concat(b);
}

function array_swap(a, i, v) {
  const old = a[i &= a.length - 1];
  a[i] = v;
  return tup_new(a, old);
}

// Run
// ===

function run_tail(f, x) {
  return {$: "$JMP", f: f.j?.f === f ? f.j : f, x};
}

function run_clo(j) {
  const f = (x) => run_loop(j(x));
  f.j = j;
  j.f = f;
  return f;
}

function run_loop(r) {
  while (r !== null && typeof r === "object" && r.$ === "$JMP") {
    r = r.f(r.x);
  }
  return r;
}

function run_lib(f, n) {
  return (...a) => a.length < n ? run_lib((...b) => f(...a, ...b), n - a.length)
    : run_loop(f(...a));
}

// Effect
// ======

const $0eff = Object.create(null);
const io_file_append = new Set();

function io_eff(k, run) {
  if (arguments.length > 2) {
    throw new Error("bend: " + k + " takes no need: an effect that waits parks itself");
  }
  if (k in $0eff) {
    throw new Error("bend: two effects register " + k);
  }
  $0eff[k] = run;
}
// Program
// =======

function $left_of(_tree_0, _k_0) {
  if (_tree_0.$ === "Fork") {
    const _s_0 = _tree_0["split"];
    return (_k_0 < _s_0);
  } else {
    return false;
  }
}

function $seek($0, $1, $2) {
  for (;;) {
    {
      const _tree_0 = $0;
      const _k_0 = $1;
      const _left_0 = $2;
      if (_tree_0.$ === "Empty") {
        return {$: "Absent"};
      } else if (_tree_0.$ === "Leaf") {
        const _j_0 = _tree_0["key"];
        const _v_0 = _tree_0["link"];
        return $Bool_pick($$Nat_is_eq(_k_0, _j_0), _v_0, {$: "Absent"});
      } else {
        const _a_0 = _tree_0["left"];
        const __1 = _tree_0["right"];
        if (_left_0) {
          $0 = _a_0;
          $1 = _k_0;
          $2 = $$left_of(_a_0, _k_0);
          continue;
        } else {
          $0 = __1;
          $1 = _k_0;
          $2 = $$left_of(__1, _k_0);
          continue;
        }
      }
    }
  }
}

function $lookup(_tree_0, _k_0) {
  return $seek(_tree_0, _k_0, $$left_of(_tree_0, _k_0));
}

function $cut(_tree_0, _k_0, _left_0) {
  if (_tree_0.$ === "Empty") {
    return {$: "Empty"};
  } else if (_tree_0.$ === "Leaf") {
    const _j_0 = _tree_0["key"];
    const _v_0 = _tree_0["link"];
    return $Bool_pick($$Nat_is_eq(_k_0, _j_0), {$: "Empty"}, {$: "Leaf", "key": _j_0, "link": _v_0});
  } else {
    const _s_0 = _tree_0["split"];
    const _a_0 = _tree_0["left"];
    const _b_0 = _tree_0["right"];
    if (_left_0) {
      return {$: "Fork", "split": _s_0, "left": $$cut(_a_0, _k_0, $$left_of(_a_0, _k_0)), "right": _b_0};
    } else {
      return {$: "Fork", "split": _s_0, "left": _a_0, "right": $$cut(_b_0, _k_0, $$left_of(_b_0, _k_0))};
    }
  }
}

function $erase(_tree_0, _k_0) {
  return $cut(_tree_0, _k_0, $$left_of(_tree_0, _k_0));
}

function $size(_tree_0) {
  if (_tree_0.$ === "Empty") {
    return 0;
  } else if (_tree_0.$ === "Leaf") {
    return 1;
  } else {
    const _a_0 = _tree_0["left"];
    const _b_0 = _tree_0["right"];
    const _x_0 = $$size(_a_0);
    const _x_1 = $$size(_b_0);
    return nat_chk(_x_0 + _x_1);
  }
}

function $finish(_original_0, _key_0, _past_0) {
  if (_original_0.$ === "Absent") {
    return {$: "Missing", "key": _key_0, "past": _past_0};
  } else {
    return {$: "Cycle", "key": _key_0, "past": _past_0};
  }
}

function $walk($0, $1, $2, $3, $4, $5) {
  for (;;) {
    {
      const _n_0 = $0;
      const _live_0 = $1;
      const _board_0 = $2;
      const _k_0 = $3;
      const _past_0 = $4;
      const _here_0 = $5;
      if (_n_0 == 0) {
        if (_here_0.$ === "Absent") {
          return $finish($$lookup(_board_0, _k_0), _k_0, _past_0);
        } else if (_here_0.$ === "Free") {
          return {$: "Action", "key": _k_0, "past": _past_0};
        } else {
          return {$: "Exhausted"};
        }
      } else {
        const _prev_0 = (_n_0 - 1);
        if (_here_0.$ === "Absent") {
          return $finish($$lookup(_board_0, _k_0), _k_0, _past_0);
        } else if (_here_0.$ === "Free") {
          return {$: "Action", "key": _k_0, "past": _past_0};
        } else {
          const _j_0 = _here_0["target"];
          const _rest_0 = $$erase(_live_0, _k_0);
          $0 = _prev_0;
          $1 = _rest_0;
          $2 = _board_0;
          $3 = _j_0;
          $4 = {$: "Con", "head": _k_0, "tail": _past_0};
          $5 = $$lookup(_rest_0, _j_0);
          continue;
        }
      }
    }
  }
}

function $trace(_board_0, _start_0) {
  return $walk($$size(_board_0), _board_0, _board_0, _start_0, {$: "Nil"}, $$lookup(_board_0, _start_0));
}

function $Bool_pick(_c_0, _a_0, _b_0) {
  if (!_c_0) {
    return _b_0;
  } else {
    return _a_0;
  }
}

function $Nat_is_eq(_a_0, _b_0) {
  return $Cmp_is_eq(cmp_new(_a_0, _b_0));
}

function $Cmp_is_eq(_c_0) {
  if (_c_0.$ === "EQ") {
    return true;
  } else {
    return false;
  }
}

const $$Nat_is_eq = $Nat_is_eq;
const $$left_of = $left_of;
const $$cut = $cut;
const $$size = $size;
const $$lookup = $lookup;
const $$erase = $erase;export default {
  "left_of": run_lib((a0,a1) => run_loop($left_of(a0,nat_in(a1))), 2),
  "seek": run_lib((a0,a1,a2) => run_loop($seek(a0,nat_in(a1),a2)), 3),
  "lookup": run_lib((a0,a1) => run_loop($lookup(a0,nat_in(a1))), 2),
  "cut": run_lib((a0,a1,a2) => run_loop($cut(a0,nat_in(a1),a2)), 3),
  "erase": run_lib((a0,a1) => run_loop($erase(a0,nat_in(a1))), 2),
  "size": run_lib((a0) => run_loop($size(a0)), 1),
  "finish": run_lib((a0,a1,a2) => run_loop($finish(a0,nat_in(a1),a2)), 3),
  "walk": run_lib((a0,a1,a2,a3,a4,a5) => run_loop($walk(nat_in(a0),a1,a2,nat_in(a3),a4,a5)), 6),
  "trace": run_lib((a0,a1) => run_loop($trace(a0,nat_in(a1))), 2),
};
