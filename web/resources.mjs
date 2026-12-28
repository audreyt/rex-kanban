// SPDX-License-Identifier: CC0-1.0
import board from './page/gen/board.mjs';
import { join } from 'node:path';
import { chmodSync, lstatSync, unlinkSync } from 'node:fs';

export function validClock(ms) {
  return Number.isSafeInteger(ms) && ms > 0 && ms <= 281_474_976_710_650;
}

export function invalidNote(text) {
  return /[\x00-\x08\x0b\x0c\x0e-\x1f\x7f-\x9f\p{Bidi_Control}]/u.test(text);
}

export function phoneSocket(data, raw) {
  const path = join(data, 'web', 'phone.sock');
  if (!board.phone_ready(Buffer.byteLength(path) <= 103, raw.phonePort !== undefined)) {
    throw new Error('Remove phonePort and point the HTTPS proxy at web/phone.sock. Use a board path short enough for a Unix socket (103 bytes including the socket name).');
  }
  return path;
}

export function listenPhone(unix, fetch, maxRequestBodySize) {
  const st = lstatSync(unix, { throwIfNoEntry: false });
  if (st) {
    if (!st.isSocket() || st.uid !== process.geteuid()) throw new Error('Unexpected file at phone socket path.');
    unlinkSync(unix);
  }
  const server = Bun.serve({ unix, idleTimeout: 10, maxRequestBodySize, fetch });
  chmodSync(unix, 0o600);
  return server;
}

export function hasRoom(listeners, phone, keyId) {
  let desktop = 0, mobile = 0, own = 0;
  for (const item of listeners) {
    if (item.phone) mobile++;
    else desktop++;
    if (item.phone === phone && item.keyId === keyId) own++;
  }
  return board.stream_slot(phone, desktop, mobile, own);
}

export function makeRoom(sessions, keyId, revoke) {
  const prior = [...sessions].filter(([, item]) => item.keyId === keyId);
  for (const [digest] of prior.slice(0, Math.max(0, prior.length - 5))) {
    sessions.delete(digest);
    revoke?.(digest);
  }
}
