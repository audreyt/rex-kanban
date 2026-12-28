// SPDX-License-Identifier: CC0-1.0
import core from './gen/board.mjs';
import { fresh } from '../../flow/flow.mjs';
import { append, chart, history, DAY, LIVE_MS } from './chart.js';
import { acknowledge, busy, holdCardBanner, nextStep, onTap, part, questionBox, waitingFor } from './card.js';
export { busy };
import { clearChoiceDrafts, contextOf, prompts } from './context.js';
import { Answers, promptOf } from './answers.js';
import { signOf } from './signs.js';
import { formatSpan, formatWhen, lang, onLangChange, setLang, t } from './i18n.js';

const LANE_IDS = ['stopped', 'waiting', 'working', 'ready', 'done'];
const QUIET = ['stopped', 'done'];
const HISTORY = 12;
const THEME_KEY = 'rex-kanban-theme';

export const $ = (id) => document.getElementById(id);

const MIXED_LATIN_RE = /[A-Za-z]/;
const MIXED_CONFUSABLE_SCRIPT_RE = /[\p{Script=Cyrillic}\p{Script=Greek}\p{Script=Armenian}\p{Script=Cherokee}\p{Script=Georgian}\p{Script=Coptic}\p{Script=Lisu}\p{Script=Deseret}\p{Script=Osage}]/u;
const FULLWIDTH_ASCII_RE = /[\uFF01-\uFF5E]/;
const MATH_ALNUM_RE = /[\u{1D400}-\u{1D7FF}]/u;
const ROMAN_NUM_RE = /[\u2160-\u2188]/;
const LATIN_LOOKALIKE_RE = /[\u0131\u0251\u0261\u017F\u1D00-\u1DBF\uA720-\uA7FF]/;
const COMBINING_OVERLAY_RE = /[\u0334-\u0338\u20D0-\u20FF]/;
const WIDE_SPACE_RE = /[\u00A0\u1680\u2000-\u200A\u202F\u205F]/;
const IDEO_SPACE_PAD_RE = /\u3000{2,}|[A-Za-z0-9]\u3000|\u3000[A-Za-z0-9]/;
const DIGIT_LOOKALIKE_RE = /\b(?=[A-Za-z0-9]*\d)(?=[A-Za-z0-9]*[OIl])[0-9OIl]{3,}\b/;
const FAKE_UI_RE = /(?:kanban-(?:answer|renew|resume|clock-reset)-v\d|text you will sign|(?:checked|verified|approved)\s+by\s+rex-kanban|rex-kanban\s+security\s+check|[─═━]{6,})/i;
const EMAIL_OR_HOST_RE = /[@.]/;

export function visibleText(raw) {
  return core.visible_text(String(raw ?? ''));
}

export function formatSignDisplay(raw, cells, framed = true) {
  const lines = [];
  for (let list = core.review_rows(raw, cells); list.$ === 'Con'; list = list.tail) lines.push(list.head);
  if (!lines.length) return '';
  return framed ? ['[BEGIN]', ...lines, '[END]'].join('\n') : lines.join('\n');
}

export function dateHelp(raw) {
  const moments = [];
  for (const line of raw.split('\n')) {
    const field = /^(expires|current_sunset|new_sunset|from_last_at|to_time): (\d+)$/u.exec(line);
    if (!field) continue;
    const [, label, digits] = field;
    const ms = Number(digits);
    if (ms > 0 && ms <= 281474976710650) moments.push(`${label}: ${new Date(ms).toISOString()}`);
  }
  return moments.length ? make('small', { className: 'date-help', textContent: `${t().dateHelp} ${moments.join(' · ')}` }) : null;
}

export function signedRows(pre, words, framed = true) {
  let width = 0, font = '', expected = '';
  return () => {
    const css = getComputedStyle(pre);
    if (width !== pre.clientWidth || font !== css.font) {
      width = pre.clientWidth;
      font = css.font;
      pre.textContent = '0000000000';
      const ruler = document.createRange();
      ruler.selectNodeContents(pre);
      const unit = ruler.getBoundingClientRect().width / 10;
      const room = width - parseFloat(css.paddingLeft) - parseFloat(css.paddingRight);
      let cells = unit > 0 ? Math.floor(room / unit) - 4 : 0;
      expected = '';
      while (cells >= 4) {
        const text = formatSignDisplay(words, cells, framed);
        if (!text) break;
        pre.textContent = text;
        if (pre.scrollWidth <= pre.clientWidth) { expected = text; break; }
        cells = Math.floor(cells * 0.85);
      }
      if (!expected) pre.textContent = t().previewUnavailable;
    }
    return expected && pre.textContent === expected ? expected : '';
  };
}

function measuredText(words, framed) {
  const pre = make('pre', { className: framed ? 'hold-sign-text' : 'agent-text measured-text' });
  const layout = signedRows(pre, words, framed);
  const observer = new ResizeObserver(() => {
    if (pre.isConnected) layout();
    else observer.disconnect();
  });
  observer.observe(pre);
  return pre;
}

