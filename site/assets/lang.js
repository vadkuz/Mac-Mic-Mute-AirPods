// Language auto-detection for mac-mic-mute-airpods.vercel.app
// - On the root page (/), redirect once to the visitor's browser language
//   when it matches a localized version.
// - A manual click on the language switcher is stored and always wins.
// - Localized pages never auto-redirect (the visitor already chose).
(function () {
  var LOCALES = {
    ru: '/ru/', zh: '/zh-cn/', es: '/es/', hi: '/hi/', fr: '/fr/', ar: '/ar/',
    bn: '/bn/', pt: '/pt/', ur: '/ur/', id: '/id/', de: '/de/', ja: '/ja/', pcm: '/pcm/'
  };
  var KEY = 'mm-lang';

  function pickLocale(languages) {
    if (!languages) return null;
    for (var i = 0; i < languages.length; i++) {
      var primary = String(languages[i]).toLowerCase().split('-')[0];
      if (primary === 'en') return null; // explicit English preference: stay
      if (LOCALES[primary]) return LOCALES[primary];
    }
    return null;
  }

  function storedChoice() {
    try {
      var v = localStorage.getItem(KEY);
      if (v === '/') return v;
      for (var k in LOCALES) {
        if (LOCALES[k] === v) return v;
      }
    } catch (e) { /* private mode etc. */ }
    return null;
  }

  if (typeof window !== 'undefined' && window.location.pathname === '/') {
    var target = storedChoice() || pickLocale(navigator.languages || [navigator.language]);
    if (target && target !== '/') {
      window.location.replace(target + window.location.search + window.location.hash);
    }
  }

  function remember(ev) {
    try {
      var path = new URL(ev.currentTarget.href).pathname;
      localStorage.setItem(KEY, path);
    } catch (e) { /* ignore */ }
  }

  if (typeof document !== 'undefined') {
    document.addEventListener('DOMContentLoaded', function () {
      var links = document.querySelectorAll('.langs a');
      for (var i = 0; i < links.length; i++) {
        links[i].addEventListener('click', remember);
      }
    });
  }

  var CHECK_SVG = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M20 6L9 17l-5-5"></path></svg>';

  function copyText(text) {
    if (typeof navigator !== 'undefined' && navigator.clipboard && window.isSecureContext) {
      return navigator.clipboard.writeText(text);
    }
    return new Promise(function (resolve, reject) {
      var ta = document.createElement('textarea');
      ta.value = text;
      ta.setAttribute('readonly', '');
      ta.style.position = 'fixed';
      ta.style.opacity = '0';
      document.body.appendChild(ta);
      ta.select();
      try {
        if (document.execCommand('copy')) resolve();
        else reject(new Error('copy failed'));
      } catch (e) { reject(e); }
      document.body.removeChild(ta);
    });
  }

  if (typeof document !== 'undefined') {
    document.addEventListener('DOMContentLoaded', function () {
      var btns = document.querySelectorAll('[data-copy]');
      for (var i = 0; i < btns.length; i++) {
        (function (btn) {
          btn.addEventListener('click', function () {
            copyText(btn.getAttribute('data-copy')).then(function () {
              var orig = btn.innerHTML;
              btn.innerHTML = CHECK_SVG;
              btn.classList.add('copied');
              setTimeout(function () {
                btn.innerHTML = orig;
                btn.classList.remove('copied');
              }, 1600);
            }).catch(function () { /* clipboard unavailable: ignore */ });
          });
        })(btns[i]);
      }
    });
  }

  if (typeof module !== 'undefined' && module.exports) {
    module.exports = { pickLocale: pickLocale, LOCALES: LOCALES };
  }
})();
