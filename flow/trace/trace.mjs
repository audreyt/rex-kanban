// SPDX-License-Identifier: CC0-1.0
import K from "./kernel.mjs";

// Only unfinished cards and their remaining blockers. Intern listed keys
// first so that a dangling reference always falls outside the directory.
export function trace(cards, start) {
  if (!Array.isArray(cards)) throw new TypeError("expected dependency cards");
  const ids = new Map(), keys = [];
  function intern(key) {
    if (typeof key !== "string") throw new TypeError("expected a string key");
    if (!ids.has(key)) {
      ids.set(key, keys.length);
      keys.push(key);
    }
    return ids.get(key);
  }
  for (const { key } of cards) {
    if (ids.has(key)) throw new TypeError("duplicate card key");
    intern(key);
  }
  if (!ids.has(start)) throw new RangeError("start must name a listed card");

  function directory(low, high) {
    if (low + 1 === high) {
      const { after } = cards[low];
      const link = after === null ? { $: "Free" } : { $: "Needs", target: intern(after) };
      return { $: "Leaf", key: low, link };
    }
    const split = low + Math.floor((high - low) / 2);
    return { $: "Fork", split, left: directory(low, split), right: directory(split, high) };
  }

  const trail = K.trace(directory(0, cards.length), ids.get(start));
  switch (trail.$) {
    case "Action":
    case "Missing":
    case "Cycle": {
      const path = [keys[trail.key]];
      for (let p = trail.past; p.$ !== "Nil"; p = p.tail) path.push(keys[p.head]);
      return { kind: trail.$.toLowerCase(), path: path.reverse() };
    }
    default: throw new Error(`unexpected trail: ${trail.$}`);
  }
}
