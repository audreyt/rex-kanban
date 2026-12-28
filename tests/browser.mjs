// SPDX-License-Identifier: CC0-1.0
import assert from 'node:assert/strict';
import { join } from 'node:path';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import board from '../web/page/gen/board.mjs';

const ow = await import(process.env.OMOWRIGHT_ENTRY || 'omowright');
const root = join(import.meta.dir, '..');
const shell = await Bun.file(join(root, 'web/page/index.html')).text();
const attachment = [
  '### Details', '- [ ] Keep', '- [ ] Revise', 'Text after the choices.',
  '```', ' '.repeat(260) + 'LINE-END', '```', '字'.repeat(100),
  ...Array.from({ length: 72 }, (_, i) => `Row-${String(i).padStart(3, '0')}`),
].join('\n');
const sha = new Bun.CryptoHasher('sha256').update(attachment).digest('hex');
const now = Date.now();
const ledger = [
  `setup\t${now}\tsetup1\t${now + 864000000}\t.`,
  `board\t${now}\tb1\ttest-board\t.`,
  board.job_line('e1', 'draft', 'Draft review', 'running', 'Read', 'Preview', 'Next step'),
  board.note_line('e2', 'note1', 'Details', 'draft', 'web', 'Details\nReply: Previous reply'),
  `ask\t${now}\te3\tdraft\tsend\tContinue?\tReview this draft.\tLast field\t\t\t\t\t.`,
].join('\n') + '\n';
const fixture = `
import { begin, more, heard } from '/page/view.js';
import { confirmWords } from '/page/review.js';
import { holdCardBanner } from '/page/card.js';
import { setLang } from '/page/i18n.js';
window.addEventListener('error', e => { document.body.dataset.problem = e.message; });
window.addEventListener('unhandledrejection', e => { document.body.dataset.problem = String(e.reason); });
setLang(location.search.includes('zh') ? 'zh-TW' : 'en');
window.showHold = () => {
  const held = ${JSON.stringify('field: Note  one\\n\\n\\n' + ' '.repeat(260) + 'TAIL [sample] ' + '字'.repeat(80) + '\nexpires: 123456789\n')};
  const root = document.getElementById('detail-body');
  root.replaceChildren(holdCardBanner([{ op:'answer', qid:9, state:'pending', signText:held }],
    {can:{write:false,card:true,sign:false}}));
  root.querySelector('.hold-banner').scrollIntoView();
};
begin({
  can: {write:true, card:true, sign:true},
  opened() {},
  context: async () => (${JSON.stringify({ text: attachment, sha })}),
  sign: async ({expectedPrefix}) => {
    const result = await confirmWords(expectedPrefix + 'wn' + '1'.repeat(32) + '\\nexpires: 123456789\\n');
    document.body.dataset.decision = String(result);
  },
});
document.getElementById('gate').hidden = true;
document.getElementById('board').hidden = false;
more(${JSON.stringify(ledger)});
heard(Date.now());`;

