// SPDX-License-Identifier: CC0-1.0
import attention from '../../flow/attention/kernel.mjs';
import { ready } from '../../flow/flow.mjs';
import { trace } from '../../flow/trace/trace.mjs';
import { t } from './i18n.js';
import { dateHelp, fieldText, holdText, hasDeceptiveText, keepEnding, linked, make } from './view.js';

const pressed = new WeakMap();
export function onTap(button, targets, run) {
  const capture = (event) => pressed.set(button, { targets, pointer: event.pointerId });
  button.onpointerdown = capture;
  button.onpointercancel = () => pressed.delete(button);
  button.onkeydown = (event) => {
    if (!event.repeat && (event.key === ' ' || event.key === 'Enter')) capture(event);
  };
  button.onclick = (event) => {
    const start = pressed.get(button);
    pressed.delete(button);
    if (start?.pointer !== undefined && event.pointerId !== start.pointer) return;
    const held = start?.targets ?? (event.detail === 0 ? targets : []);
    if (!button.isConnected || button.hidden || held.length !== targets.length) return;
    if (held.every(({ key, revision }, i) => attention.tap(key, revision, targets[i].key, targets[i].revision))) {
      return run(held);
    }
  };
}

const marker = /^@after ([^\r\n]+)(?:\r?\n|$)/;
export function nextStep(text) {
  return text.replace(marker, '').replace(/^(?:Next:\s*|接著：)/, '');
}

export function waitingFor(job, jobs) {
  if (!marker.test(job.next) || (job.state === 'done' && !job.waiting)) return '';
  const copy = t();
  const cards = jobs.map(({ key, state, waiting, next }) => {
    const dependency = marker.exec(next)?.[1];
    return { key, done: state === 'done' && !waiting, after: dependency ? [dependency] : [] };
  });
  const { blockedBy } = ready(cards);
  const unfinished = cards.flatMap(({ key, done }, i) => (done ? [] : [{ key, after: blockedBy[i]?.[0] ?? null }]));
  const { kind, path } = trace(unfinished, job.key);
  if (path.length === 1) return copy.waitReady;
  const names = new Map(jobs.map((j) => [j.key, j.name && j.name !== j.key ? `${j.name} (${j.key})` : j.key]));
  const steps = path.map((k) => `"${names.get(k) ?? k}"`).join(' → ');
  const end = `"${names.get(path.at(-1)) ?? path.at(-1)}"`;
  switch (kind) {
    case 'action': return copy.waitAction(steps, end);
    case 'missing': return copy.waitMissing(steps, end);
    case 'cycle': return copy.waitCycle(steps);
    default: return '';
  }
}

export async function busy(button, words, work, error) {
  if (button.disabled) return;
  const label = button.textContent;
  button.disabled = true;
  button.dataset.busy = 'true';
  button.textContent = words;
  if (error) error.textContent = '';
  try {
    return await work();
  } catch (problem) {
    if (error) error.textContent = problem.message;
    else throw problem;
  } finally {
    delete button.dataset.busy;
    button.disabled = false;
    if (button.textContent === words) button.textContent = label;
  }
}

let failed = null;
export function acknowledge(button, jobs, { post, say, read }) {
  onTap(button, jobs, (held) => busy(button, t().saving, async () => {
    for (const { key, name, newsAt, revision } of held) {
      try {
        await post('/api/seen', { key, newsAt, revision });
        read(key, revision);
        if (failed === key) { failed = null; say(''); }
      } catch (error) {
        failed = key;
        say(t().failedCard(name || key, error.message));
        return;
      }
    }
  }));
}

export const part = (label, words) => (
  words ? make('section', { className: 'agent-text' }, make('h3', { textContent: label }), keepEnding(linked(make('p'), words))) : null
);

export function holdCardBanner(holds, home) {
  if (!Array.isArray(holds) || !holds.length) return null;
  const copy = t();
  const error = make('p', { className: 'error', role: 'alert' });
  const items = holds.map((h) => {
    const cancelBtn = make('button', {
      type: 'button',
      className: 'plain-button framed hold-cancel-btn',
      textContent: copy.withdrawPendingBtn,
    });
    cancelBtn.onclick = () => busy(cancelBtn, copy.withdrawingPending, () => home.post('/api/cancel-pending', { holdEid: h.holdEid }), error);
    const opLabel = h.op && h.op !== 'answer' ? h.op : `#${h.qid}`;
    return make(
      'div',
      { className: 'hold-item' },
      make('p', { className: 'hold-meta', textContent: `${opLabel} · ${h.state}` }),
      dateHelp(h.signText || ''),
      holdText(h.signText || ''),
      make('div', { className: 'row' }, cancelBtn),
    );
  });
  return make(
    'section',
    { className: 'hold-banner', role: 'alert' },
    make('h3', { textContent: copy.pendingHoldTitle }),
    make('p', { className: 'aside', textContent: copy.pendingHoldExplain }),
    ...items,
    error,
  );
}

