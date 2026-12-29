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

function $lane_of(_waiting_0, _state_0, _news_0, _seen_0) {
  if (_waiting_0) {
    return {$: "Waiting"};
  } else {
    return $Bool_pick((_state_0 === "done"), $$Bool_pick((_seen_0 < _news_0), {$: "ReviewLane"}, {$: "DoneLane"}), $$Bool_pick((_state_0 === "running"), {$: "Working"}, {$: "Stopped"}));
  }
}

function $stamp(_r_0) {
  const _s_0 = _r_0["since"];
  return _s_0;
}

function $lane(_r_0) {
  const _g_0 = _r_0["lane"];
  return _g_0;
}

function $goes_first(_r_0, _xs_0) {
  if (_xs_0.$ === "End") {
    return true;
  } else {
    const _h_0 = _xs_0["head"];
    const _x_0 = $$stamp(_h_0);
    const _x_1 = $$stamp(_r_0);
    return $Bool_not((_x_0 < _x_1));
  }
}

function $insert_at(_xs_0, _r_0, _front_0) {
  if (_xs_0.$ === "End") {
    return {$: "More", "head": _r_0, "tail": {$: "End"}};
  } else {
    const _h_0 = _xs_0["head"];
    const _t_0 = _xs_0["tail"];
    if (_front_0) {
      return {$: "More", "head": _r_0, "tail": {$: "More", "head": _h_0, "tail": _t_0}};
    } else {
      return {$: "More", "head": _h_0, "tail": $$insert_at(_t_0, _r_0, $$goes_first(_r_0, _t_0))};
    }
  }
}

function $ordered(_xs_0) {
  if (_xs_0.$ === "End") {
    return {$: "End"};
  } else {
    const _r_0 = _xs_0["head"];
    const _rest_0 = _xs_0["tail"];
    const _tail_0 = $$ordered(_rest_0);
    return $insert_at(_tail_0, _r_0, $$goes_first(_r_0, _tail_0));
  }
}

function $push(_g_0, _r_0, _p_0) {
  if (_g_0.$ === "Waiting") {
    const _a_0 = _p_0["waiting"];
    const _b_0 = _p_0["ready"];
    const _c_0 = _p_0["stopped"];
    const _d_0 = _p_0["working"];
    const _e_0 = _p_0["done"];
    return {$: "Five", "waiting": {$: "More", "head": _r_0, "tail": _a_0}, "ready": _b_0, "stopped": _c_0, "working": _d_0, "done": _e_0};
  } else if (_g_0.$ === "ReviewLane") {
    const _a_1 = _p_0["waiting"];
    const _b_1 = _p_0["ready"];
    const _c_1 = _p_0["stopped"];
    const _d_1 = _p_0["working"];
    const _e_1 = _p_0["done"];
    return {$: "Five", "waiting": _a_1, "ready": {$: "More", "head": _r_0, "tail": _b_1}, "stopped": _c_1, "working": _d_1, "done": _e_1};
  } else if (_g_0.$ === "Stopped") {
    const _a_2 = _p_0["waiting"];
    const _b_2 = _p_0["ready"];
    const _c_2 = _p_0["stopped"];
    const _d_2 = _p_0["working"];
    const _e_2 = _p_0["done"];
    return {$: "Five", "waiting": _a_2, "ready": _b_2, "stopped": {$: "More", "head": _r_0, "tail": _c_2}, "working": _d_2, "done": _e_2};
  } else if (_g_0.$ === "Working") {
    const _a_3 = _p_0["waiting"];
    const _b_3 = _p_0["ready"];
    const _c_3 = _p_0["stopped"];
    const _d_3 = _p_0["working"];
    const _e_3 = _p_0["done"];
    return {$: "Five", "waiting": _a_3, "ready": _b_3, "stopped": _c_3, "working": {$: "More", "head": _r_0, "tail": _d_3}, "done": _e_3};
  } else {
    const _a_4 = _p_0["waiting"];
    const _b_4 = _p_0["ready"];
    const _c_4 = _p_0["stopped"];
    const _d_4 = _p_0["working"];
    const _e_4 = _p_0["done"];
    return {$: "Five", "waiting": _a_4, "ready": _b_4, "stopped": _c_4, "working": _d_4, "done": {$: "More", "head": _r_0, "tail": _e_4}};
  }
}