const server = Bun.serve({
  hostname: '127.0.0.1', port: 0,
  fetch(req) {
    const path = new URL(req.url).pathname;
    if (path === '/') return new Response(shell, {headers: {'Content-Type': 'text/html'}});
    if (path === '/page/door.js') return new Response(fixture, {headers: {'Content-Type': 'text/javascript'}});
    if (!/^\/(?:page|flow)\/[\w./-]+$|^\/icon.svg$/.test(path)) return new Response(null, {status: 404});
    return new Response(Bun.file(join(root, path.startsWith('/flow/') ? '' : 'web', path)));
  },
});
const profile = mkdtempSync(join(tmpdir(), 'board-browser-'));
const browserArgs = ['--headless', '--no-first-run', '--disable-dev-shm-usage', `--user-data-dir=${profile}`];
if (process.env.ISOLATED_CHROMIUM === '1') browserArgs.push('--no-sandbox');
const browser = await ow.connectPipe({
  browserPath: process.env.CHROME_BIN || ow.detectBrowsers().find((b) => b.installed)?.binary,
  browserArgs, storageRoot: profile,
});
try {
  const page = await browser.newTab('about:blank');
  for (const device of ['desktop-1440', 'iphone-14']) {
    await ow.emulate(page, device);
    for (const theme of ['light', 'dark']) {
      const key = `${device}-${theme}`;
      const shot = async (stage) => {
        if (process.argv[2]) await Bun.write(join(process.argv[2], `${key}-${stage}.png`), await page.screenshot());
      };
      await page.emulateMedia({ colorScheme: theme, reducedMotion: 'reduce' });
      await page.goto(`${server.url}?${theme === 'dark' ? 'zh' : 'en'}`);
      await page.locator('#lane-waiting .card .name').click();
      try {
        await page.waitForFunction(() => document.querySelector('.question[data-ready=true] .agent-context pre')?.textContent.includes('Row-071'), undefined, { timeout: 6000 });
      } catch (error) {
        await shot('failure');
        console.error(await page.evaluate(() => ({
          problem: document.body.dataset.problem,
          opened: document.querySelector('#board').dataset.open,
          heading: document.querySelector('#detail-body h2')?.textContent,
          question: document.querySelector('.question')?.dataset.ready,
        })));
        throw error;
      }
      const detail = await page.evaluate(() => {
        const pre = document.querySelector('.question .agent-context pre');
        const rows = pre.textContent.split('\n');
        const packed = rows.map((line,i) => (i && line.startsWith('| ') ? '\n' : '') + line.slice(2,-1)).join('');
        const text = packed.replace(/~([snbu])(\d+);/g, (_,tag,n) => {
          if (tag === 'u') return String.fromCodePoint(Number(n));
          return ({s:' ',n:'\\n',b:'\n'})[tag].repeat(Number(n));
        });
        return { text, overflow: pre.scrollWidth - pre.clientWidth, width: innerWidth,
          framed: rows.every((line) => /^[|>] .*\|$/.test(line)) && packed.includes('~s260;') };
      });
      assert.equal(detail.text, attachment);
      assert(detail.framed);
      assert.equal(detail.overflow, 0);
      assert.equal(detail.width, device === 'iphone-14' ? 390 : 1440);
      await shot('context');
      await page.locator('.question button.main-button').click();
      await page.waitForFunction(() => !!document.querySelector('.review[open]'), undefined, { timeout: 6000 });
      const evidence = await page.evaluate(async () => {
        const pre = document.querySelector('.review pre');
        const button = document.querySelector('.review .main-button');
        const paint = () => new Promise((done) => requestAnimationFrame(() => requestAnimationFrame(done)));
        await paint();
        const start = button.disabled;
        pre.scrollTop = pre.scrollHeight;
        await paint();
        const skipped = button.disabled;
        pre.scrollTop = 0;
        await paint();
        return { start, skipped, overflow: pre.scrollWidth - pre.clientWidth, height: pre.clientHeight,
          first: pre.textContent.includes('### Details'), last: pre.textContent.includes('LINE-END'),
          nonce: pre.textContent.includes('expires: 123456789'),
          utc: !!document.querySelector('.review .date-help')?.textContent.includes('1970-01-02T10:17:36.789Z'),
          framed: pre.textContent.startsWith('[BEGIN]\n| ') && pre.textContent.endsWith('\n[END]') &&
            pre.textContent.includes('~s260;') && pre.textContent.includes('\n> ') };
      });
      await shot('top');
      assert(evidence.start && evidence.skipped && evidence.first && evidence.last && evidence.nonce);
      assert(evidence.utc && evidence.framed);
      assert.equal(evidence.overflow, 0);
      const seen = await page.evaluate(async () => {
        const pre = document.querySelector('.review pre');
        const button = document.querySelector('.review .main-button');
        const node = pre.firstChild;
        const got = new Set();
        const offsets = [...node.textContent.matchAll(/Row-\d+/g)];
        let windows = 0;
        for (; windows < 100; windows++) {
          const bounds = pre.getBoundingClientRect();
          for (const match of offsets) {
            const range = new Range();
            range.setStart(node, match.index);
            range.setEnd(node, match.index + match[0].length);
            const r = range.getBoundingClientRect();
            if (r.left >= bounds.left && r.right <= bounds.right && r.top >= bounds.top && r.bottom <= bounds.bottom) got.add(match[0]);
          }
          if (!button.disabled || pre.scrollTop + pre.clientHeight >= pre.scrollHeight - 1) break;
          pre.scrollTop += Math.max(1, Math.floor(pre.clientHeight * 0.65));
          await new Promise((done) => requestAnimationFrame(() => requestAnimationFrame(done)));
        }
        await new Promise((done) => requestAnimationFrame(() => requestAnimationFrame(done)));
        return { count: got.size, enabled: !button.disabled, windows: windows + 1 };
      });
      await shot('bottom');
      console.log(JSON.stringify({ key, width: detail.width, evidence, seen }));
      assert.equal(seen.count, 72);
      assert(seen.enabled);
      await page.locator('.review .plain-button').click();
      await page.waitForFunction(() => document.body.dataset.decision === 'false', undefined, { timeout: 3000 });
      await page.evaluate(() => window.showHold());
      await page.waitForFunction(() => document.querySelector('.hold-sign-text')?.textContent.includes('[END]'), undefined, {timeout: 3000});
      const held = await page.evaluate(() => {
        const item = document.querySelector('.hold-item');
        const pre = item.querySelector('pre');
        const parts = pre.textContent.split('\n');
        return {controls: item.querySelectorAll('button').length, withdraw: !!item.querySelector('.hold-cancel-btn'),
          counted: pre.textContent.includes('~n3;') && pre.textContent.includes('~s260;') && pre.textContent.includes('TAIL'),
          overflow: pre.scrollWidth - pre.clientWidth, markers: parts.slice(1,-1).every((row) => /^[|>] .*\|$/.test(row))};
      });
      assert.deepEqual(held, {controls: 1, withdraw: true, counted: true, overflow: 0, markers: true});
      await shot('hold');
    }
  }
  console.log('PASS browser: full context, wrapped code, skipped window blocked, contiguous reading, cancel');
  console.log('PASS hold banner: frames, whitespace counts, UTC and withdraw-only UI');
} finally {
  await browser.close();
  server.stop(true);
  rmSync(profile, { recursive: true, force: true });
}
