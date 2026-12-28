// SPDX-License-Identifier: CC0-1.0
import { flow, fresh, turnover } from '../../flow/flow.mjs';
import attention from '../../flow/attention/kernel.mjs';

export const DAY = 86_400_000, LIVE_MS = 40_000;
const SLOT = DAY / 48;

export function history() {
  return { past: new Map(), first: null, era: 0 };
}

export function append(log, events) {
  for (const event of events) {
    if ('setup' in event) { log.first ??= event.setup; continue; }
    if ('reset' in event) {
      if (log.first !== null) log.first = event.reset;
      log.era++;
      continue;
    }
    const list = log.past.get(event.key) ?? log.past.set(event.key, []).get(event.key);
    list.push({ ...event, era: log.era });
  }
}

function stays({ past, era, first }, now) {
  const all = [];
  for (const list of past.values()) {
    let enter = null, state = '';
    for (const row of list) {
      state = row.state || state;
      if (row.era !== era) {
        enter = state === 'done' ? null : first;
        continue;
      }
      if (state === 'done') {
        if (enter !== null) all.push({ enter, leave: row.at });
        enter = null;
      } else enter ??= row.at;
    }
    if (enter !== null) all.push({ enter, leave: now + SLOT });
  }
  return all;
}

function pathFor(samples) {
  const top = Math.max(1, ...samples.filter((n) => n !== null));
  return samples.map((n, i) => {
    if (n === null) return '';
    const start = i === 0 || samples[i - 1] === null;
    const end = i === samples.length - 1 || samples[i + 1] === null;
    return `${start ? 'M' : 'L'}${i * 10} ${37 - (n / top) * 34}${end ? `H${(i + 1) * 10}` : ''}`;
  }).join('');
}

export function chart(log, { now, asOf, unreadable }) {
  const live = fresh({ now, asOf, limit: LIVE_MS });
  const valid = Number.isSafeInteger(asOf) && asOf > 0 && asOf <= now;
  const complete = valid && log.first !== null && !unreadable;
  const to = live && asOf >= DAY ? asOf : now, from = to - DAY;
  const intervals = stays(log, now);
  const { wip } = flow({ stays: intervals, from, buckets: 48, size: SLOT });
  const samples = wip.map((n, i) => {
    const lo = from + i * SLOT;
    const sample = attention.observe(complete, log.first ?? 0, valid ? asOf : 0, lo, lo + SLOT, n);
    return sample.$ === 'Measured' ? sample.count : null;
  });
  const gaps = samples.filter((n) => n === null).length;
  const movements = gaps ? null : turnover({ stays: intervals, from, to });
  return { live, gaps, movements, path: pathFor(samples) };
}
