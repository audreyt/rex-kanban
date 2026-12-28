// SPDX-License-Identifier: CC0-1.0
import core from './gen/board.mjs';
import { STRINGS } from './i18n.js';

const PROMPT_RE = /^(?:Waiting for answer[:：]\s*|在等(?:您|你)回答[：:]\s*)/u;
const labels = Object.values(STRINGS);
const choices = new Set(labels.map(({ choicePrefix }) => choicePrefix.trim().slice(0, -1)));
const replies = new Set(labels.map(({ replyPrefix }) => replyPrefix.trim().slice(0, -1)));
const legacyChoices = new Set(['Choice', '我選']);
const legacyReplies = new Set(['Reply', '我回覆']);
const normalize = (s) => s.trim().normalize('NFC').replace(/\s+/gu, ' ');

export function choiceNote(copy, prompt, option, contextHash, note) {
  const text = option.detail ? `${option.label} — ${option.detail}` : option.label;
  return [prompt, copy.choicePrefix + text, `Context sha256: ${contextHash || 'none'}`, note.trim()].filter(Boolean).join('\n');
}

function parseAnswer(body) {
  const lines = body.split(/\r?\n/u);
  for (let i = 1; i < lines.length; i++) {
    const match = /^([^：:]+)[：:]\s*(.+)$/u.exec(lines[i]);
    if (!match) continue;
    const [, kind, first] = match;
    const legacy = legacyChoices.has(kind) || legacyReplies.has(kind);
    if (!core.is_answer(choices.has(kind), replies.has(kind), legacy)) continue;
    const choice = choices.has(kind) || legacyChoices.has(kind);
    const rest = lines.slice(i + 1);
    const marker = choice ? rest.findIndex((s) => /^Context sha256: (?:none|[a-f0-9]{64})$/u.test(s)) : -1;
    const text = marker < 0 ? first : [first, ...rest.slice(0, marker)].join('\n');
    return { prompt: lines.slice(0, i).join('\n'), choice, text: text.trim(), note: rest.slice(marker + 1).join('\n') };
  }
  return null;
}

export function promptOf(report) {
  if (!PROMPT_RE.test(report)) return '';
  return report.replace(PROMPT_RE, '').trim();
}

export function openPrompts(markdown, answers, key) {
  const prompts = [];
  let fence = false, heading = '';
  for (const line of markdown.split(/\r?\n/u)) {
    if (line.startsWith('```')) { fence = !fence; heading = ''; continue; }
    if (fence || !line.trim()) continue;
    if (heading && /^\s*[-*]\s+\[ \]\s+/.test(line) && !answers.get(key, heading)) prompts.push(heading);
    heading = /^#{1,6}\s+(.+)/u.exec(line)?.[1]?.trim() ?? '';
  }
  return prompts;
}

export class Answers {
  #first = new Set();
  #byKey = new Map();
  #ids = new Set();
  add(raw) {
    for (const line of raw.slice(0, raw.lastIndexOf('\n') + 1).split('\n')) {
      if (!line.startsWith('note\t')) continue;
      const encoded = core.parse_note_json(line);
      if (!encoded) continue;
      const note = JSON.parse(encoded);
      if (!note.eid || this.#ids.has(note.eid)) continue;
      this.#ids.add(note.eid);
      if (!note.key || this.#first.has(note.key) || !note.parent) continue;
      this.#first.add(note.key);
      const answer = parseAnswer(note.body);
      if (!answer) continue;
      const answers = this.#byKey.get(note.parent) ?? new Map();
      answers.set(normalize(answer.prompt), { key: note.key, ...answer, at: note.at });
      this.#byKey.set(note.parent, answers);
    }
  }
  all(key) { return [...(this.#byKey.get(key)?.values() ?? [])]; }
  get(key, prompt) { return this.#byKey.get(key)?.get(normalize(prompt)); }
}
