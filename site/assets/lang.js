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

  if (typeof module !== 'undefined' && module.exports) {
    module.exports = { pickLocale: pickLocale, LOCALES: LOCALES };
  }
})();
