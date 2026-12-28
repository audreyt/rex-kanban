// SPDX-License-Identifier: CC0-1.0
import core from './gen/board.mjs';
import { t } from './i18n.js';
import { make, dateHelp, signedRows } from './view.js';

export function confirmWords(words) {
  const copy = t();
  const pre = make('pre', { className: 'sign-text', tabIndex: 0, autofocus: true });
  const render = signedRows(pre, words);
  const cancel = make('button', { type: 'button', className: 'plain-button', textContent: copy.cancel });
  const yes = make('button', { type: 'button', className: 'main-button', disabled: true, textContent: copy.approveWithPasskey });
  const hint = make('p', { className: 'sign-scroll-hint', role: 'status', textContent: copy.signScrollHint });
  const dialog = make('dialog', { className: 'review', ariaLabel: copy.signPreviewTitle },
    make('header', {}, make('h2', { textContent: copy.signPreviewTitle }), dateHelp(words)), pre, hint, make('div', { className: 'row' }, cancel, yes));
  document.body.append(dialog);
  dialog.showModal();
  pre.focus({ preventScroll: true });

  let seen = 0, layout = '', frame = 0;
  function measure() {
    const text = render();
    if (!text) { seen = 0; yes.disabled = true; return; }
    const view = pre.getBoundingClientRect();
    const range = document.createRange();
    range.selectNodeContents(pre);
    const rows = [...range.getClientRects()].filter((r) => r.height > 0 && r.width > 0);
    const size = [pre.clientWidth, rows.length, getComputedStyle(pre).font].join(':');
    if (layout !== size) {
      layout = size;
      seen = 0;
    }
    const fits = !document.hidden && dialog.open && pre.textContent === text &&
      pre.clientHeight > 0 && pre.scrollWidth <= pre.clientWidth &&
      view.top >= 0 && view.bottom <= innerHeight && view.left >= 0 && view.right <= innerWidth &&
      rows.every((row) => row.left >= view.left && row.right <= view.right + 0.5);
    const first = rows.findIndex((row) => row.top >= view.top);
    let end = first;
    if (fits && first >= 0) {
      while (end < rows.length && rows[end].bottom <= view.bottom) end++;
      seen = core.advance(seen, first, end);
    }
    yes.disabled = !core.complete(rows.length, seen, fits);
    const message = yes.disabled ? copy.signScrollHint : copy.reviewComplete;
    if (hint.textContent !== message) hint.textContent = message;
  }
  function schedule() {
    if (!frame) frame = requestAnimationFrame(() => {
      frame = 0;
      measure();
    });
  }
  return new Promise((resolve) => {
    const resize = new ResizeObserver(schedule);
    resize.observe(pre);
    pre.onscroll = schedule;
    document.addEventListener('visibilitychange', schedule);
    cancel.onclick = () => dialog.close();
    yes.onclick = () => {
      measure();
      if (!yes.disabled) dialog.close('approved');
    };
    dialog.onclose = () => {
      cancelAnimationFrame(frame);
      resize.disconnect();
      document.removeEventListener('visibilitychange', schedule);
      dialog.remove();
      resolve(dialog.returnValue === 'approved');
    };
    schedule();
  });
}
