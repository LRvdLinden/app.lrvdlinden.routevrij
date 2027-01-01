/*!
© 2026 PixelForges. Alle rechten voorbehouden.
Deze code (geheel of gedeeltelijk) is eigendom van PixelForges en mag niet
worden gekopieerd, hergebruikt, aangepast of verspreid zonder voorafgaande
schriftelijke toestemming.
Toestemming aanvragen: https://pixelforges.nl (contactformulier) of hallo@pixelforges.nl

© 2026 PixelForges. All rights reserved.
This code (in whole or in part) is the property of PixelForges and may not be
copied, reused, modified or distributed without prior written permission.
Request permission: https://pixelforges.nl (contact form) or hallo@pixelforges.nl
*/
// Verschijnen bij scrollen, de keuze bij "Wat je telefoon verlaat" en de versie van de Android-app. Geen cookies en niets naar anderen.
(function () {
  "use strict";
  var $$ = function (s, e) { return [].slice.call((e || document).querySelectorAll(s)); };

  // alleen wat nog onder beeld staat komt in beeld geschoven; zonder script is alles gewoon te zien
  if ("IntersectionObserver" in window && !matchMedia("(prefers-reduced-motion: reduce)").matches) {
    var io = new IntersectionObserver(function (es) { es.forEach(function (e) { if (e.isIntersecting) { e.target.classList.add("aan"); e.target.classList.remove("wacht"); io.unobserve(e.target); } }); }, { rootMargin: "0px 0px -6% 0px" });
    $$(".r").forEach(function (e) { if (e.getBoundingClientRect().top > innerHeight) { e.classList.add("wacht"); io.observe(e); } });
  }

  // wat je telefoon verlaat: één onderwerp tegelijk
  $$(".tocht").forEach(function (d) {
    var k = $$(".tk4 button", d), p = $$(".tp", d); d.querySelector(".tk4").hidden = false; d.classList.add("kies");
    function kies(i) { k.forEach(function (b, j) { b.setAttribute("aria-pressed", String(j === i)); }); p.forEach(function (x, j) { x.classList.toggle("nu", j === i); }); }
    k.forEach(function (b, i) { b.addEventListener("click", function () { kies(i); }); }); kies(0);
  });

  // staat er een Android-app klaar, dan tonen we de knop met versie en controlegetal
  if (document.querySelector("[data-apk]")) fetch("/download/android.json", { cache: "no-store" }).then(function (r) { return r.ok ? r.json() : null; }).then(function (a) {
    if (!a || !(a.versionCode > 0)) return;
    var t = document.documentElement.lang, n = a.notes || {};
    $$("[data-apk]").forEach(function (e) { e.hidden = false; }); $$("[data-geen-apk]").forEach(function (e) { e.hidden = true; });
    var f = { versie: a.versionName + " (" + a.versionCode + ")", grootte: a.size ? (a.size / 1e6).toLocaleString(t, { maximumFractionDigits: 1 }) + " MB" : "", datum: a.published ? new Date(a.published).toLocaleDateString(t, { day: "numeric", month: "long", year: "numeric" }) : "", nieuw: n[t], sha: a.sha256 };
    $$("[data-f]").forEach(function (e) { if (f[e.dataset.f]) e.textContent = f[e.dataset.f]; });
  }).catch(function () {});

  // tellen hoe vaak een pagina wordt bekeken: alleen dagtotalen op onze eigen server, zonder cookies, internetadres of toestelcode (zie de
  // privacyverklaring). Niet als je browser vraagt om je niet te volgen.
  if (location.hostname === "routevrij.lrvdlinden.app" && navigator.doNotTrack !== "1" && navigator.globalPrivacyControl !== true && !document.querySelector('meta[name="robots"][content="noindex"]')) {
    var van = ""; try { van = document.referrer && new URL(document.referrer).hostname !== location.hostname ? new URL(document.referrer).origin : ""; } catch (e) {}
    var tel = function (event, platform, ref) {
      try { fetch("https://stats.lrvdlinden.app/api/track", { method: "POST", mode: "cors", credentials: "omit", referrerPolicy: "no-referrer", keepalive: true, body: JSON.stringify({ app: "routevrij", event: event, platform: platform, page: location.pathname, lang: document.documentElement.lang, ref: ref }) }).catch(function () {}); } catch (e) {}
    };
    tel("pageview", "web", van);
    document.addEventListener("click", function (e) { var a = e.target.closest && e.target.closest('a[href$="/download/routevrij.apk"]'); if (a) tel("download_click", "android", ""); });
  }
})();
