// SPDX-License-Identifier: CC0-1.0
import assert from 'node:assert/strict';
import { chmodSync, mkdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { hasRoom, invalidNote, makeRoom, phoneSocket, validClock } from './resources.mjs';
import { Answers, choiceNote } from './page/answers.js';
import { STRINGS } from './page/i18n.js';
import board from './page/gen/board.mjs';

export function checkResources() {
  assert(validClock(281474976710650));
  assert(!validClock(281474976710651) && !validClock(Number.MAX_SAFE_INTEGER));
  assert(invalidNote('\u202e') && invalidNote('\u2069') && !invalidNote('今天\nTomorrow'));
  for (const phone of [true, false]) {
    const full = Array.from({ length: 12 }, (_, i) => ({ phone, keyId: String(i % 2) }));
    assert.equal(hasRoom(full, !phone, '0'), true, 'independent streams');
    assert.equal(hasRoom(full, phone, '3'), false, 'role quota');
    assert.equal(hasRoom(full.filter((s) => s.keyId === '0'), phone, '0'), false, 'key quota');
  }
  const sessions = new Map(Array.from({ length: 6 }, (_, i) => [i, { keyId: 'a' }]));
  const revoked = [];
  sessions.set(6, { keyId: 'b' });
  makeRoom(sessions, 'a', (id) => revoked.push(id));
  assert.deepEqual(revoked, [0]);
  assert.equal(sessions.has(6), true);
  assert.throws(() => phoneSocket('/tmp/board', { phonePort: 7431 }), /Remove phonePort/);
  assert.equal(phoneSocket('/tmp/board', {}), '/tmp/board/web/phone.sock');
}

export function checkRecords() {
  const long = '字'.repeat(50_000);
  assert.equal(board.has_hidden(long), false);
  assert.equal(board.has_hidden(`${long}\u200b`), true);
  assert.equal(board.approval_lines(long).head, `| ${long}|`);
  for (let width = 8; width <= 200; width++) {
    const text = `field: ${' '.repeat(width * 2)}tail\\n\\n\\n文[example]~|>`;
    const rows = [];
    for (let row = board.review_rows(text, width - 3); row.$ === 'Con'; row = row.tail) rows.push(row.head);
    assert(rows.length > 1 && rows[0].startsWith('| ') && rows.slice(1).every((row) => row.startsWith('> ')));
    assert(rows.every((row) => row.endsWith('|') && row.replaceAll('文', 'xx').length <= width));
    const body = rows.map((row) => row.slice(2, -1)).join('');
    assert.equal(body, `field:~s${width * 2 + 1};tail~n3;文~u91;example~u93;~u126;~u124;~u62;`);
  }
  for (const copy of Object.values(STRINGS)) {
    const answers = new Answers();
    const body = choiceNote(copy, 'Pick', { label: 'A', detail: 'First\nSecond' }, 'none', 'note');
    answers.add(board.note_line('e1', 'n', 'title', 'task', 'web', body) + '\n');
    const answer = answers.get('task', 'Pick');
    assert.equal(answer?.choice, true, 'localized choice');
    assert.equal(answer.text, 'A — First\nSecond');
    assert.equal(answer.note, 'note');
  }
  const state = board.feed(board.start(), 'policy\t100\twr_test\tsigners\trow1\\nrow2\\n\tprotected\t.\n');
  assert.equal(JSON.parse(board.board_json(state)).signers, 'row1\nrow2\n', 'signer change');
}

export async function checkBoard(dir) {
  const test = join(dir, 'guard.c');
  const binary = join(dir, 'guard');
  const src = join(import.meta.dir, '../src/board_guard.c');
  writeFileSync(test, `#define _POSIX_C_SOURCE 200809L
#define KB_BOARD_CASES
#include ${JSON.stringify(src)}
int main(int n, char **a) {
  if (n == 3) return kb_board_flags(a[1], a[2], 0) == 1 ? 0 : 1;
  struct stat root;
  if (lstat(a[1], &root)) return 2;
  root.st_uid ^= 1;
  return kb_member(a[1], "ledger", &root, 0, 0, 0) ? 0 : 1;
}
`);
  const compile = await Bun.$`cc -std=c11 -o ${binary} ${test}`.quiet().nothrow();
  assert.equal(compile.exitCode, 0, compile.stderr.toString());
  const data = join(dir, 'board'), keys = join(data, 'allowed_signers');
  mkdirSync(data, { mode: 0o700 });
  const status = async () => (await Bun.$`${binary} ${data} ${keys}`.quiet().nothrow()).exitCode;
  assert.equal(await status(), 0, 'private board');
  chmodSync(data, 0o777);
  assert.equal(await status(), 1, 'directory mode');
  chmodSync(data, 0o700);
  writeFileSync(join(data, 'ledger'), '', { mode: 0o600 });
  const foreign = await Bun.$`${binary} ${data} ${keys} foreign`.quiet().nothrow();
  assert.equal(foreign.exitCode, 1, 'ledger owner');
  chmodSync(join(data, 'ledger'), 0o666);
  assert.equal(await status(), 1, 'ledger mode');
}