export const holdText = (words) => measuredText(words, true);
export const fieldText = (words) => measuredText(words, false);

export function hasDeceptiveText(raw) {
  const s = String(raw ?? '');
  if (/ {4,}|(?:\r?\n){2,}/u.test(s)) return true;
  if (core.has_hidden(s)) return true;
  if (FULLWIDTH_ASCII_RE.test(s)) return true;
  if (MATH_ALNUM_RE.test(s) || ROMAN_NUM_RE.test(s) || LATIN_LOOKALIKE_RE.test(s)) return true;
  if (COMBINING_OVERLAY_RE.test(s) || WIDE_SPACE_RE.test(s) || IDEO_SPACE_PAD_RE.test(s)) return true;
  if (DIGIT_LOOKALIKE_RE.test(s) || FAKE_UI_RE.test(s)) return true;
  const hasLatin = MIXED_LATIN_RE.test(s);
  for (const token of s.split(/\s+/)) {
    const hasConf = MIXED_CONFUSABLE_SCRIPT_RE.test(token);
    if (!hasConf) continue;
    if (MIXED_LATIN_RE.test(token)) return true;
    if (hasLatin || EMAIL_OR_HOST_RE.test(token)) return true;
  }
  return false;
}

const PLACE = /https?:\/\/[^\s<>"'`，。；：、！？（）「」『』【】《》]+[^\s<>"'`，。；：、！？（）「」『』【】《》.,;:!?)\]]/g;
export function linked(node, rawText) {
  const text = String(rawText ?? '');
  const parts = [];
  let end = 0;
  for (const { 0: words, index } of text.matchAll(PLACE)) {
    parts.push(visibleText(text.slice(end, index)));
    let validUrl = false;
    if (!core.has_hidden(words)) {
      try {
        const u = new URL(words);
        const sameHostOtherPort = typeof location !== 'undefined'
          && u.hostname.toLowerCase() === location.hostname.toLowerCase()
          && u.port !== location.port;
        validUrl = (u.protocol === 'http:' || u.protocol === 'https:') && !sameHostOtherPort;
      } catch {}
    }
    if (validUrl) {
      parts.push(make('a', {
        href: words,
        textContent: words,
        target: '_blank',
        rel: 'noopener noreferrer',
      }));
    } else {
      parts.push(visibleText(words));
    }
    end = index + words.length;
  }
  node.replaceChildren(...parts, visibleText(text.slice(end)));
  return node;
}

export const make = (tag, props = {}, ...children) => {
  const node = Object.assign(document.createElement(tag), props);
  node.append(...children.filter((child) => child !== null && child !== false && child !== undefined));
  return node;
};

let home = null, fold = core.start(), jobs = [], meta = null, asOf = 0, offlineState = false;
let openKey = null, showOld = false, shownDetail = '', shownFor = null, shownShape = '';
let openCardSnap = null;
const SETTLE_MS = 3000;
const calm = matchMedia('(prefers-reduced-motion: reduce)');
let log = history(), shownOrder = null;
const cards = new Map(), contexts = new Map(), contextHashes = new Map();
let answers = new Answers();
const drafts = new Map(), inFlight = new Set(), replies = new Map();

function applyTheme(mode) {
  if (mode === 'light' || mode === 'dark') document.documentElement.dataset.theme = mode;
  else delete document.documentElement.dataset.theme;
  try {
    if (mode) localStorage.setItem(THEME_KEY, mode);
    else localStorage.removeItem(THEME_KEY);
  } catch {}
  updateThemeButton();
}

function currentTheme() {
  const value = document.documentElement.dataset.theme;
  return value === 'light' || value === 'dark' ? value : '';
}

function updateThemeButton() {
  const btn = $('theme-toggle');
  if (!btn) return;
  const copy = t();
  const mode = currentTheme();
  const active = mode || 'auto';
  const label = mode === 'light' ? copy.themeLight : mode === 'dark' ? copy.themeDark : copy.themeAuto;
  for (const g of btn.querySelectorAll('[data-icon]')) g.hidden = g.dataset.icon !== active;
  btn.setAttribute('aria-label', `${label} — ${copy.themeToggle}`);
  btn.title = label;
}

export function applyChrome() {
  const copy = t();
  const h1Board = document.querySelector('#board .top h1');
  const h1Gate = document.querySelector('#gate h1');
  if (h1Board) h1Board.textContent = copy.title;
  if (h1Gate) h1Gate.textContent = copy.title;
  const langBtn = $('lang-toggle');
  if (langBtn) {
    langBtn.textContent = copy.switchLang;
    langBtn.setAttribute('aria-label', copy.switchLangLabel);
  }
  const gateLangBtn = $('gate-lang-toggle');
  if (gateLangBtn) {
    gateLangBtn.textContent = copy.switchLang;
    gateLangBtn.setAttribute('aria-label', copy.switchLangLabel);
  }
  updateThemeButton();
  const find = $('find');
  if (find) { find.placeholder = copy.searchPlaceholder; find.setAttribute('aria-label', copy.searchLabel); }
  const newBtn = $('new');
  if (newBtn) newBtn.textContent = copy.newWork;
  const leave = $('leave');
  if (leave) leave.textContent = copy.signOut;
  const closeBtn = $('close');
  if (closeBtn) closeBtn.textContent = copy.close;
  const detail = $('detail');
  if (detail) detail.setAttribute('aria-label', copy.cardDetail);
  const tabs = $('tabs');
  if (tabs) tabs.setAttribute('aria-label', copy.boardLanes);
  const flowSec = document.querySelector('.flow');
  if (flowSec) flowSec.setAttribute('aria-label', copy.pastDay);
  const replyLabel = document.querySelector('label[for="reply-words"]');
  if (replyLabel) replyLabel.textContent = copy.replyLabel;
  const replyWords = $('reply-words');
  if (replyWords) replyWords.placeholder = copy.replyPlaceholder;
  const replyBtn = document.querySelector('#reply button[type="submit"]');
  if (replyBtn && !replyBtn.disabled) replyBtn.textContent = copy.replySubmit;
  const composeTitle = $('compose-title');
  if (composeTitle) composeTitle.textContent = copy.composeTitle;
  const composeLabel = document.querySelector('label[for="compose-words"]');
  if (composeLabel) composeLabel.textContent = copy.composeLabel;
  const composeSubmit = document.querySelector('#compose-form button[type="submit"]');
  if (composeSubmit && !composeSubmit.disabled) composeSubmit.textContent = copy.composeSubmit;
  const composeCancel = $('compose-cancel');
  if (composeCancel) composeCancel.textContent = copy.cancel;
  const offlineBanner = $('offline-text');
  if (offlineBanner) offlineBanner.textContent = copy.offlineBanner;
  for (const id of LANE_IDS) {
    const heading = document.querySelector(`#lane-${id} header h2`);
    if (heading) heading.textContent = copy.lanes[id];
    const tabSpan = document.querySelector(`#tab-${id} span`);
    if (tabSpan) tabSpan.textContent = copy.tabLabels[id];
  }
  shownDetail = '';
  shownShape = '';
  if (meta) draw();
}

export function begin(where, key = null) {
  home = where;
  openKey = key;
  document.body.dataset.write = String(Boolean(home.can.write));
  document.body.dataset.card = String(Boolean(home.can.card || home.can.write));
  try {
    const savedTheme = localStorage.getItem(THEME_KEY);
    if (savedTheme === 'light' || savedTheme === 'dark') document.documentElement.dataset.theme = savedTheme;
  } catch {}
  applyChrome();
}

export function setOffline(value) {
  offlineState = Boolean(value);
  const bar = $('offline');
  if (bar) bar.hidden = !offlineState;
  if (meta) drawLive();
}

export const receipt = (eid) => core.outcome(fold, eid).split('\t');

export function more(news) {
  answers.add(news);
  let from = 0, rows = 0;
  const end = news.lastIndexOf('\n') + 1;
  for (let at = news.indexOf('\n'); at >= 0; at = news.indexOf('\n', at + 1)) {
    if (++rows < 128 && at + 1 !== end) continue;
    const chunk = news.slice(from, at + 1);
    append(log, JSON.parse(core.history_delta(fold, chunk)));
    fold = core.feed(fold, chunk);
    from = at + 1;
    rows = 0;
  }
  shownOrder = null;
  const previous = meta?.signers;
  meta = JSON.parse(core.board_json(fold));
  if (home.can.sign && previous !== meta.signers) {
    $('signers')?.remove();
    const ids = meta.signers.split('\n').filter(Boolean);
    if (ids.length || previous) {
      const added = ids.filter((id) => !previous?.includes(id));
      const banner = make('details', { id: 'signers', className: 'offline', open: Boolean(previous && added.length) },
        make('summary', { textContent: t().signerChange(ids.length, added.length) }),
        ...ids.map((id) => make('p', { textContent: `${added.includes(id) ? '+ ' : ''}${id}` })));
      $('notice').before(banner);
    }
  }
  jobs = meta.jobs;
  const positions = new Map(meta.keys.toReversed().map((key, i) => [key, i]));
  jobs.forEach((job) => { job.nth = positions.get(job.key); job.sign = signOf(job.nth); });
  if (openKey) refreshContext(openKey);
  draw();
}

export function again() {
  fold = core.start();
  log = history();
  answers = new Answers();
  drafts.clear();
  clearChoiceDrafts();
  meta = shownOrder = null;
  shownDetail = '';
}

export function clearBoard() {
  again();
  $('signers')?.remove();
  jobs = [];
  openKey = null;
  shownFor = null;
  shownShape = '';
  openCardSnap = null;
  cards.clear();
  contexts.clear();
  contextHashes.clear();
  replies.clear();
  $('lanes')?.replaceChildren();
  $('detail-body')?.replaceChildren();
  $('history')?.replaceChildren();
  if ($('detail')) $('detail').hidden = true;
  if ($('board')) $('board').dataset.open = 'false';
  if ($('reply-words')) $('reply-words').value = '';
  if ($('find')) $('find').value = '';
  if ($('compose-words')) $('compose-words').value = '';
  if ($('flow-text')) $('flow-text').textContent = '';
  if ($('notice')) $('notice').hidden = true;
  document.title = t().title;
}

export function heard(at) {
  asOf = at;
  if (meta) drawLive();
  if (shownOrder) drawFlow(shownOrder);
}

function need(job) {
  const prompt = job.state === 'blocked' ? promptOf(job.report) : '';
  return prompt && !answers.get(job.key, prompt) ? prompt : '';
}

function pending(job) {
  return prompts(contexts.get(job.key) ?? '').filter((text) => !answers.get(job.key, text));
}

const summary = (job, lane) => job.question?.title || need(job) || pending(job)[0] ||
  (job.state === 'blocked' ? t().repliedWaiting : lane === 'working' ? job.report || nextStep(job.next) : job.report);
const age = (job, lane) => (
  lane === 'waiting' ? t().waitedFor(formatSpan(Date.now() - job.since)) : t().ago(formatSpan(Date.now() - job.since))
);

function read(key, revision) {
  if (openKey === key && jobs.find((j) => j.key === key)?.revision === revision) return open(null);
}
const see = (button, targets) => acknowledge(button, targets, { post: home.post, say, read });

const nameLang = (text) => (/^\p{Script=Hangul}[\p{Script=Hangul}\p{P}\p{N}\s]*$/u.test(text) ? 'ko' : document.documentElement.lang);
export function keepEnding(text) {
  const tail = text.lastChild;
  const end = tail?.nodeType === Node.TEXT_NODE && /\p{Script=Han}{2}[。！？][」』]?$/u.exec(tail.data);
  if (end) tail.splitText(end.index).replaceWith(make('span', { className: 'ending', textContent: end[0] }));
  return text;
}

function card(job, lane) {
  const copy = t();
  let node = cards.get(job.key);
  if (!node) {
    node = make(
      'article',
      { className: 'card' },
      make('span', { className: 'sign', ariaHidden: 'true', textContent: job.sign }),
      make('button', { type: 'button', className: 'name' }),
      make('p', { className: 'summary' }),
      make('span', { className: 'age' }),
      make('button', { type: 'button', className: 'plain-button framed seen', textContent: copy.markRead }),
    );
    node.nth = job.nth;
    cards.set(job.key, node);
  }
  node.job = job;
  if (!node.lastChild.disabled) node.lastChild.textContent = copy.markRead;
  onTap(node.children[1], [job], () => open(openKey === job.key ? null : job.key));
  see(node.lastChild, [job]);
  const words = [job.name || job.key, summary(job, lane), age(job, lane)];
  words.forEach((text, i) => {
    const line = node.children[i + 1], old = line.textContent;
    if (old === text) return;
    linked(line, text);
    if (i === 0) line.lang = nameLang(text);
    if (i === 1) keepEnding(line);
    if (i === 1 && old && !calm.matches) line.animate([{ opacity: 0.2 }, { opacity: 1 }], { duration: 700, easing: 'ease-out' });
  });
  node.dataset.lane = lane;
  node.title = visibleText(words[0]);
  node.lastChild.hidden = lane !== 'ready' || !(home.can.write || home.can.card);
  node.children[1].ariaCurrent = String(job.key === openKey);
  return node;
}

function fill(list, nodes) {
  if (nodes.length === list.children.length && nodes.every((node, i) => node === list.children[i])) return;
  const held = document.activeElement;
  list.replaceChildren(...nodes);
  if (held?.isConnected && nodes.some((node) => node.contains(held))) held.focus({ preventScroll: true });
}

function lane(id, label) {
  const node = make(
    'section',
    { id: `lane-${id}`, className: QUIET.includes(id) ? 'lane quiet' : 'lane' },
    make('header', {}, make('h2', { textContent: label }), make('span', { className: 'count' })),
    make('div', { className: 'list' }),
    make('button', { type: 'button', className: 'plain-button more', hidden: true }),
  );
  $('lanes').append(node);
  return node;
}

function sorted() {
  const order = Object.fromEntries(LANE_IDS.map((name) => [name, []]));
  jobs.forEach((job, index) => {
    const replied = job.state === 'blocked' && !job.question && !need(job) && !pending(job).length;
    order[replied ? 'working' : job.lane].push(index);
  });
  return order;
}

function nameCards() {
  for (const node of cards.values()) {
    const box = node.isConnected && node.getBoundingClientRect();
    const room = box && node.parentElement.getBoundingClientRect();
    const whole = box && box.height && box.top >= Math.max(room.top - 4, 0) &&
      box.bottom <= Math.min(room.bottom + 4, innerHeight) && box.left >= -1 && box.right <= innerWidth + 1;
    node.style.viewTransitionName = whole ? `card-${node.nth}` : 'none';
  }
}

async function draw() {
  if (!meta) return;
  const order = sorted();
  const shape = JSON.stringify([order, openKey, showOld, jobs.length, lang()]);
  const moved = shownShape && shape !== shownShape;
  shownShape = shape;
  if (!moved || calm.matches || document.hidden || !document.startViewTransition) return paint(order);
  const from = new Map([...cards].map(([key, node]) => [key, node.isConnected ? node.dataset.lane : null]));
  nameCards();
  const change = document.startViewTransition(() => {
    paint(sorted());
    nameCards();
    for (const [key, node] of cards) {
      node.style.viewTransitionClass = !node.isConnected || from.get(key) === node.dataset.lane
        ? 'card' : from.get(key) ? 'card moved' : 'card';
    }
  });
  change.ready.catch(() => {});
  change.finished.finally(() => {
    for (const node of cards.values()) node.style.viewTransitionName = node.style.viewTransitionClass = '';
  });
  await change.updateCallbackDone;
}

function paint(order) {
  shownOrder = order;
  const copy = t();
  const words = $('find').value.trim().toLowerCase();
  const hit = (job) => !words || `${job.name} ${job.report} ${job.asked}`.toLowerCase().includes(words);
  for (const id of LANE_IDS) {
    const label = copy.lanes[id];
    const node = $(`lane-${id}`) ?? lane(id, label);
    const all = order[id].map((i) => jobs[i]).filter(hit);
    const today = id === 'done' && !words && !showOld ? all.filter((job) => Date.now() - job.updatedAt < DAY) : all;
    const [header, list, moreBtn] = node.children;
    header.lastChild.textContent = all.length;
    fill(list, today.length ? today.map((job) => card(job, id)) : [make('p', {
      className: 'empty',
      textContent: words ? copy.empty.filtered : copy.empty[id],
    })]);
    node.classList.toggle('bare', !all.length && id !== 'waiting');
    tab(id, copy.tabLabels[id], all.length);
    moreBtn.hidden = !(id === 'ready' && all.length > 1 && home.can.write) &&
      !(id === 'done' && !words && all.length > today.length) && !(id === 'done' && showOld && !words);
    moreBtn.textContent = id === 'ready' ? copy.markAllRead : showOld ? copy.showPastDay : copy.showOlder(all.length - today.length);
    if (id === 'ready') see(moreBtn, all);
    else moreBtn.onclick = () => { showOld = !showOld; draw(); };
  }
  document.title = order.waiting.length ? copy.titleCount(order.waiting.length) : copy.title;
  drawFlow(order);
  drawLive();
  drawDetail(order);
  settle();
}

function drawFlow(order) {
  const copy = t();
  const now = Date.now(), { live, gaps, movements, path } = chart(log, { now, asOf, unreadable: meta.unreadable });
  const doneToday = order.done.concat(order.ready).filter((i) => now - jobs[i].updatedAt < DAY).length;
  const oldest = order.waiting.length ? formatSpan(now - Math.min(...order.waiting.map((i) => jobs[i].since))) : '';
  const work = live ? copy.flowWork(order.working.length, oldest) : '';
  const text = movements ? copy.flowMove(doneToday, movements.arrivals, movements.departures) : copy.flowIncomplete;
  $('flow-text').textContent = work + text;
  $('flow-line').setAttribute('aria-label', copy.flowAria(gaps));
  $('flow-line').firstElementChild.setAttribute('d', path);
}

export function say(words, label = '', act = null) {
  $('notice').hidden = !words;
  $('notice-text').textContent = words;
  $('notice-act').hidden = !act;
  $('notice-act').textContent = label;
  $('notice-act').onclick = act;
  return () => { if ($('notice-text').textContent === words) say(''); };
}

let standing = false;
function drawLive() {
  const copy = t();
  const now = Date.now(), live = !offlineState && fresh({ now, asOf, limit: LIVE_MS });
  $('live').textContent = live ? copy.live : copy.staleAt(asOf ? formatWhen(asOf) : '—');
  $('live').dataset.live = String(live);
  if (meta.stopped) {
    say(
      copy.boardStopped,
      home.can.sign ? copy.resumeBoard : '',
      home.can.sign && (() => busy($('notice-act'), copy.waitPasskey, async () => {
        await home.sign({ resume: true });
        say('');
      }).catch((error) => say(error.message))),
    );
  } else if (meta.sunset - now < 2 * DAY) {
    say(
      meta.sunset < now ? copy.mandateExpired : copy.mandateExpiring(formatWhen(meta.sunset)),
      home.can.sign ? copy.renew30 : '',
      home.can.sign && (() => busy($('notice-act'), copy.waitPasskey, async () => {
        await home.sign({ days: 30 });
        say('');
      }).catch((error) => say(error.message))),
    );
  } else if (standing) say('');
  standing = meta.stopped || meta.sunset - now < 2 * DAY;
}

function needForm(job, prompt) {
  const copy = t();
  const token = JSON.stringify([job.key, prompt, lang()]);
  if (drafts.has(token)) return drafts.get(token);
  const saved = home.loadDraft?.(`need:${job.key}:${prompt}`) ?? '';
  const words = make('textarea', {
    rows: 3,
    required: true,
    maxLength: Math.max(1, 2000 - prompt.length - 10),
    ariaLabel: prompt,
    value: saved,
  });
  words.addEventListener('input', () => home.saveDraft?.(`need:${job.key}:${prompt}`, words.value || null));
  const button = make('button', { className: 'main-button', type: 'submit', textContent: copy.needSubmit });
  const form = make(
    'form',
    { className: 'need' },
    make('h3', { textContent: prompt }),
    words,
    make('p', { className: 'error', role: 'alert' }),
    button,
  );
  writeForm(form, words, () => ({ about: job.key }), () => {
    drafts.delete(token);
    home.saveDraft?.(`need:${job.key}:${prompt}`, null);
    say(t().needSent);
  }, `${prompt}\n${copy.replyPrefix}`);
  drafts.set(token, form);
  return form;
}

function answerLine({ text, at, choice, prompt }) {
  const copy = t();
  const prefix = choice ? copy.youChose : copy.youReplied;
  return make(
    'p',
    { className: 'answer-line aside', title: prompt },
    `${prefix}: ${text}  `,
    make('time', { dateTime: new Date(at).toISOString(), textContent: formatWhen(at) }),
  );
}

function replaceDetail(body, children, editing) {
  if (!editing || !children.includes(editing)) return body.replaceChildren(...children);
  for (const child of [...body.children]) if (child !== editing) child.remove();
  const position = children.indexOf(editing);
  editing.before(...children.slice(0, position));
  editing.after(...children.slice(position + 1));
}

function drawDetail(order) {
  const copy = t();
  const job = jobs.find(({ key }) => key === openKey);
  $('detail').hidden = !job;
  $('board').dataset.open = String(Boolean(job));
  if (!job) return;
  const id = LANE_IDS.find((name) => order[name].includes(jobs.indexOf(job))) ?? 'working';
  const label = copy.lanes[id];
  const context = contexts.get(openKey) ?? '';
  const contextReady = contextHashes.has(openKey);
  const contextHash = contextHashes.get(openKey) ?? 'none';
  const said = answers.all(job.key), prompt = need(job);
  const wait = waitingFor(job, jobs);
  const pause = meta.stopped ? copy.pausedStopped
    : Math.max(meta.lastAt, Date.now()) >= meta.sunset ? copy.pausedExpired : '';
  const activeHolds = Array.isArray(meta.holds) ? meta.holds.filter((h) => h.state === 'pending' || h.state === 'shown') : [];
  const cardHolds = activeHolds.filter((h) => !job.question || h.op !== 'answer' || h.qid !== job.question.qid);
  const qidNow = job.question ? job.question.qid : 0;
  const sealNow = job.question ? job.question.seal : 0;
  if (!openCardSnap || openCardSnap.key !== openKey) {
    openCardSnap = {
      key: openKey,
      qid: qidNow,
      seal: sealNow,
      revision: job.revision,
      contextHash: contextReady ? contextHash : null,
      settleUntil: 0,
      changedNotice: false,
    };
  } else {
    const qChanged = qidNow !== openCardSnap.qid || sealNow !== openCardSnap.seal || job.revision !== openCardSnap.revision;
    const ctxChanged = contextReady && openCardSnap.contextHash !== null && contextHash !== openCardSnap.contextHash;
    if (qChanged || ctxChanged) {
      openCardSnap = {
        key: openKey,
        qid: qidNow,
        seal: sealNow,
        revision: job.revision,
        contextHash: contextReady ? contextHash : openCardSnap.contextHash,
        settleUntil: qidNow ? Date.now() + SETTLE_MS : 0,
        changedNotice: Boolean(qidNow),
      };
      $('detail').scrollTop = 0;
    } else if (contextReady && openCardSnap.contextHash === null) {
      openCardSnap.contextHash = contextHash;
    }
  }
  const now = JSON.stringify([job, id, context, contextHash, contextReady, said, log.past.get(openKey)?.length, pause, activeHolds, openCardSnap.settleUntil, openCardSnap.changedNotice, lang()]);
  if (now === shownDetail && wait) {
    const line = $('detail-body').querySelector('.waiting-for p');
    if (line && line.textContent !== wait) linked(line, wait);
  }
  if (now === shownDetail) return;
  const body = $('detail-body'), active = document.activeElement;
  const editing = shownFor === openKey && body.contains(active) ? active.closest('.choice-box, .need') : null;
  if (shownFor !== openKey) {
    const savedReply = replies.get(openKey) ?? home.loadDraft?.(`reply:${openKey}`) ?? '';
    if (!$('reply-words').value && savedReply) $('reply-words').value = savedReply;
  }
  [shownDetail, shownFor] = [now, openKey];
  const seen = make('button', { type: 'button', className: 'main-button', textContent: copy.markRead });
  see(seen, [job]);
  const agentContext = context ? contextOf(context, { key: job.key, home, answers, editing, contextHash, approval: Boolean(job.question) }) : null;
  const existingQ = shownFor === openKey ? body.querySelector('.question') : null;
  const keepQ = existingQ && job.question && existingQ.dataset.seal === String(job.question.seal) &&
    existingQ.dataset.qid === String(job.question.qid) &&
    existingQ.dataset.rev === String(job.revision) && existingQ.dataset.ctx === contextHash &&
    existingQ.dataset.ready === String(Boolean(contextReady)) &&
    existingQ.dataset.pause === (pause || '') &&
    existingQ.dataset.settle === String(openCardSnap.settleUntil) &&
    (existingQ.querySelector('button[data-busy="true"]') || existingQ.querySelector('.error')?.textContent);
  const signPrefix = job.question
    ? core.answer_text_bound(fold, job.question.qid, 'yes', contextHash, context, '', 0).replace(/\nexpires: 0\n$/, '')
    : '';
  const first = job.question
    ? (keepQ ? existingQ : questionBox(job, home, pause, {
      contextHash,
      contextReady,
      contextText: context,
      contextNode: agentContext,
      signPrefix,
      holds: activeHolds,
      settleUntil: openCardSnap.settleUntil,
      changedNotice: openCardSnap.changedNotice,
    }))
    : (prompt ? needForm(job, prompt) : null);
  const waitPart = part(copy.waitingForSection, wait);
  if (waitPart) waitPart.className = 'waiting-for';
  const name = visibleText(job.name || job.key);
  const heading = make('h2', { textContent: name, lang: nameLang(name), className: name.length > 36 ? 'long-name agent-text' : 'agent-text' });
  const agentFieldBox = (label, text) => {
    const inner = part(label, text);
    if (!inner) return null;
    return make(
      'div',
      { className: 'agent-box' },
      make('p', { className: 'agent-box-label', textContent: copy.agentWrittenBadge }),
      inner,
    );
  };
  const children = [
    make(
      'header',
      {},
      make('span', { className: 'sign', ariaHidden: 'true', textContent: job.sign }),
      heading,
      make('p', { className: 'age', textContent: copy.updatedAt(label, formatWhen(job.updatedAt)) }),
    ),
    holdCardBanner(cardHolds, home),
    agentFieldBox(copy.nextStep, nextStep(job.next).trim()),
    first,
    ...said.map(answerLine),
    job.state !== 'blocked' && agentFieldBox(copy.recentReport, job.report),
    waitPart,
    id === 'ready' && (home.can.write || home.can.card) ? seen : null,
    agentFieldBox(copy.askedSection, job.asked),
    job.question ? null : agentContext,
  ].filter(Boolean);
  if (editing && !children.includes(editing) && active.matches('textarea') && active.value && !editing.querySelector('button:disabled')) {
    const destination = $('reply-words');
    destination.value = [destination.value, active.value].filter(Boolean).join('\n');
    home.saveDraft?.(`reply:${openKey}`, destination.value || null);
    say(copy.questionUpdatedDraft);
  }
  replaceDetail(body, children, editing);
  const list = (log.past.get(openKey) ?? []).toReversed();
  const items = list.map(({ at, report }) => make(
    'li',
    {},
    make('time', { textContent: formatWhen(at), dateTime: new Date(at).toISOString() }),
    linked(make('span'), report),
  ));
  $('history').replaceChildren(
    make('h3', { textContent: copy.historySection }),
    make('ol', {}, ...items.slice(0, HISTORY)),
    items.length > HISTORY ? make(
      'details',
      {},
      make('summary', { textContent: copy.earlierHistory(items.length - HISTORY) }),
      make('ol', {}, ...items.slice(HISTORY)),
    ) : '',
  );
}

export async function open(key) {
  if (openKey !== key) {
    openCardSnap = null;
    if (openKey) {
      const val = $('reply-words').value;
      replies.set(openKey, val);
      home.saveDraft?.(`reply:${openKey}`, val || null);
    }
    const loaded = key ? (replies.get(key) ?? home.loadDraft?.(`reply:${key}`) ?? '') : '';
    $('reply-words').value = loaded;
    $('detail').scrollTop = 0;
  }
  const from = openKey;
  openKey = key;
  home.opened(key);
  await draw();
  if (!key) { cards.get(from)?.children[1].focus(); return; }
  $('detail').focus({ preventScroll: true });
  await refreshContext(key);
}

async function refreshContext(key) {
  if (!key || inFlight.has(key) || offlineState) return;
  inFlight.add(key);
  try {
    const res = await home.context(key);
    const context = typeof res === 'string' ? res : res?.text ?? '';
    const sha = typeof res === 'string' ? 'none' : res?.sha || 'none';
    const changed = context !== contexts.get(key) || sha !== contextHashes.get(key);
    contexts.set(key, context);
    contextHashes.set(key, sha);
    if (changed && meta) draw();
  } catch (error) {
    console.warn('context:', error);
    if (contextHashes.delete(key) && meta) draw();
    if (openKey === key) say(t().contextFailed);
  } finally {
    inFlight.delete(key);
  }
}
setInterval(() => { if (meta && openKey && !document.hidden) refreshContext(openKey); }, 8000);

function writeForm(form, words, extra, after, prefix = '') {
  const button = form.querySelector('[type=submit]');
  const send = () => busy(button, t().sending, async () => {
    const draft = words.value, fields = extra();
    if (!draft.trim()) throw new Error(t().writeFirst);
    const endpoint = fields.about && !home.can.write ? '/api/note' : '/api/job';
    const { key } = await home.post(endpoint, { words: prefix + draft, ...fields });
    if (words.value === draft && fields.about === extra().about) {
      words.value = '';
      if (fields.about) {
        replies.delete(fields.about);
        home.saveDraft?.(`reply:${fields.about}`, null);
      }
    }
    after(key);
  }, form.querySelector('.error'));
  form.addEventListener('submit', (event) => { event.preventDefault(); send(); });
  words.addEventListener('keydown', (event) => {
    if (event.key === 'Enter' && (event.metaKey || event.ctrlKey) && !event.isComposing) {
      event.preventDefault();
      if (!event.repeat) button.click();
    }
  });
}

$('reply-words')?.addEventListener('input', () => {
  if (!openKey) return;
  const val = $('reply-words').value;
  replies.set(openKey, val);
  home?.saveDraft?.(`reply:${openKey}`, val || null);
});

if ($('compose-form')) {
  writeForm($('compose-form'), $('compose-words'), () => ({}), (key) => { $('compose').close(); open(key); });
}
writeForm($('reply'), $('reply-words'), () => ({ about: openKey }), () => say(t().replySent));
if ($('new')) $('new').onclick = () => $('compose').showModal();
if ($('compose-cancel')) $('compose-cancel').onclick = () => $('compose').close();
$('close').onclick = () => open(null);
$('find').oninput = draw;

for (const id of ['lang-toggle', 'gate-lang-toggle']) {
  $(id)?.addEventListener('click', () => setLang(lang() === 'en' ? 'zh-TW' : 'en'));
}
$('theme-toggle')?.addEventListener('click', () => {
  const cur = currentTheme();
  applyTheme(cur === '' ? 'light' : cur === 'light' ? 'dark' : '');
});
onLangChange(() => applyChrome());

const names = (laneEl) => [...laneEl.querySelectorAll('.name')];
function walk(from, key) {
  const laneEl = from.closest('.lane'), column = names(laneEl), at = column.indexOf(from);
  if (key === 'ArrowUp' || key === 'ArrowDown') return column[at + (key === 'ArrowDown' ? 1 : -1)];
  const all = [...$('lanes').children].filter((one) => names(one).length && one.offsetParent);
  const next = all[all.indexOf(laneEl) + (key === 'ArrowRight' ? 1 : -1)];
  return next && names(next)[Math.min(at, names(next).length - 1)];
}
addEventListener('keydown', (event) => {
  if (document.querySelector('dialog.review[open]')) return;
  const from = document.activeElement;
  if (event.key.startsWith('Arrow') && from?.matches('.card .name')) { event.preventDefault(); walk(from, event.key)?.focus(); }
  if (event.key === 'Escape' && !$('compose')?.open && openKey) open(null);
  if (event.key === '/' && !/INPUT|TEXTAREA/.test(document.activeElement?.tagName ?? '') && !$('board').hidden) {
    event.preventDefault();
    $('find').focus();
  }
});
setInterval(() => { if (!$('board').hidden) draw(); }, 20_000);

function tab(id, label, count) {
  const node = $(`tab-${id}`) ?? $('tabs').appendChild(make(
    'button',
    {
      id: `tab-${id}`,
      type: 'button',
      onclick: () => $(`lane-${id}`).scrollIntoView({ behavior: calm.matches ? 'auto' : 'smooth', inline: 'start', block: 'nearest' }),
    },
    make('span', { textContent: label }),
    make('b', {}),
  ));
  if (node.lastChild.textContent !== String(count)) node.lastChild.textContent = count;
  node.dataset.calls = String(count > 0 && ['waiting', 'ready'].includes(id));
}

let settled = false;
function here() {
  const edge = $('lanes').getBoundingClientRect().left;
  const seen = LANE_IDS.map((id) => [Math.abs($(`lane-${id}`).getBoundingClientRect().left - edge), id])
    .sort(([a], [b]) => a - b)[0]?.[1];
  for (const id of LANE_IDS) $(`tab-${id}`).ariaCurrent = String(id === seen);
}

function settle() {
  if (settled || !$('tabs').offsetParent) return;
  settled = true;
  const first = ['waiting', 'ready', 'working'].find((id) => !$(`lane-${id}`).classList.contains('bare') && $(`lane-${id}`).querySelector('.card')) ?? 'working';
  $(`lane-${first}`).scrollIntoView({ behavior: 'instant', inline: 'start', block: 'nearest' });
  here();
}

$('lanes').addEventListener('scroll', () => requestAnimationFrame(here), { passive: true });
addEventListener('resize', () => { settled = false; settle(); });
