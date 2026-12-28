// SPDX-License-Identifier: CC0-1.0
import K from "./kernel.mjs";

const nat = n => Number.isSafeInteger(n) && n >= 0;
const fields = ["waiting", "ready", "stopped", "working", "done"];
const maxBendSum = 2 ** 48 - 1;
const stayChunk = 1000;

function natural(n) {
  if (!nat(n)) throw new RangeError("expected a nonnegative safe integer");
  return n;
}

export function lanes(cards) {
  let rows = { $: "End" };
  for (let idx = cards.length - 1; idx >= 0; idx--) {
    const { waiting, state, newsAt, seenAt, since } = cards[idx];
    if (typeof waiting !== "boolean" || typeof state !== "string") throw new TypeError("invalid card state");
    const lane = K.lane_of(waiting, state, natural(newsAt), natural(seenAt));
    rows = { $: "More", head: { $: "Card", idx, since: natural(since), lane }, tail: rows };
  }
  const piles = K.lanes(rows);
  const result = {};
  for (const name of fields) {
    const indices = [];
    for (let p = piles[name]; p.$ !== "End"; p = p.tail) indices.push(p.head.idx);
    result[name] = indices;
  }
  return result;
}

export function fresh({ now, asOf, limit }) {
  return nat(now) && nat(asOf) && nat(limit) && K.fresh(now, asOf, limit);
}

function stayList(stays, start, count) {
  let part = { $: "NoStay" };
  for (let j = Math.min(start + count, stays.length) - 1; j >= start; j--) {
    const { enter, leave } = stays[j];
    part = { $: "Stay", enter: natural(enter), leave: natural(leave), rest: part };
  }
  return part;
}

export function turnover({ stays, from, to }) {
  natural(from); natural(to);
  if (from > to) throw new RangeError("from must not exceed to");
  if (!Array.isArray(stays)) throw new TypeError("expected an array of stays");
  let arrivals = 0, departures = 0;
  for (let i = 0; i < stays.length; i += stayChunk) {
    const part = stayList(stays, i, stayChunk);
    arrivals += K.crossings(part, from, to, true);
    departures += K.crossings(part, from, to, false);
  }
  return { arrivals, departures };
}

export function flow({ stays, from, buckets, size }) {
  natural(from); natural(buckets); natural(size);
  if (!size) throw new RangeError("size must be positive");
  const high = natural(from + buckets * size);
  if (!Array.isArray(stays)) throw new TypeError("expected an array of stays");
  const inside = [];
  const wip = new Array(buckets).fill(0);
  // Bound every generated Nat.add, without imposing a 48-bit bound on epoch timestamps.
  const span = Math.min(maxBendSum, Math.max(high - from, 1));
  const count = Math.min(stayChunk, Math.floor(maxBendSum / span));
  let area = 0, total = 0;
  for (let i = 0; i < stays.length; i += count) {
    const part = stayList(stays, i, count);
    for (let p = part; p.$ !== "NoStay"; p = p.rest) inside.push(K.inside(p.enter, p.leave, from, high));
    for (let j = 0; j < buckets; j++) wip[j] += K.wip(part, from + j * size);
    for (let low = from; low < high;) {
      const end = low + Math.min(span, high - low);
      area = natural(area + K.area(part, low, end));
      total = natural(total + K.total(part, low, end));
      low = end;
    }
  }
  return { wip, inside, area, total };
}

export function ready(cards) {
  const ids = new Map(), keys = [];
  function id(key) {
    if (typeof key !== "string" && !nat(key)) throw new TypeError("invalid card key");
    if (!ids.has(key)) { ids.set(key, keys.length); keys.push(key); }
    return ids.get(key);
  }
  for (const card of cards) {
    if (ids.has(card.key)) throw new TypeError("duplicate card key");
    if (typeof card.done !== "boolean" || !Array.isArray(card.after)) throw new TypeError("invalid dependency card");
    id(card.key);
  }
  function directory(low, high) {
    if (low === high) return { $: "Nobody" };
    if (low + 1 === high) return { $: "Person", key: low, done: cards[low].done };
    const split = low + Math.floor((high - low) / 2);
    return { $: "ForkAt", split, left: directory(low, split), right: directory(split, high) };
  }
  const roster = directory(0, cards.length);
  const ready = [], blockedBy = {};
  for (const [i, card] of cards.entries()) {
    let after = { $: "Nil" };
    for (let j = card.after.length - 1; j >= 0; j--) {
      after = { $: "Con", head: id(card.after[j]), tail: after };
    }
    const verdict = K.assess(roster, i, after);
    if (verdict.start) ready.push(i);
    else if (verdict.held.$ !== "Nil") {
      const reasons = [];
      for (let p = verdict.held; p.$ !== "Nil"; p = p.tail) reasons.push(keys[p.head]);
      blockedBy[i] = reasons;
    }
  }
  return { ready, blockedBy };
}
