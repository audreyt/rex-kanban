// SPDX-License-Identifier: CC0-1.0
import board from './page/gen/board.mjs';
import attention from '../flow/attention/kernel.mjs';

export const stale = 'The card changed while you were reading. Review it before trying again.';

export function legacyRead(target, named) {
  if ('revision' in target) return target;
  const job = named(target.key);
  if (job.state !== 'done' || !job.uniqueNews || target.newsAt !== job.newsAt) return target;
  return { ...target, revision: job.revision };
}

function matches(target, job, revision) {
  return Number.isSafeInteger(target.revision) && target.revision > 0 &&
    attention.tap(target.key, target.revision, job.key, revision);
}

export function cardActions({ named, refuse, newId, commit, contextHashOf }) {
  function questionAt(target) {
    if (!target || typeof target !== 'object') refuse(400, 'Invalid request.');
    const { key, seal, qid, revision, contextHash } = target;
    if (typeof key !== 'string' || !key || !Number.isSafeInteger(qid) || qid < 0 ||
        !Number.isSafeInteger(seal) || seal <= 0 || !Number.isSafeInteger(revision) || revision <= 0 ||
        typeof contextHash !== 'string' || !contextHash) {
      refuse(400, 'Missing question target (key, qid, seal, revision, contextHash).');
    }
    const job = named(key), q = job.question;
    const liveHash = contextHashOf(job.key);
    if (!liveHash || !q || !matches({ key, revision: seal }, job, q.seal) ||
        !board.matches_view_str(qid, q.qid, seal, q.seal, revision, job.revision, contextHash, liveHash)) {
      refuse(409, 'The card or question changed while you were reading. Review it before trying again.');
    }
    return { job, q, contextHash: liveHash };
  }

  const writes = {
    '/api/seen': async (target) => {
      const job = named(target.key);
      if (target.newsAt !== job.newsAt || !matches(target, job, job.revision)) {
        refuse(409, stale);
      }
      const eid = newId();
      await commit(eid, board.seen_line(eid, job.key, target.revision));
      return {};
    },
    '/api/dismiss': async (target) => {
      const { q } = questionAt(target), eid = newId();
      await commit(eid, board.dismiss_line(eid, q.qid));
      return {};
    },
    '/api/answer': async (target) => {
      const { q } = questionAt(target), { choice } = target;
      if (!['yes', 'no'].includes(choice)) refuse(400, 'Answer must be yes or no.');
      if (choice === 'yes') refuse(403, 'Approvals require your approval passkey.');
      const eid = newId();
      await commit(eid, board.answer_line(eid, q.qid, q.seal, choice));
      return {};
    },
  };
  return { writes, questionAt };
}
