// Web push for Job Radar: asks for permission, subscribes this browser and shows a test alert.
// Used by lib/push_web.dart. The alerts themselves come from the Supabase function push-alerts.
(function () {
  'use strict';
  var ok = function () { return 'serviceWorker' in navigator && 'PushManager' in window && 'Notification' in window; };
  var bytes = function (b64) {
    var s = atob((b64 + '='.repeat((4 - (b64.length % 4)) % 4)).replace(/-/g, '+').replace(/_/g, '/'));
    var a = new Uint8Array(s.length);
    for (var i = 0; i < s.length; i++) a[i] = s.charCodeAt(i);
    return a;
  };
  var same = function (sub, key) {
    var k = sub.options && sub.options.applicationServerKey;
    if (!k) return true;
    var a = new Uint8Array(k), b = bytes(key);
    if (a.length !== b.length) return false;
    for (var i = 0; i < a.length; i++) if (a[i] !== b[i]) return false;
    return true;
  };
  window.jrPush = {
    state: function () {
      if (ok()) return Notification.permission;
      var p = window.jrPwa;
      return p && p.ios && !p.standalone ? 'ios-install' : 'unsupported';
    },
    // Called straight from a tap, so the browser shows its question.
    ask: function () {
      if (!ok()) return Promise.resolve('unsupported');
      try { return Promise.resolve(Notification.requestPermission()).then(function (p) { return p || Notification.permission; }); }
      catch (e) { return Promise.resolve(Notification.permission); }
    },
    subscribe: async function (key) {
      if (!ok() || Notification.permission !== 'granted') return null;
      var reg = await navigator.serviceWorker.ready;
      var sub = await reg.pushManager.getSubscription();
      if (sub && !same(sub, key)) { await sub.unsubscribe(); sub = null; }
      if (!sub) sub = await reg.pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: bytes(key) });
      return JSON.stringify(sub);
    },
    show: async function (title, body, key) {
      var reg = await navigator.serviceWorker.ready;
      await reg.showNotification(title, { body: body, icon: reg.scope + 'icons/Icon-192.png', badge: reg.scope + 'icons/badge-96.png', tag: key || undefined, data: { key: key || null } });
    },
    onTap: function (cb) {
      if ('serviceWorker' in navigator) navigator.serviceWorker.addEventListener('message', function (e) {
        if (e.data && e.data.type === 'jr-alert') cb(e.data.key || '');
      });
    },
  };
})();
