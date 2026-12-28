// Job Radar on the web: registers the service worker and suggests installing the app.
// Chrome, Edge and Samsung Internet get an Install button (beforeinstallprompt).
// Safari on iPhone and iPad has no install prompt, so it gets a short Add to Home Screen hint.
(function () {
  'use strict';
  var HIDE_KEY = 'jr.installHint', HIDE_FOR = 30 * 864e5;
  var mq = function (q) { return window.matchMedia && window.matchMedia(q).matches; };
  var standalone = mq('(display-mode: standalone)') || mq('(display-mode: window-controls-overlay)') || mq('(display-mode: minimal-ui)') || navigator.standalone === true;
  var ua = navigator.userAgent;
  var ios = /iPad|iPhone|iPod/.test(ua) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
  var iosMajor = +((ua.match(/OS (\d+)_/) || [])[1] || 0);
  var inApp = /FBAN|FBAV|Instagram|LinkedInApp|GSA\/|Snapchat|Line\/|; wv\)/.test(ua);
  var iosOther = ios && /CriOS|FxiOS|EdgiOS|OPiOS|DuckDuckGo/.test(ua);
  var macSafari = !ios && /Macintosh/.test(ua) && !/Chrome|Chromium|Edg\/|Firefox/.test(ua) && +((ua.match(/Version\/(\d+)/) || [])[1] || 0) >= 17;
  var androidFirefox = /Android/.test(ua) && /Firefox\//.test(ua);

  // Shared with the push code (push.js) and the Flutter app.
  window.jrPwa = { standalone: standalone, ios: ios, swReady: null };

  if ('serviceWorker' in navigator) {
    window.jrPwa.swReady = new Promise(function (done) {
      window.addEventListener('load', function () {
        navigator.serviceWorker.register('sw.js').then(done, function (e) { console.warn('Job Radar: offline mode is off', e); done(null); });
      });
    });
  }

  function hidden() {
    try {
      var v = localStorage.getItem(HIDE_KEY);
      return v === 'installed' || (v && Date.now() - +v < HIDE_FOR);
    } catch (_) { return false; }
  }
  function remember(v) { try { localStorage.setItem(HIDE_KEY, v); } catch (_) {} }

  var SHARE = '<svg class="jr-i" viewBox="0 0 24 24" aria-hidden="true"><path d="M12 3v12M8 7l4-4 4 4" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/><path d="M8 10H6.5A1.5 1.5 0 0 0 5 11.5v8A1.5 1.5 0 0 0 6.5 21h11a1.5 1.5 0 0 0 1.5-1.5v-8A1.5 1.5 0 0 0 17.5 10H16" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"/></svg>';
  var TEXT = {
    prompt: 'Open it from your home screen or desktop, full screen, with job alerts.',
    ios: 'Tap ' + SHARE + ' Share, then <b>Add to Home Screen</b>. On newer iPhones, Share is in the ••• menu. Job alerts work once it is on your Home Screen.',
    'ios-other': 'Tap ' + SHARE + ' Share in the address bar, then <b>Add to Home Screen</b>. Job alerts work once it is on your Home Screen.',
    mac: 'In the menu bar, choose <b>File &gt; Add to Dock</b>.',
    firefox: 'Open the <b>⋮</b> menu, then <b>Add app to Home screen</b>.'
  };

  var deferred = null, bar = null;

  window.addEventListener('beforeinstallprompt', function (e) {
    e.preventDefault(); // keep the browser's own mini bar away; ours explains what installing gives
    deferred = e;
    if (!standalone && !hidden()) later(function () { show('prompt'); });
  });

  window.addEventListener('appinstalled', function () {
    remember('installed');
    deferred = null;
    close();
  });

  if (standalone || hidden() || inApp) return;
  if (ios && (!iosOther || iosMajor >= 17)) later(function () { show(iosOther ? 'ios-other' : 'ios'); });
  else if (macSafari) later(function () { show('mac'); });
  else if (androidFirefox) later(function () { show('firefox'); });

  // Waits until Flutter has drawn the first screen.
  function later(fn) {
    var go = function () { setTimeout(fn, 2500); };
    if (document.readyState === 'complete') go(); else window.addEventListener('load', go);
  }

  function show(kind) {
    if (bar || standalone || hidden()) return;
    style();
    bar = document.createElement('div');
    bar.className = 'jr-install';
    bar.setAttribute('role', 'dialog');
    bar.setAttribute('aria-label', 'Install Job Radar');
    bar.innerHTML =
      '<img src="icons/Icon-192.png" alt="" width="44" height="44">' +
      '<div class="jr-txt"><strong>Install Job Radar</strong><span>' + TEXT[kind] + '</span></div>' +
      (kind === 'prompt' ? '<button type="button" class="jr-go">Install</button>' : '') +
      '<button type="button" class="jr-x" aria-label="Not now">✕</button>';
    document.body.appendChild(bar);
    requestAnimationFrame(function () { requestAnimationFrame(function () { if (bar) bar.classList.add('jr-on'); }); });
    bar.querySelector('.jr-x').addEventListener('click', function () { remember(String(Date.now())); close(); });
    var go = bar.querySelector('.jr-go');
    if (go) go.addEventListener('click', function () {
      if (!deferred) return close();
      var p = deferred;
      deferred = null;
      p.prompt();
      p.userChoice.then(function (c) { remember(c && c.outcome === 'accepted' ? 'installed' : String(Date.now())); }, function () {});
      close();
    });
  }

  function close() {
    if (!bar) return;
    var b = bar;
    bar = null;
    b.classList.remove('jr-on');
    setTimeout(function () { b.remove(); }, 300);
  }

  function style() {
    if (document.getElementById('jr-install-css')) return;
    var s = document.createElement('style');
    s.id = 'jr-install-css';
    s.textContent =
      '@font-face{font-family:JrSchibsted;src:url(assets/assets/fonts/SchibstedGrotesk.ttf);font-display:swap}' +
      '.jr-install{position:fixed;z-index:2147483647;left:50%;top:12px;width:min(440px,calc(100vw - 24px));box-sizing:border-box;display:flex;align-items:center;gap:12px;padding:12px 12px 12px 14px;' +
      'background:#14161C;color:#F4F5F8;border:1px solid #272B35;border-radius:24px;box-shadow:0 12px 40px rgba(0,0,0,.45);font:14px/1.35 JrSchibsted,system-ui,-apple-system,sans-serif;' +
      'transform:translate(-50%,-140%);opacity:0;transition:transform .3s ease,opacity .3s ease}' +
      '.jr-install.jr-on{transform:translate(-50%,0);opacity:1}' +
      '.jr-install img{border-radius:12px;flex:none}' +
      '.jr-txt{flex:1;min-width:0;display:flex;flex-direction:column;gap:2px}' +
      '.jr-txt strong{font-size:15px;font-weight:600;letter-spacing:-.1px}' +
      '.jr-txt span{color:#979DAD;font-size:13px}.jr-txt b{color:#F4F5F8;font-weight:600}' +
      '.jr-i{width:16px;height:16px;vertical-align:-3px;color:#B4BEFF}' +
      '.jr-go{flex:none;border:0;border-radius:999px;background:#B4BEFF;color:#10132A;font:600 14px JrSchibsted,system-ui,sans-serif;padding:0 18px;height:40px;cursor:pointer}' +
      '.jr-x{flex:none;border:0;background:transparent;color:#979DAD;font-size:16px;width:36px;height:36px;border-radius:50%;cursor:pointer}' +
      '.jr-x:hover,.jr-x:focus-visible{background:#1E2129;color:#F4F5F8}' +
      '@media (prefers-reduced-motion:reduce){.jr-install{transition:none}}';
    document.head.appendChild(s);
  }
})();
