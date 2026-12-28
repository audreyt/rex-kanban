// SPDX-License-Identifier: CC0-1.0
const VERSION = 'rex-kanban-shell-__PHONE_EDITION__';
const SHELL = new Set([
  '/index.html',
  '/manifest.webmanifest',
  '/icon.svg',
  '/apple-touch-icon.png',
  '/icon-192.png',
  '/icon-512.png',
  '/page/style.css',
  '/page/i18n.js',
  '/page/phone.js',
  '/page/view.js',
  '/page/card.js',
  '/page/chart.js',
  '/page/context.js',
  '/page/answers.js',
  '/page/signs.js',
  '/page/gen/board.mjs',
  '/flow/flow.mjs',
  '/flow/kernel.mjs',
  '/flow/attention/kernel.mjs',
  '/flow/trace/trace.mjs',
  '/flow/trace/kernel.mjs',
]);

async function installShell() {
  const cache = await caches.open(VERSION);
  await Promise.all([...SHELL].map(async (path) => {
    const response = await fetch(path, { credentials: 'omit', redirect: 'error', cache: 'reload' });
    const policy = response.headers.get('Cache-Control') || '';
    if (response.status !== 200 || response.redirected || /private|no-store/i.test(policy)) {
      throw new Error(`Not a public shell asset: ${path}`);
    }
    await cache.put(path, response);
  }));
  await self.skipWaiting();
}

self.addEventListener('install', (event) => event.waitUntil(installShell()));

self.addEventListener('activate', (event) => event.waitUntil((async () => {
  for (const key of await caches.keys()) {
    if (key.startsWith('rex-kanban-shell-') && key !== VERSION) await caches.delete(key);
  }
  await self.clients.claim();
})()));

async function fromCache(path) {
  return (await caches.open(VERSION)).match(path);
}

self.addEventListener('fetch', (event) => {
  const request = event.request;
  const url = new URL(request.url);
  if (request.method !== 'GET' || url.origin !== self.location.origin || url.search ||
      url.pathname.startsWith('/api/')) return;
  if (request.mode === 'navigate' && (url.pathname === '/' || url.pathname === '/index.html')) {
    event.respondWith(fetch(request).catch(() => fromCache('/index.html')));
  } else if (SHELL.has(url.pathname)) {
    event.respondWith(fetch(request).catch(() => fromCache(url.pathname)));
  }
});
