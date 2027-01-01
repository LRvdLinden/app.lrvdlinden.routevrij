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
// De rit op de homepage en in de telefoon op de Android-pagina: een klein stukje wereld in meters, getekend met een camera achter de auto.
(function () {
  "use strict";
  var doos = document.getElementById("rit"); if (!doos) return;
  var doek = doos.querySelector("canvas"), c = doek.getContext("2d"), rustig = matchMedia("(prefers-reduced-motion: reduce)");
  var X = JSON.parse(doos.dataset.t), $ = function (s) { return doos.querySelector(s); }, B = 0, H = 0, D = 1;

  // ---- wegen: x is oost, y is noord, koers in radialen vanaf het noorden
  function pad(x, y, k) { this.p = [[x, y, k]]; this.x = x; this.y = y; this.k = k; }
  pad.prototype = {
    stap: function (dx, dk) { var m = this.k + dk / 2; this.k += dk; this.x += Math.sin(m) * dx; this.y += Math.cos(m) * dx; this.p.push([this.x, this.y, this.k]); return this; },
    recht: function (l) { for (var i = 0, n = Math.ceil(l / 4); i < n; i++) this.stap(l / n, 0); return this; },
    bocht: function (r, a) { var l = Math.abs(r * a), n = Math.max(6, Math.ceil(l / 3)); for (var i = 0; i < n; i++) this.stap(l / n, a / n); return this; },
    strook: function (zij, l) { var n = Math.ceil(l / 3), x = this.x, y = this.y, k = this.k; for (var i = 1; i <= n; i++) { var t = i / n, z = zij * (t * t * (3 - 2 * t)); this.x = x + Math.sin(k) * l * t + Math.cos(k) * z; this.y = y + Math.cos(k) * l * t - Math.sin(k) * z; this.p.push([this.x, this.y, k + Math.atan(zij * 6 * t * (1 - t) / l)]); } return this; }
  };
  function lang(p) { var s = [0]; for (var i = 1; i < p.length; i++) s.push(s[i - 1] + Math.hypot(p[i][0] - p[i - 1][0], p[i][1] - p[i - 1][1])); return s; }
  function weg(x, y, k, f) { var w = new pad(x, y, k); f(w); return w.p; }
  var O = Math.PI / 2, KRUIS = 268, STRAAT = 330;      // x van de zijstraat, y van de weg naar het oosten
  var begin = function (w) { w.recht(130).strook(3.6, 70).recht(40).strook(3.6, 60).recht(40).bocht(90, O).recht(KRUIS - 95.4 - 12); };
  var nieuw = weg(-1.8, -100, 0, function (w) { begin(w); w.bocht(12, -O).recht(170); }), oud = weg(-1.8, -100, 0, function (w) { begin(w); w.recht(232).bocht(12, -O).recht(150); });
  var LN = lang(nieuw), EIND = LN[LN.length - 1], AF = 240, BOCHTEIND = AF + 100 + 90 * O, SPLITS = BOCHTEIND + KRUIS - 95.4 - 12, HERZIEN = BOCHTEIND + 20;
  var DOEL = nieuw[nieuw.length - 1];
  // [punten, breedte, soort]
  var wegen = [
    [weg(-27, -500, 0, function (w) { w.recht(1900); }), 16.5, "snel"], [weg(0, -500, 0, function (w) { w.recht(1900); }), 16.5, "snel"],
    [weg(5.4, 190, 0, function (w) { w.recht(50).bocht(90, O); }), 8, "afrit"], [weg(95, STRAAT, O, function (w) { w.recht(900); }), 8.4, "weg"],
    [weg(KRUIS, 130, 0, function (w) { w.recht(620); }), 7, "straat"], [weg(488, 60, 0, function (w) { w.recht(700); }), 8, "straat"],
    [weg(150, 440, O, function (w) { w.recht(520); }), 6, "straat"], [weg(150, 560, O, function (w) { w.recht(520); }), 6, "straat"], [weg(170, 230, O, function (w) { w.recht(500); }), 6, "straat"],
    [weg(380, 130, 0, function (w) { w.recht(520); }), 6, "straat"]
  ];
  var FILE = [SPLITS + 22, SPLITS + 200];
  var water = [[-70, -300], [-52, -300], [-60, 120], [-84, 420], [-78, 900], [-140, 900], [-150, 380], [-120, 60]], park = [[20, 40], [150, 60], [160, 210], [70, 225], [22, 170]], park2 = [[286, 462], [366, 462], [366, 542], [286, 542]];
  var huizen = [], zaad = 7; function gek() { zaad = (zaad * 16807) % 2147483647; return zaad / 2147483647; }
  [[176, 345, 252, 432], [284, 345, 366, 432], [396, 345, 474, 432], [176, 455, 252, 548], [396, 455, 474, 548], [176, 574, 252, 700], [284, 574, 366, 700], [396, 574, 474, 700], [176, 244, 252, 316], [284, 244, 366, 316], [396, 244, 474, 316], [506, 345, 600, 548], [506, 160, 600, 316]].forEach(function (v) {
    for (var x = v[0]; x < v[2] - 14; x += 25) for (var y = v[1]; y < v[3] - 14; y += 27) if (gek() > .16) { var b = 12 + gek() * 7, d = 12 + gek() * 8; huizen.push([x, y, x + b, y + d, 5 + gek() * gek() * 17]); }
  });
  var bomen = []; for (var i = 0; i < 26; i++) bomen.push([30 + gek() * 115, 60 + gek() * 145]); for (i = 0; i < 12; i++) bomen.push([290 + gek() * 72, 466 + gek() * 72]); for (i = 0; i < 22; i++) bomen.push([-46 + gek() * 7, -80 + i * 34]);

  // ---- camera
  var cam = { x: 0, y: 0, k: 0, h: 30, p: .5, a: 40 }, sk, ck, sp, cp, F, MX, MY, DICHT = 3;
  function richt() { sk = Math.sin(cam.k); ck = Math.cos(cam.k); sp = Math.sin(cam.p); cp = Math.cos(cam.p); }
  function zie(x, y, z) { var dx = x - cam.x, dy = y - cam.y, v = dx * sk + dy * ck, r = dx * ck - dy * sk, u = (z || 0) - cam.h; return [r, v * sp + u * cp, v * cp - u * sp]; }
  function veeg(l) { // vlak, afgesneden vlak voor de camera
    var uit = [], n = l.length; for (var i = 0; i < n; i++) { var a = l[i], b = l[(i + 1) % n], ia = a[2] > DICHT, ib = b[2] > DICHT; if (ia) uit.push(a); if (ia !== ib) { var t = (DICHT - a[2]) / (b[2] - a[2]); uit.push([a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, DICHT]); } }
    if (uit.length < 3) return false; c.beginPath(); for (i = 0; i < uit.length; i++) c.lineTo(MX + F * uit[i][0] / uit[i][2], MY - F * uit[i][1] / uit[i][2]); c.closePath(); return true;
  }
  function vlak(l, kleur) { if (veeg(l.map(function (p) { return zie(p[0], p[1], p[2]); }))) { c.fillStyle = kleur; c.fill(); } }
  function lint(p, breed, kleur, van, tot, s, zij) { // strook langs een lijn, in één vlak per zichtbaar stuk
    var li = [], re = [], h = breed / 2, o = zij || 0;
    function klaar() { if (li.length > 1) { c.beginPath(); li.forEach(function (q) { c.lineTo(q[0], q[1]); }); re.reverse().forEach(function (q) { c.lineTo(q[0], q[1]); }); c.closePath(); c.fillStyle = kleur; c.fill(); } li = []; re = []; }
    function zet(x, y, k) { var cx = Math.cos(k), sx = Math.sin(k), a = zie(x + cx * (o - h), y - sx * (o - h)), b = zie(x + cx * (o + h), y - sx * (o + h)); if (a[2] < DICHT || b[2] < DICHT || a[2] > 1500) return klaar(); li.push([MX + F * a[0] / a[2], MY - F * a[1] / a[2]]); re.push([MX + F * b[0] / b[2], MY - F * b[1] / b[2]]); }
    for (var i = 0; i < p.length; i++) { if (s && (s[i] < van || s[i] > tot)) { if (s[i] < van && s[i + 1] > van) { var t = (van - s[i]) / (s[i + 1] - s[i]); zet(p[i][0] + (p[i + 1][0] - p[i][0]) * t, p[i][1] + (p[i + 1][1] - p[i][1]) * t, p[i + 1][2]); } continue; } zet(p[i][0], p[i][1], p[i][2]); }
    klaar();
  }
  function plek(p, s, op) { op = Math.max(0, Math.min(s[s.length - 1], op)); var a = 0, b = s.length - 1; while (b - a > 1) { var m = (a + b) >> 1; if (s[m] <= op) a = m; else b = m; } var t = (op - s[a]) / (s[b] - s[a] || 1); return [p[a][0] + (p[b][0] - p[a][0]) * t, p[a][1] + (p[b][1] - p[a][1]) * t, p[a][2] + (p[b][2] - p[a][2]) * t]; }
  var LO = lang(oud);

  function teken(op, nieuwRoute, wissel, klaar, t) {
    var lucht = c.createLinearGradient(0, 0, 0, H * .5); lucht.addColorStop(0, "#C9BAF3"); lucht.addColorStop(1, "#F1ECFC"); c.fillStyle = lucht; c.fillRect(0, 0, B, H);
    var hor = MY - F * Math.tan(cam.p) * 1; hor = MY - F * (sp / cp); c.fillStyle = "#EDEAF3"; c.fillRect(0, Math.max(0, hor), B, H);
    vlak(water, "#C5DDEA"); vlak(park, "#CBE5D6"); vlak(park2, "#CBE5D6");
    wegen.forEach(function (w) { lint(w[0], w[1] + (w[2] === "snel" ? 2.4 : 1.8), w[2] === "snel" ? "#B9AEDB" : "#D5CEE4"); });
    wegen.slice().reverse().forEach(function (w) { lint(w[0], w[1], w[2] === "snel" ? "#D6CDEE" : "#FFFFFF"); });
    // strepen op de snelweg
    [0, -27].forEach(function (x) { [-3.6, 0, 3.6].forEach(function (z) { for (var y = Math.floor((cam.y - 40) / 12) * 12; y < cam.y + 260; y += 12) vlak([[x + z - .14, y], [x + z + .14, y], [x + z + .14, y + 5], [x + z - .14, y + 5]], "#FFFFFF"); }); });
    // route
    var kl = "#5B2CC9", br = 2.9;
    if (nieuwRoute < 1) { lint(oud, br + 1.2, "#FFFFFF", op, 1e9, LO); lint(oud, br, nieuwRoute > 0 ? "#A999D8" : kl, op, 1e9, LO); lint(oud, br, "#C3261C", Math.max(op, FILE[0]), FILE[1], LO); }
    else { lint(oud, br, "#C9BFE6", SPLITS, 1e9, LO); lint(oud, br, "#D98B84", FILE[0], FILE[1], LO); }
    if (nieuwRoute > 0) { var tot = SPLITS + (EIND - SPLITS) * nieuwRoute; lint(nieuw, br + 1.2, "#FFFFFF", op, tot, LN); lint(nieuw, br, kl, op, tot, LN); }
    // stilstaand verkeer
    for (var i = 0; i < 13; i++) { var q = plek(oud, LO, FILE[0] + 8 + i * 14 + (i % 3)); doos3(q, 2, 4.4, 1.5, i % 4 === 1 ? "#FF9A4D" : "#1C1533"); }
    // huizen en bomen, verste eerst
    var d = []; huizen.forEach(function (h) { var v = zie((h[0] + h[2]) / 2, (h[1] + h[3]) / 2)[2]; if (v > 6 && v < 640) d.push([v, h]); }); bomen.forEach(function (b) { var v = zie(b[0], b[1])[2]; if (v > 5 && v < 420) d.push([v, b]); });
    d.sort(function (a, b) { return b[0] - a[0]; }).forEach(function (e) { e[1].length > 2 ? huis(e[1]) : boom(e[1], e[0]); });
    // waas bij de horizon
    var w = c.createLinearGradient(0, hor - 2, 0, hor + H * .2); w.addColorStop(0, "rgba(241,236,252,1)"); w.addColorStop(1, "rgba(241,236,252,0)"); c.fillStyle = w; c.fillRect(0, hor - 2, B, H * .2 + 2);
    pech(op, t); ringen(klaar, t); vlag(klaar, t);
    if (nieuwRoute < 1 || wissel > 0) bord(plek(oud, LO, FILE[0] + 26), 1 - Math.max(0, nieuwRoute - .6) * 2.5);
    spoor(op); auto(plek(nieuw, LN, op));
  }
  function doos3(q, b, l, h, kleur) { var s = Math.sin(q[2]), k = Math.cos(q[2]), v = function (a, e, z) { return [q[0] + k * a + s * e, q[1] - s * a + k * e, z]; }; vlak([v(-b / 2, -l / 2, .1), v(b / 2, -l / 2, .1), v(b / 2, -l / 2, h), v(-b / 2, -l / 2, h)], "#C3261C"); vlak([v(-b / 2, -l / 2, h), v(b / 2, -l / 2, h), v(b / 2, l / 2, h), v(-b / 2, l / 2, h)], kleur); }
  function huis(h) {
    var a = h[0], b = h[1], e = h[2], f = h[3], z = h[4];
    if (cam.x < a) vlak([[a, b, 0], [a, f, 0], [a, f, z], [a, b, z]], "#D3CBE6"); if (cam.x > e) vlak([[e, b, 0], [e, f, 0], [e, f, z], [e, b, z]], "#D3CBE6");
    if (cam.y < b) vlak([[a, b, 0], [e, b, 0], [e, b, z], [a, b, z]], "#DDD6EC"); if (cam.y > f) vlak([[a, f, 0], [e, f, 0], [e, f, z], [a, f, z]], "#DDD6EC");
    vlak([[a, b, z], [e, b, z], [e, f, z], [a, f, z]], "#F7F4FC");
  }
  function punt(x, y, z) { var q = zie(x, y, z); return q[2] < DICHT ? null : [MX + F * q[0] / q[2], MY - F * q[1] / q[2], F / q[2]]; }
  function rond(p, r, kleur) { c.beginPath(); c.arc(p[0], p[1], r, 0, 7); c.fillStyle = kleur; c.fill(); }
  function boom(b) { var p = punt(b[0], b[1], 3.2); if (p) { rond(p, 3 * p[2], "#9CCBB0"); rond([p[0] - .7 * p[2], p[1] - .8 * p[2]], 1.9 * p[2], "#B4DAC4"); } }
  function bord(q, zicht) { var p = punt(q[0], q[1], 9); if (!p || zicht <= 0) return; var r = Math.max(15, Math.min(30, 8 * p[2])), g = punt(q[0], q[1], 0); c.globalAlpha = Math.min(1, zicht);
    c.strokeStyle = "#1C1533"; c.lineWidth = r * .14; if (g) { c.beginPath(); c.moveTo(g[0], g[1]); c.lineTo(p[0], p[1]); c.stroke(); } rond(p, r * 1.14, "#fff"); rond(p, r, "#FF9A4D"); c.fillStyle = "#1C1533";
    [-.42, .02, .46].forEach(function (y, i) { var b = r * (.3 + i * .1); c.beginPath(); c.roundRect(p[0] - b, p[1] + y * r - r * .14, 2 * b, r * .3, r * .1); c.fill(); }); c.globalAlpha = 1; }
  // kringen op de bestemming
  function ringen(klaar, t) { var p = punt(DOEL[0] + 13, DOEL[1] + 9, 0); if (!p || klaar <= 0) return; var b = Math.max(18, 7 * p[2]); for (var i = 0; i < 2; i++) { var g = (t / 1600 + i / 2) % 1; c.globalAlpha = (1 - g) * .8; c.beginPath(); c.ellipse(p[0], p[1], b * (.5 + g * 1.6), b * (.5 + g * 1.6) * .42, 0, 0, 7); c.strokeStyle = "#5B2CC9"; c.lineWidth = b * .1; c.stroke(); } c.globalAlpha = 1; }
  // het spoor achter de auto: stippen die oplossen zodra je verder rijdt
  function spoor(op) { for (var i = Math.ceil((op - 46) / 3.4); i * 3.4 < op - 5; i++) { var s = i * 3.4; if (s < 0) continue; var q = plek(nieuw, LN, s), p = punt(q[0], q[1], .1), oud_ = (op - s) / 46; if (!p) continue; c.globalAlpha = Math.pow(1 - oud_, 1.3) * .9; var g = Math.max(1, cam.h / 34), m = (.95 - .4 * oud_) * g * p[2]; c.beginPath(); c.ellipse(p[0], p[1], m, m * .62, 0, 0, 7); c.fillStyle = "#5B2CC9"; c.fill(); } c.globalAlpha = 1; }
  // stilstaande auto in de berm, met knipperende alarmlichten en het bordje van de melding
  var PECH = [10.4, 96, 0], PECHOP = 196;
  function pech(op, t) { if (op > PECHOP + 30) return; doos3(PECH, 2, 4.4, 1.5, "#1C1533"); var aan = t % 900 < 520; if (aan) [-.8, .8].forEach(function (z) { var p = punt(PECH[0] + z, PECH[1] - 2.2, .9); if (p) rond(p, Math.max(1.6, .42 * p[2]), "#FF9A4D"); });
    var q = punt(PECH[0], PECH[1], 7.5); if (!q) return; var r = Math.max(14, Math.min(28, 6 * q[2])), g = punt(PECH[0], PECH[1], 1.5); c.strokeStyle = "#1C1533"; c.lineWidth = r * .14; if (g) { c.beginPath(); c.moveTo(g[0], g[1]); c.lineTo(q[0], q[1]); c.stroke(); }
    rond(q, r * 1.14, "#fff"); rond(q, r, "#5B2CC9"); c.fillStyle = "#fff"; c.beginPath(); c.roundRect(q[0] - r * .56, q[1] - r * .08, r * 1.12, r * .4, r * .12); c.roundRect(q[0] - r * .34, q[1] - r * .42, r * .68, r * .44, r * .14); c.fill(); rond([q[0] - r * .32, q[1] + r * .36], r * .15, "#CDF24E"); rond([q[0] + r * .32, q[1] + r * .36], r * .15, "#CDF24E"); }
  // finishvlag op de bestemming: inkt en wit geblokt, limoen stok; bij aankomst gaat hij omhoog
  function vlag(klaar, t) { var x = DOEL[0] + 13, y = DOEL[1] + 9, p = punt(x, y, 0), q = punt(x, y, 7.5); if (!p || !q || zie(x, y, 0)[2] > 330) return;
    var u = klaar > 0 ? Math.min(1, Math.max(0, (t - RIJ + 250) / 700)) : 0, op_ = 1 + 1.7 * Math.pow(u - 1, 3) + .7 * Math.pow(u - 1, 2), h = Math.max(30, Math.min(H * .34, p[1] - q[1])) * (1.35 + .75 * (u ? op_ : 0)), d = Math.max(3, h * .045), b = Math.min(h * .62, Math.max(24, B - p[0] - 12)), v = h * .4, K = 6, R = 4;
    var golf = function (i) { return Math.sin(i * .95 - t / 240) * h * .028 * (i / K + .15) + i * h * .004; }, X = function (i) { return p[0] + d * .5 + b * i / K; }, Y = function (i, j) { return p[1] - h + h * .03 + v * j / R + golf(i); };
    c.lineCap = "round"; c.strokeStyle = "#1C1533"; c.lineWidth = d * 1.9; c.beginPath(); c.moveTo(p[0], p[1]); c.lineTo(p[0], p[1] - h); c.stroke();
    c.beginPath(); for (var i = 0; i <= K; i++) c.lineTo(X(i), Y(i, 0)); for (i = K; i >= 0; i--) c.lineTo(X(i), Y(i, R)); c.closePath(); c.fillStyle = "#fff"; c.fill(); c.lineJoin = "round"; c.lineWidth = Math.max(1.5, d * .45); c.stroke();
    c.fillStyle = "#1C1533"; for (i = 0; i < K; i++) for (var j = 0; j < R; j++) if ((i + j) % 2 === 0) { c.beginPath(); c.moveTo(X(i), Y(i, j)); c.lineTo(X(i + 1), Y(i + 1, j)); c.lineTo(X(i + 1), Y(i + 1, j + 1)); c.lineTo(X(i), Y(i, j + 1)); c.closePath(); c.fill(); }
    c.strokeStyle = "#CDF24E"; c.lineWidth = d; c.beginPath(); c.moveTo(p[0], p[1]); c.lineTo(p[0], p[1] - h); c.stroke(); c.lineCap = "butt"; }
  function auto(q) { var s = Math.sin(q[2]), k = Math.cos(q[2]), v = function (a, e, z) { return [q[0] + k * a + s * e, q[1] - s * a + k * e, z]; }, g = Math.max(1, cam.h / 34);
    var vorm = function (m, z) { m *= g; return [v(0, 4.4 * m, z), v(3 * m, -3.6 * m, z), v(0, -2 * m, z), v(-3 * m, -3.6 * m, z)]; };
    c.save(); c.filter = "none"; vlak(vorm(1.5, .02), "rgba(28,21,51,.16)"); vlak(vorm(1.34, .3), "#FFFFFF"); vlak(vorm(1.04, .5), "#1C1533"); vlak(vorm(.5, .6), "#CDF24E"); c.restore(); }

  // ---- het verhaal: de plek op de route per moment, met rustige snelheden
  var kmu = function (op) { return op < AF - 20 ? 100 : op < BOCHTEIND ? 100 - 50 * Math.min(1, (op - AF + 20) / 120) : op < SPLITS - 60 ? 50 : op < SPLITS + 30 ? 50 - 26 * Math.sin(Math.min(1, (op - SPLITS + 60) / 90) * Math.PI) : op < EIND - 70 ? 50 : Math.max(5, 50 * Math.sqrt(Math.max(0, (EIND - op) / 70))); };
  var T = [], tm = 0; for (var o = 0; o < EIND - .3; o += .5) { T.push([tm, o]); tm += .5 / (kmu(o) / 3.6 * 2.1) * 1000; }
  var RIJ = tm, STIL = 4600, TOTAAL = RIJ + STIL;
  function waar(t) { if (t >= RIJ) return EIND; var a = 0, b = T.length - 1; while (b - a > 1) { var m = (a + b) >> 1; if (T[m][0] <= t) a = m; else b = m; } return T[a][1] + (T[b][1] - T[a][1]) * (t - T[a][0]) / (T[b][0] - T[a][0] || 1); }
  var zacht = function (x) { x = Math.max(0, Math.min(1, x)); return x * x * (3 - 2 * x); };
  var laatst = {}; function tekst(s, x) { if (laatst[s] !== x) { laatst[s] = x; $(s).textContent = x; } } function klas(n, aan) { if (laatst["." + n] !== aan) { laatst["." + n] = aan; doos.classList.toggle(n, aan); } }
  function af(m) { m = Math.max(0, m); return m < 100 ? Math.round(m / 10) * 10 + " m" : Math.round(m / 50) * 50 + " m"; }

  function beeld(t) {
    var op = waar(t), her = (op - HERZIEN - 62) / 34, n = zacht(her), hoog = zacht((op - HERZIEN + 6) / 34) * (1 - zacht((op - HERZIEN - 96) / 40)), er = t >= RIJ - 250;
    // iets vooruitkijken in de bocht, zodat de camera soepel meedraait
    var a = plek(nieuw, LN, op), v = plek(nieuw, LN, op + 14), z = plek(nieuw, LN, op - 14), k = (a[2] * 2 + v[2] + z[2]) / 4, smal = B < 700;
    cam.k = k; cam.h = 25 + 58 * hoog; cam.p = .5 + .3 * hoog; var af_ = (smal ? 40 : 38) + 26 * hoog - (smal ? 0 : 4);
    F = Math.min(H * .95, B * (smal ? 1.25 : .78)); MX = smal ? B / 2 : B * .6; MY = H * .5; var vooruit = 6 * hoog;
    cam.x = a[0] - Math.sin(k) * (af_ - vooruit); cam.y = a[1] - Math.cos(k) * (af_ - vooruit); richt(); teken(op, n, op < SPLITS + 40 ? 1 : 0, er ? 1 : 0, t);
    // panelen
    var fase = er ? "er" : op < AF + 8 ? "afrit" : op < SPLITS + 6 ? (n > .5 ? "links" : "door") : "doel";
    if (laatst.fase !== fase) { laatst.fase = fase; doos.dataset.fase = fase; $(".rs-kop").textContent = X.kop[fase]; $(".rs-sub").textContent = X.sub[fase]; }
    tekst(".rs-af", er ? X.er : af(fase === "afrit" ? AF - op : fase === "door" ? SPLITS + 232 - op : fase === "links" ? SPLITS - op : EIND - op));
    klas("omweg", op > HERZIEN && her < .12); klas("gekozen", her > -.25 && her < .12); var gemeld = op > 12 && op < PECHOP; if (gemeld || op > PECHOP + 60) { tekst(".rs-pil span", gemeld ? X.auto : X.file); klas("gemeld", gemeld); } klas("filepil", gemeld || op > HERZIEN - 30 && op <= HERZIEN);
    tekst(".rs-kmu", String(t >= RIJ ? 0 : Math.round(kmu(op)))); tekst(".rs-max", op < AF + 60 ? "100" : "50");
    var rest = Math.max(0, EIND - op); tekst(".rs-tijd", er ? X.klaar : "18:" + (n > .5 ? "24" : "28")); tekst(".rs-rest", er ? X.rest : (n > .5 ? Math.max(1, Math.round(rest / 110)) : Math.max(1, Math.round(rest / 110)) + 4) + " " + X.min + ", " + (rest / 100).toFixed(1).replace(".", X.dec) + " km");
  }

  // ---- afspelen, alleen als het in beeld is
  var knop = document.getElementById("ritknop"), t0 = 0, stand = 0, loopt = false, zicht = false, pauze = false, fr;
  function maat() { var r = doos.getBoundingClientRect(); D = Math.min(2, devicePixelRatio || 1); B = r.width; H = r.height; doek.width = B * D; doek.height = H * D; c.setTransform(D, 0, 0, D, 0, 0); if (!loopt && B) beeld(stand); }
  function lus(nu) { if (!t0) t0 = nu - stand; stand = nu - t0; if (stand > TOTAAL) { stand = 0; t0 = nu; } beeld(stand); fr = requestAnimationFrame(lus); }
  function ga() { var wil = zicht && !pauze && !document.hidden; if (wil === loopt) return; loopt = wil; cancelAnimationFrame(fr); t0 = 0; if (wil) fr = requestAnimationFrame(lus); }
  function zetPauze(p) { pauze = p; knop.setAttribute("aria-label", p ? X.speel : X.pauze); knop.classList.toggle("speel", p); ga(); }
  stand = 2000; zetPauze(rustig.matches); if (!rustig.matches) stand = 0;
  knop.addEventListener("click", function () { zetPauze(!pauze); });
  if ("ResizeObserver" in window) new ResizeObserver(maat).observe(doos); else addEventListener("resize", maat); maat();
  if ("IntersectionObserver" in window) new IntersectionObserver(function (es) { zicht = es[es.length - 1].isIntersecting; ga(); }, { threshold: .2 }).observe(doos); else { zicht = true; ga(); }
  document.addEventListener("visibilitychange", ga); rustig.addEventListener && rustig.addEventListener("change", function () { zetPauze(rustig.matches); });
  doos.toon = function (t) { zetPauze(true); stand = t; beeld(t); };
  doos.duur = TOTAAL;
})();