function $partition(_xs_0) {
  if (_xs_0.$ === "End") {
    return {$: "Five", "waiting": {$: "End"}, "ready": {$: "End"}, "stopped": {$: "End"}, "working": {$: "End"}, "done": {$: "End"}};
  } else {
    const _r_0 = _xs_0["head"];
    const _t_0 = _xs_0["tail"];
    return $push($$lane(_r_0), _r_0, $$partition(_t_0));
  }
}

function $order_piles(_p_0) {
  const _a_0 = _p_0["waiting"];
  const _b_0 = _p_0["ready"];
  const _c_0 = _p_0["stopped"];
  const _d_0 = _p_0["working"];
  const _e_0 = _p_0["done"];
  return {$: "Five", "waiting": $$ordered(_a_0), "ready": $$ordered(_b_0), "stopped": $$ordered(_c_0), "working": $$ordered(_d_0), "done": $$ordered(_e_0)};
}

function $lanes(_xs_0) {
  return $order_piles($$partition(_xs_0));
}

function $fresh(_now_0, _as_of_0, _limit_0) {
  return $Bool_and($$Nat_is_le(_as_of_0, _now_0), $$Nat_is_le((_now_0 < _as_of_0 ? 0 : _now_0 - _as_of_0), _limit_0));
}

function $active(_enter_0, _leave_0, _t_0) {
  return $Bool_pick($$Bool_and($$Nat_is_le(_enter_0, _t_0), (_t_0 < _leave_0)), 1, 0);
}

function $wip(_xs_0, _t_0) {
  if (_xs_0.$ === "NoStay") {
    return 0;
  } else {
    const _e_0 = _xs_0["enter"];
    const _l_0 = _xs_0["leave"];
    const _rest_0 = _xs_0["rest"];
    const _x_0 = $$active(_e_0, _l_0, _t_0);
    const _x_1 = $$wip(_rest_0, _t_0);
    return nat_chk(_x_0 + _x_1);
  }
}

function $crossed(_e_0, _l_0, _low_0, _high_0, _entering_0) {
  const _at_0 = $$Bool_pick(_entering_0, _e_0, _l_0);
  return $Bool_pick($$Bool_and((_e_0 < _l_0), $$Bool_and((_low_0 < _at_0), $$Nat_is_le(_at_0, _high_0))), 1, 0);
}

function $crossings(_xs_0, _low_0, _high_0, _entering_0) {
  if (_xs_0.$ === "NoStay") {
    return 0;
  } else {
    const _e_0 = _xs_0["enter"];
    const _l_0 = _xs_0["leave"];
    const _rest_0 = _xs_0["rest"];
    const _x_0 = $$crossed(_e_0, _l_0, _low_0, _high_0, _entering_0);
    const _x_1 = $$crossings(_rest_0, _low_0, _high_0, _entering_0);
    return nat_chk(_x_0 + _x_1);
  }
}

function $inside(_enter_0, _leave_0, _low_0, _high_0) {
  const _x_0 = (_leave_0 < _high_0 ? _leave_0 : _high_0);
  const _x_1 = (_enter_0 > _low_0 ? _enter_0 : _low_0);
  return (_x_0 < _x_1 ? 0 : _x_0 - _x_1);
}

function $total(_xs_0, _low_0, _high_0) {
  if (_xs_0.$ === "NoStay") {
    return 0;
  } else {
    const _e_0 = _xs_0["enter"];
    const _l_0 = _xs_0["leave"];
    const _rest_0 = _xs_0["rest"];
    const _x_0 = $$inside(_e_0, _l_0, _low_0, _high_0);
    const _x_1 = $$total(_rest_0, _low_0, _high_0);
    return nat_chk(_x_0 + _x_1);
  }
}

function $elapsed(_enter_0, _leave_0, _t_0) {
  const _x_0 = (_t_0 < _enter_0 ? 0 : _t_0 - _enter_0);
  const _x_1 = (_t_0 < _leave_0 ? 0 : _t_0 - _leave_0);
  return (_x_0 < _x_1 ? 0 : _x_0 - _x_1);
}

function $area(_xs_0, _low_0, _high_0) {
  if (_xs_0.$ === "NoStay") {
    return 0;
  } else {
    const _e_0 = _xs_0["enter"];
    const _l_0 = _xs_0["leave"];
    const _rest_0 = _xs_0["rest"];
    const _x_0 = $$elapsed(_e_0, _l_0, _high_0);
    const _x_1 = $$elapsed(_e_0, _l_0, _low_0);
    const _x_2 = (_x_0 < _x_1 ? 0 : _x_0 - _x_1);
    const _x_3 = $$area(_rest_0, _low_0, _high_0);
    return nat_chk(_x_2 + _x_3);
  }
}

