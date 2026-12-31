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
// Alleen voor de Android-pagina: staat er een app klaar, dan tonen we de knop met versie en controlegetal. Verder doet deze site niets met scripts.
(function () {
  "use strict";
  var h = document.querySelector("[data-android]"); if (!h) return;
  fetch("/download/android.json", { cache: "no-store" }).then(function (r) { return r.json(); }).then(function (d) {
    if (!d.versionCode) return;
    h.querySelector("a").hidden = false; h.querySelector("[data-wacht]").hidden = true; h.querySelector("[data-info]").hidden = false;
    h.querySelector("[data-v]").textContent = d.versionName; h.querySelector("[data-mb]").textContent = Math.round(d.size / 1e6);
    var s = document.querySelector("[data-sha]"); if (d.sha256) { s.hidden = false; s.querySelector("code").textContent = d.sha256; }
  }).catch(function () {});
})();
