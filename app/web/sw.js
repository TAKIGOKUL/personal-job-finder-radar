// Job Radar service worker: lets the installed app open offline and shows push alerts.
// Network first, so an online visit always gets the newest build and jobs; the cache is only a fallback.
'use strict';

const CACHE = 'job-radar-v2';
const BASE = self.registration.scope; // .../personal-job-finder-radar/app/
const JOBS = new URL('../data/jobs.json', BASE).pathname;
const SHELL = ['', 'flutter_bootstrap.js', 'main.dart.js', 'manifest.json', 'pwa.js', 'push.js', 'favicon.png', 'icons/Icon-192.png', 'icons/Icon-512.png'];

self.addEventListener('install', (e) => {
  self.skipWaiting();
  // A file that is missing from a build must not stop the worker from installing.
  e.waitUntil(caches.open(CACHE).then((c) => Promise.all(SHELL.map((p) => c.add(new Request(BASE + p, { cache: 'reload' })).catch(() => {})))));
});

self.addEventListener('activate', (e) => {
  e.waitUntil((async () => {
    // Other GitHub Pages sites share this origin, so only this app's own old caches are removed.
    for (const k of await caches.keys()) if (k.startsWith('job-radar-') && k !== CACHE) await caches.delete(k);
    await self.clients.claim();
  })());
});

self.addEventListener('fetch', (e) => {
  const r = e.request;
  if (r.method !== 'GET' || r.headers.has('range')) return;
  const url = new URL(r.url);
  if (url.origin !== self.location.origin) return;
  if (!url.href.startsWith(BASE) && url.pathname !== JOBS) return;
  e.respondWith(networkFirst(e, r, url));
});

async function networkFirst(e, r, url) {
  // One entry per file: the app adds a changing ?t= to jobs.json, and sign-in adds ?code= to the page.
  const key = url.origin + url.pathname;
  const cache = await caches.open(CACHE);
  try {
    const res = await fetch(r);
    if (res.ok && res.type === 'basic') e.waitUntil(cache.put(key, res.clone()).catch(() => {}));
    return res;
  } catch (err) {
    const hit = (await cache.match(key)) || (r.mode === 'navigate' ? (await cache.match(BASE)) || (await cache.match(BASE + 'index.html')) : undefined);
    if (hit) return hit;
    throw err;
  }
}

// Push alerts, sent by the Supabase function push-alerts (supabase/functions/push-alerts).
self.addEventListener('push', (e) => {
  let d = {};
  try { d = e.data ? e.data.json() : {}; } catch (_) { d = { body: e.data ? e.data.text() : '' }; }
  e.waitUntil(self.registration.showNotification(d.title || 'Job Radar', {
    body: d.body || '',
    icon: BASE + 'icons/Icon-192.png',
    badge: BASE + 'icons/badge-96.png',
    tag: d.tag || d.key || undefined,
    data: { key: d.key || null },
  }));
});

self.addEventListener('notificationclick', (e) => {
  e.notification.close();
  const key = e.notification.data && e.notification.data.key;
  const target = BASE + (key ? '?job=' + encodeURIComponent(key) : '');
  e.waitUntil((async () => {
    const open = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
    for (const c of open) {
      if (c.url.startsWith(BASE) && 'focus' in c) {
        c.postMessage({ type: 'jr-alert', key });
        return c.focus();
      }
    }
    return self.clients.openWindow(target);
  })());
});
