// SPDX-License-Identifier: CC0-1.0
import { t } from './i18n.js';
import { choiceNote } from './answers.js';
import { fieldText, linked, make, say, visibleText } from './view.js';

const BOX = /^\[[ xX]\]\s+/;

function blocks(markdown) {
  const found = [];
  let fence = null, gap = false;
  for (const line of markdown.split(/\r?\n/)) {
    if (fence) {
      if (/^```/.test(line)) fence = null;
      else fence.lines.push(line);
      continue;
    }
    if (!line.trim()) { gap = true; continue; }
    const last = found.at(-1);
    const opens = /^```\s*([\w-]*)/.exec(line);
    const title = /^#{1,6}\s+(.*)/.exec(line);
    const item = /^\s*([-*]|\d+[.)])\s+(.*)/.exec(line);
    if (opens) found.push(fence = { kind: 'code', lang: opens[1] || '', lines: [] });
    else if (title) found.push({ kind: 'title', text: title[1] });
    else if (item) {
      const kind = /\d/.test(item[1]) ? 'ol' : 'ul';
      if (last?.kind === kind) last.items.push(item[2]);
      else found.push({ kind, items: [item[2]] });
    } else if (last?.items && !gap) {
      last.items.push(`${last.items.pop()}\n${line.trim()}`);
    } else if (last?.kind === 'p' && !gap) {
      last.text += `\n${line}`;
    } else {
      found.push({ kind: 'p', text: line });
    }
    gap = false;
  }
  return found;
}

function rich(node, text) {
  node.append(...text.split(/(\*\*[^*\n]+\*\*|`[^`\n]+`)/).filter(Boolean).map((part) => (
    /^\*\*.+\*\*$/.test(part) ? make('strong', { textContent: visibleText(part.slice(2, -2)) })
      : /^`.+`$/.test(part) ? make('code', { textContent: visibleText(part.slice(1, -1)) })
      : linked(document.createDocumentFragment(), part)
  )));
  return node;
}

const drafts = new Map();
const sending = new Set();

function parseOption(item, index) {
  const clean = item.replace(BOX, '').replaceAll('**', '');
  const sep = clean.match(/：|:\s+/);
  if (!sep) return { id: `o${index}`, label: clean.trim(), detail: '' };
  return {
    id: `o${index}`,
    label: clean.slice(0, sep.index).trim(),
    detail: clean.slice(sep.index + sep[0].length).trim(),
  };
}

function choiceBox(prompt, items, { key, home, editing, contextHash }) {
  const copy = t();
  const options = items.map(parseOption);
  const id = JSON.stringify([key, prompt, options, contextHash || 'none']);
  if (editing?.dataset.surface === id) return editing;

  const saved = home.loadDraft?.(`choice:${id}`);
  const state = drafts.get(id) ?? {
    selected: saved?.selected ?? '',
    note: saved?.note ?? '',
    status: 'draft',
  };
  drafts.set(id, state);

  const box = make('section', { className: 'choice-box', role: 'group' });
  box.dataset.prompt = prompt;
  box.dataset.surface = id;
  box.dataset.status = state.status;

  const heading = make('h3', { className: 'choice-prompt agent-text', textContent: visibleText(prompt) });
  const list = make('div', { className: 'choice-list', role: 'radiogroup', ariaLabel: prompt });
  const statusEl = make('p', { className: 'choice-status', role: 'status', textContent: '' });
  const noteLabel = make('label', { className: 'choice-note-label', textContent: copy.choiceNoteLabel });
  const noteInput = make('textarea', {
    className: 'choice-note',
    rows: 2,
    maxLength: 1500,
    placeholder: copy.choiceNotePlaceholder,
    value: state.note,
    ariaLabel: copy.choiceNoteLabel,
  });
  const sendBtn = make('button', { type: 'button', className: 'plain-button framed choice-send', textContent: copy.choiceSend });
  const nonApprovalHint = make('span', { className: 'aside choice-not-approval', textContent: copy.choiceNotApproval });
  const errorEl = make('p', { className: 'error', role: 'alert' });

  const saveDraft = () => home.saveDraft?.(`choice:${id}`, state.selected || state.note ? { selected: state.selected, note: state.note } : null);

  function syncUi() {
    box.dataset.status = state.status;
    const locked = state.status !== 'draft';
    for (const btn of list.querySelectorAll('.choice-btn')) {
      btn.setAttribute('aria-checked', String(btn.dataset.optionId === state.selected));
      btn.disabled = locked;
    }
    noteInput.disabled = locked;
    sendBtn.disabled = locked;
    if (state.status === 'recorded') statusEl.textContent = copy.choiceSent;
    else if (!state.selected) statusEl.textContent = copy.choiceHint;
    else statusEl.textContent = '';
  }

  for (const opt of options) {
    const btn = make(
      'button',
      { type: 'button', className: 'choice-btn', role: 'radio' },
      make('span', { className: 'choice-mark', ariaHidden: 'true' }),
      make(
        'span',
        { className: 'choice-text' },
        make('span', { className: 'choice-label agent-text', textContent: visibleText(opt.label) }),
        opt.detail ? make('span', { className: 'choice-detail agent-text', textContent: visibleText(opt.detail) }) : null,
      ),
    );
    btn.dataset.optionId = opt.id;
    btn.setAttribute('aria-checked', String(state.selected === opt.id));
    btn.onclick = () => {
      if (state.status !== 'draft' || sending.has(id)) return;
      state.selected = opt.id;
      errorEl.textContent = '';
      saveDraft();
      syncUi();
    };
    list.append(btn);
  }

  noteInput.addEventListener('input', () => {
    state.note = noteInput.value;
    saveDraft();
  });

  async function submitChoice() {
    if (sending.has(id) || state.status !== 'draft') return;
    const chosen = options.find((o) => o.id === state.selected);
    if (!chosen) {
      statusEl.textContent = copy.choiceHint;
      statusEl.tabIndex = -1;
      statusEl.focus();
      statusEl.scrollIntoView({ block: 'nearest' });
      return;
    }
    sending.add(id);
    state.status = 'sending';
    errorEl.textContent = '';
    syncUi();
    const lines = choiceNote(copy, prompt, chosen, contextHash, state.note);
    try {
      const endpoint = home.can.write ? '/api/job' : '/api/note';
      await home.post(endpoint, { words: lines, about: key });
      state.status = 'recorded';
      state.note = '';
      home.saveDraft?.(`choice:${id}`, null);
      syncUi();
    } catch (error) {
      state.status = 'draft';
      syncUi();
      errorEl.textContent = error.message;
      say(error.message);
    } finally {
      sending.delete(id);
    }
  }

  sendBtn.onclick = submitChoice;

  box.addEventListener('keydown', (event) => {
    const target = event.target;
    if (!target.matches('.choice-note, .choice-btn') || event.isComposing) return;
    if (event.key === 'Enter' && (event.metaKey || event.ctrlKey)) {
      event.preventDefault();
      if (!event.repeat) submitChoice();
      return;
    }
    if (!target.matches('.choice-btn') || event.metaKey || event.ctrlKey || event.altKey) return;
    const step = { ArrowRight: 1, ArrowDown: 1, ArrowLeft: -1, ArrowUp: -1 }[event.key];
    if (!step && event.key !== ' ') return;
    event.preventDefault();
    const btns = [...list.querySelectorAll('.choice-btn:not(:disabled)')];
    if (step) {
      btns[(btns.indexOf(target) + step + btns.length) % btns.length]?.focus();
    } else if (!event.repeat && !sending.has(id)) {
      target.click();
      target.focus();
    }
  });

  syncUi();
  box.append(heading, list, noteLabel, noteInput, statusEl, make('div', { className: 'row' }, sendBtn, nonApprovalHint), errorEl);
  return box;
}

const boxes = (one) => one?.kind === 'ul' && one.items.every((item) => BOX.test(item));

export function prompts(markdown) {
  const found = blocks(markdown);
  return found.flatMap((block, i) => (block.kind === 'title' && boxes(found[i + 1]) ? [block.text.trim()] : []));
}

export function clearChoiceDrafts() {
  drafts.clear();
}

export function contextOf(markdown, where) {
  const sha = where.contextHash && where.contextHash !== 'none' ? where.contextHash.slice(0, 16) + '…' : 'none';
  const banner = make('p', { className: 'agent-context-banner', textContent: t().agentContextBanner(sha) });
  if (where.approval) {
    return make('section', { className: 'agent-context' }, banner, fieldText(markdown));
  }
  const nodes = [], found = blocks(markdown);
  const canInteract = Boolean(where.home.can.write || where.home.can.card);
  found.forEach((block, i) => {
    if (block.kind === 'title') {
      if (boxes(found[i + 1]) && canInteract && !where.answers.get(where.key, block.text)) {
        nodes.push(choiceBox(block.text.trim(), found[i + 1].items, where));
      } else {
        nodes.push(rich(make('h4', { className: 'ctx-heading' }), block.text));
      }
    } else if (block.items) {
      if (boxes(block) && found[i - 1]?.kind === 'title' && canInteract && !where.answers.get(where.key, found[i - 1].text)) return;
      nodes.push(make(block.kind, {}, ...block.items.map((item) => rich(make('li'), item.replace(BOX, '')))));
    } else if (block.kind === 'code') {
      nodes.push(make('pre', { className: 'agent-text', textContent: visibleText(block.lines.join('\n')) }));
    } else {
      nodes.push(rich(make('p', { className: 'agent-text' }), block.text));
    }
  });
  if (!nodes.length) return null;
  return make(
    'section',
    { className: 'agent-context' },
    banner,
    ...nodes,
  );
}