function $tick_area(_n_0, _xs_0, _low_0) {
  if (_n_0 == 0) {
    return 0;
  } else {
    const _prev_0 = (_n_0 - 1);
    const _x_0 = $$tick_area(_prev_0, _xs_0, _low_0);
    const _x_1 = $$wip(_xs_0, nat_chk(_low_0 + _prev_0));
    return nat_chk(_x_0 + _x_1);
  }
}

function $keep_blocker(_done_0, _key_0, _rest_0) {
  if (_done_0) {
    return _rest_0;
  } else {
    return {$: "Con", "head": _key_0, "tail": _rest_0};
  }
}

function $blockers(_xs_0) {
  if (_xs_0.$ === "NoEdge") {
    return {$: "Nil"};
  } else {
    const _k_0 = _xs_0["key"];
    const _d_0 = _xs_0["done"];
    const _rest_0 = _xs_0["rest"];
    return $keep_blocker(_d_0, _k_0, $$blockers(_rest_0));
  }
}

function $actionable(_done_0, _missing_0) {
  if (!_done_0) {
    if (_missing_0.$ === "Nil") {
      return true;
    } else {
      return false;
    }
  } else {
    return false;
  }
}

function $left_of(_tree_0, _k_0) {
  if (_tree_0.$ === "ForkAt") {
    const _split_0 = _tree_0["split"];
    return (_k_0 < _split_0);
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
      if (_tree_0.$ === "Nobody") {
        return {$: "MissingKey"};
      } else if (_tree_0.$ === "Person") {
        const _j_0 = _tree_0["key"];
        const _d_0 = _tree_0["done"];
        return $Bool_pick($$Nat_is_eq(_k_0, _j_0), {$: "Listed", "done": _d_0}, {$: "MissingKey"});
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

function $status(_tree_0, _k_0) {
  return $seek(_tree_0, _k_0, $$left_of(_tree_0, _k_0));
}

function $present(_s_0) {
  if (_s_0.$ === "Listed") {
    return true;
  } else {
    return false;
  }
}

function $finished(_s_0) {
  if (_s_0.$ === "Listed") {
    const _d_0 = _s_0["done"];
    return _d_0;
  } else {
    return false;
  }
}

function $resolve(_xs_0, _tree_0) {
  if (_xs_0.$ === "Nil") {
    return {$: "NoEdge"};
  } else {
    const _k_0 = _xs_0["head"];
    const _t_0 = _xs_0["tail"];
    return {$: "Edge", "key": _k_0, "done": $$finished($$status(_tree_0, _k_0)), "rest": $$resolve(_t_0, _tree_0)};
  }
}

function $assess_status(_s_0, _bad_0) {
  if (_s_0.$ === "Listed") {
    const _t_0 = _s_0["done"];
    if (!_t_0) {
      return {$: "Verdict", "start": $$actionable(false, _bad_0), "held": _bad_0};
    } else {
      return {$: "Verdict", "start": false, "held": {$: "Nil"}};
    }
  } else {
    return {$: "Verdict", "start": false, "held": {$: "Nil"}};
  }
}

function $assess(_tree_0, _k_0, _keys_0) {
  return $assess_status($$status(_tree_0, _k_0), $$blockers($$resolve(_keys_0, _tree_0)));
}

function $Bool_pick(_c_0, _a_0, _b_0) {
  if (!_c_0) {
    return _b_0;
  } else {
    return _a_0;
  }
}

function $Bool_not(_b_0) {
  if (!_b_0) {
    return true;
  } else {
    return false;
  }
}

function $Bool_and(_a_0, _b_0) {
  if (!_a_0) {
    return false;
  } else {
    return _b_0;
  }
}

function $Nat_is_le(_a_0, _b_0) {
  return $Cmp_is_le(cmp_new(_a_0, _b_0));
}

function $Nat_is_eq(_a_0, _b_0) {
  return $Cmp_is_eq(cmp_new(_a_0, _b_0));
}

function $Cmp_is_le(_c_0) {
  if (_c_0.$ === "GT") {
    return false;
  } else {
    return true;
  }
}

function $Cmp_is_eq(_c_0) {
  if (_c_0.$ === "EQ") {
    return true;
  } else {
    return false;
  }
}

const $$Bool_pick = $Bool_pick;
const $$stamp = $stamp;
const $$goes_first = $goes_first;
const $$insert_at = $insert_at;
const $$ordered = $ordered;
const $$lane = $lane;
const $$partition = $partition;
const $$Nat_is_le = $Nat_is_le;
const $$Bool_and = $Bool_and;
const $$active = $active;
const $$wip = $wip;
const $$crossed = $crossed;
const $$crossings = $crossings;
const $$inside = $inside;
const $$total = $total;
const $$elapsed = $elapsed;
const $$area = $area;
const $$tick_area = $tick_area;
const $$blockers = $blockers;
const $$Nat_is_eq = $Nat_is_eq;
const $$left_of = $left_of;
const $$status = $status;
const $$finished = $finished;
const $$resolve = $resolve;
const $$actionable = $actionable;export default {
  "lane_of": run_lib((a0,a1,a2,a3) => run_loop($lane_of(a0,str_in(a1),nat_in(a2),nat_in(a3))), 4),
  "stamp": run_lib((a0) => run_loop($stamp(a0)), 1),
  "lane": run_lib((a0) => run_loop($lane(a0)), 1),
  "goes_first": run_lib((a0,a1) => run_loop($goes_first(a0,a1)), 2),
  "insert_at": run_lib((a0,a1,a2) => run_loop($insert_at(a0,a1,a2)), 3),
  "ordered": run_lib((a0) => run_loop($ordered(a0)), 1),
  "push": run_lib((a0,a1,a2) => run_loop($push(a0,a1,a2)), 3),
  "partition": run_lib((a0) => run_loop($partition(a0)), 1),
  "order_piles": run_lib((a0) => run_loop($order_piles(a0)), 1),
  "lanes": run_lib((a0) => run_loop($lanes(a0)), 1),
  "fresh": run_lib((a0,a1,a2) => run_loop($fresh(nat_in(a0),nat_in(a1),nat_in(a2))), 3),
  "active": run_lib((a0,a1,a2) => run_loop($active(nat_in(a0),nat_in(a1),nat_in(a2))), 3),
  "wip": run_lib((a0,a1) => run_loop($wip(a0,nat_in(a1))), 2),
  "crossed": run_lib((a0,a1,a2,a3,a4) => run_loop($crossed(nat_in(a0),nat_in(a1),nat_in(a2),nat_in(a3),a4)), 5),
  "crossings": run_lib((a0,a1,a2,a3) => run_loop($crossings(a0,nat_in(a1),nat_in(a2),a3)), 4),
  "inside": run_lib((a0,a1,a2,a3) => run_loop($inside(nat_in(a0),nat_in(a1),nat_in(a2),nat_in(a3))), 4),
  "total": run_lib((a0,a1,a2) => run_loop($total(a0,nat_in(a1),nat_in(a2))), 3),
  "elapsed": run_lib((a0,a1,a2) => run_loop($elapsed(nat_in(a0),nat_in(a1),nat_in(a2))), 3),
  "area": run_lib((a0,a1,a2) => run_loop($area(a0,nat_in(a1),nat_in(a2))), 3),
  "tick_area": run_lib((a0,a1,a2) => run_loop($tick_area(nat_in(a0),a1,nat_in(a2))), 3),
  "keep_blocker": run_lib((a0,a1,a2) => run_loop($keep_blocker(a0,nat_in(a1),a2)), 3),
  "blockers": run_lib((a0) => run_loop($blockers(a0)), 1),
  "actionable": run_lib((a0,a1) => run_loop($actionable(a0,a1)), 2),
  "left_of": run_lib((a0,a1) => run_loop($left_of(a0,nat_in(a1))), 2),
  "seek": run_lib((a0,a1,a2) => run_loop($seek(a0,nat_in(a1),a2)), 3),
  "status": run_lib((a0,a1) => run_loop($status(a0,nat_in(a1))), 2),
  "present": run_lib((a0) => run_loop($present(a0)), 1),
  "finished": run_lib((a0) => run_loop($finished(a0)), 1),
  "resolve": run_lib((a0,a1) => run_loop($resolve(a0,a1)), 2),
  "assess_status": run_lib((a0,a1) => run_loop($assess_status(a0,a1)), 2),
  "assess": run_lib((a0,a1,a2) => run_loop($assess(a0,nat_in(a1),a2)), 3),
};