export function questionBox(job, home, pause, {
  contextHash,
  contextReady,
  contextText = '',
  contextNode = null,
  signPrefix,
  holds = [],
  settleUntil = 0,
  changedNotice = false,
} = {}) {
  const { key, question, revision } = job;
  const copy = t();
  const error = make('p', { className: 'error', role: 'alert' });
  const target = { key, qid: question.qid, seal: question.seal, revision, contextHash: contextHash || 'none' };
  const act = (label, className, words, work, disabled = false) => {
    const button = make('button', { type: 'button', className, textContent: label, disabled });
    onTap(button, [{ key, revision: question.seal }, { key, revision }], () => busy(button, words, work, error));
    return button;
  };
  const deceptive = [
    job.name, job.asked, job.report, job.next,
    question.title, question.body, question.details, question.recommend,
    question.why, question.meanwhile, question.cost, contextText,
  ].some((field) => field && hasDeceptiveText(field));
  const isDefaultMeanwhile = !question.meanwhile || question.meanwhile === '看板只會記錄你的回答。';
  const kindDisplay = copy.langTag.startsWith('zh') && question.kindLabel && question.kindLabel !== question.kind
    ? `${question.kindLabel} (${question.kind})`
    : question.kind;
  const metaText = copy.questionMeta(question.qid, kindDisplay, question.seal, revision);
  const canSign = Boolean(home.can.write && home.can.sign);
  const ready = Boolean(canSign && signPrefix && contextReady);
  const isCooling = () => settleUntil > Date.now();

  const approveBtn = act(
    copy.reviewWords,
    'main-button',
    copy.waitPasskey,
    () => {
      if (isCooling()) throw new Error(copy.questionChangedCooldown);
      return home.sign({ ...target, expectedPrefix: signPrefix, current: () => approveBtn.isConnected && !isCooling() });
    },
    !ready || isCooling(),
  );
  const changeWarn = changedNotice
    ? make('p', {
      className: 'changed-warn',
      role: 'alert',
      textContent: isCooling() ? copy.questionChangedCooldown : copy.questionChangedBanner,
    })
    : null;

  const syncApprove = () => {
    if (approveBtn.dataset.busy === 'true') return;
    const coolingNow = isCooling();
    approveBtn.disabled = !ready || coolingNow;
    if (changeWarn) changeWarn.textContent = coolingNow ? copy.questionChangedCooldown : copy.questionChangedBanner;
  };

  if (isCooling()) {
    const left = Math.max(50, settleUntil - Date.now() + 30);
    setTimeout(() => {
      if (approveBtn.isConnected) syncApprove();
    }, left);
  }

  const activeHold = holds.filter((h) => (!h.op || h.op === 'answer') && h.qid === question.qid);
  const field = (label, value) => value
    ? make('section', { className: 'agent-text' }, make('h3', { textContent: label }), fieldText(value))
    : null;
  const agentPayloadBox = make(
    'div',
    { className: 'agent-box' },
    make('p', { className: 'agent-box-label', textContent: copy.agentWrittenBadge }),
    fieldText(question.title),
    question.body ? fieldText(question.body) : null,
    field(copy.questionDetails, question.details),
    field(copy.questionRecommend, [question.recommend, question.why].filter(Boolean).join('\n')),
    isDefaultMeanwhile
      ? make('p', { className: 'aside', textContent: copy.defaultMeanwhile })
      : field(copy.questionMeanwhile, question.meanwhile),
    field(copy.questionCost, question.cost),
  );
  const box = make(
    'section',
    { className: 'question' },
    make('p', { className: 'q-meta', textContent: metaText }),
    changeWarn,
    deceptive ? make('p', { className: 'deceptive-warn', role: 'alert', textContent: copy.deceptiveWarning }) : null,
    agentPayloadBox,
    contextNode,
    canSign ? make('p', { className: 'aside', textContent: copy.signScopeNote }) : null,
    holdCardBanner(activeHold, home),
    pause
      ? make('p', { className: 'aside', role: 'status', textContent: pause })
      : home.can.write
        ? make(
          'div',
          { className: 'row' },
          approveBtn,
          act(copy.refuseBtn, 'plain-button framed', copy.sending, () => home.post('/api/answer', { ...target, choice: 'no' }), !contextReady),
          act(copy.dismissBtn, 'plain-button', copy.sending, () => home.post('/api/dismiss', target), !contextReady),
        )
        : make('p', { className: 'aside', textContent: copy.phoneNoApprove }),
    error,
  );
  box.dataset.qid = String(question.qid);
  box.dataset.seal = String(question.seal);
  box.dataset.rev = String(revision);
  box.dataset.ctx = contextHash || '';
  box.dataset.ready = String(Boolean(contextReady));
  box.dataset.pause = pause || '';
  box.dataset.settle = String(settleUntil);
  return box;
}
