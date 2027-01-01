/*
 * © 2026 PixelForges. Alle rechten voorbehouden.
 * Deze code (geheel of gedeeltelijk) is eigendom van PixelForges en mag niet
 * worden gekopieerd, hergebruikt, aangepast of verspreid zonder voorafgaande
 * schriftelijke toestemming.
 * Toestemming aanvragen: https://pixelforges.nl (contactformulier) of hallo@pixelforges.nl
 *
 * © 2026 PixelForges. All rights reserved.
 * This code (in whole or in part) is the property of PixelForges and may not be
 * copied, reused, modified or distributed without prior written permission.
 * Request permission: https://pixelforges.nl (contact form) or hallo@pixelforges.nl
 */
// Routevrij-beheer (routevrij.lrvdlinden.app/beheer). Deze map heeft geen eigen server of database: de navigatie, meldingen en bronnen komen
// van laadvrij.lrvdlinden.app (Routevrij deelt die server), de cijfers van de App Store van stats.lrvdlinden.app. Eén inlog voor allebei.
// Geen cijfers over bezoekers of gebruikers: geen toestellen, routes, codes of internetadressen in beeld.
import { kaart } from "./kaart.js?v=1";
const LOKAAL = /^(localhost|127\.)/.test(location.hostname) ? new URLSearchParams(location.search) : new URLSearchParams();
const LAAD = LOKAAL.get("laad") || "https://laadvrij.lrvdlinden.app/beheer/api", STATS = LOKAAL.get("stats") || "https://stats.lrvdlinden.app/api", APP = "routevrij", SITE = "routevrij.lrvdlinden.app";
const EN = !/^nl\b/i.test(navigator.language || "nl");

// Teksten: Nederlands is de sleutel, Engels als het apparaat niet Nederlands is.
const T_EN = {
  "Beheer van Routevrij": "Routevrij admin", "Gebruikersnaam": "Username", "Wachtwoord": "Password", "Inloggen": "Sign in", "Routevrij-beheer": "Routevrij admin", "Uitloggen": "Sign out",
  "Vernieuwen": "Refresh", "Downloads (App Store)": "Downloads (App Store)", "Downloads per dag": "Downloads per day", "Live in de App Store": "Live in the App Store",
  "Huidige Android-versie": "Current Android version", "Per versie": "Per version", "Versie": "Version", "Downloads": "Downloads", "Updates": "Updates", "Opnieuw gedownload": "Redownloads",
  "Landen": "Countries", "Land": "Country", "Bron": "Source", "Pagina": "Page", "Taal": "Language", "Platform": "Platform", "Meldingen": "Notifications", "Soort": "Kind", "Server": "Server",
  "Nooit": "Never", "nog niet": "not yet", "Nu ophalen": "Fetch now", "Opgeslagen": "Saved", "Verstuurd": "Sent", "Klaar": "Done", "Geen gegevens in deze periode.": "No data in this period.",
  "Laatste dag uit App Store Connect": "Last day from App Store Connect", "Tijd": "Time", "TestFlight-feedback": "TestFlight feedback", "Reviews": "Reviews", "TestFlight": "TestFlight",
  "Weekoverzicht": "Weekly summary", "Open feedback": "Open feedback", "Reviews zonder antwoord": "Unanswered reviews", "Afgehandeld": "Handled", "Crashlog": "Crash log", "Antwoorden": "Reply",
  "Antwoord": "Response", "Verwijderen": "Delete", "Sterren per land": "Ratings per country", "Gemiddeld": "Average", "Aantal": "Count", "Testers": "Testers", "Groepen": "Groups",
  "Verloopt": "Expires", "Openbare link": "Public link", "Paginaweergaven": "Page views", "Weergaven per dag": "Views per day", "Verwijzers": "Referrers", "Exporteren (CSV)": "Export (CSV)",
  "Deze week": "This week", "Vorige week": "Previous week", "Eerdere weken": "Earlier weeks", "Alles": "All", "Bronnen": "Sources", "Navigatie": "Navigation", "Schakelaars": "Switches",
  "Daglimieten": "Daily limits", "Goed": "OK", "Traag": "Slow", "Storing": "Failing", "Niet gebruikt": "Not used", "Reactietijd": "Response time", "Laatst gebruikt": "Last used",
  "Vandaag goed": "OK today", "Vandaag fout": "Errors today", "Laatste fout": "Last error", "Routes": "Routes", "Mislukte vragen": "Failed requests", "Routes per dag": "Routes per day",
  "Mislukte vragen per dag": "Failed requests per day", "Wat ging er mis": "What went wrong", "Vandaag": "Today", "7 dagen": "7 days", "Kaart": "Map", "Melding": "Report", "Melder": "Reporter",
  "Ja": "Yes", "Nee": "No", "Wanneer": "When", "Melders": "Reporters", "Gewist": "Deleted", "Geblokkeerd": "Blocked", "Sinds": "Since", "Tot": "Until", "Wissen": "Delete", "Blokkeren": "Block",
  "Deblokkeren": "Unblock", "Zichtbaar": "Shown", "Verlopen": "Expired", "Alles wissen": "Delete all", "Geen verbinding": "No connection", "Duurde te lang": "Took too long",
  "Onleesbaar antwoord": "Unreadable response", "Routes vandaag": "Routes today", "Meldingen op de weg": "Reports on the road",
  "Eerste downloads uit App Store Connect": "First-time downloads from App Store Connect", "Week": "Week", "Cijfers": "Figures", "Android-app gedownload": "Android app downloaded",
  "Android-downloads": "Android downloads", "Android-downloads per dag": "Android downloads per day",
};
const t = (s) => (EN && T_EN[s]) || s;
document.querySelectorAll("[data-t]").forEach((el) => (el.textContent = t(el.textContent.trim())));
document.querySelectorAll("[data-ph]").forEach((el) => (el.placeholder = t(el.dataset.ph)));
if (EN) document.documentElement.lang = "en";

const PF = {
  ios: ["iPhone", "#5B2CC9"], ipados: ["iPad", "#F59E0B"], macos: ["Mac", "#3B82F6"], watchos: ["Apple Watch", "#16A34A"],
  android: ["Android", "#14B8A6"], other: [EN ? "Other" : "Overig", "#9CA3AF"],
};
const APPLE = ["ios", "ipados", "watchos", "other"];

const $ = (id) => document.getElementById(id);
const esc = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
const nf = new Intl.NumberFormat(EN ? "en-GB" : "nl-NL");
const num = (n) => nf.format(n || 0);
const store = {
  get: (k) => { try { return localStorage.getItem(k); } catch { return null; } },
  set: (k, v) => { try { v == null ? localStorage.removeItem(k) : localStorage.setItem(k, v); } catch {} },
};
let token = store.get("rvbeheer.token"), statsToken = store.get("rvbeheer.stats");
let cache = {};

function toast(text) {
  const el = $("toast"); el.textContent = text; el.hidden = false;
  clearTimeout(toast.timer); toast.timer = setTimeout(() => (el.hidden = true), 2600);
}
async function vraag(basis, sleutel, method, path, body) {
  let res;
  try {
    res = await fetch(basis + path, {
      method, credentials: "omit", referrerPolicy: "no-referrer",
      headers: { ...(sleutel ? { authorization: `Bearer ${sleutel}` } : {}), ...(body !== undefined ? { "content-type": "application/json" } : {}) },
      body: body !== undefined ? JSON.stringify(body) : undefined,
    });
  } catch { throw Object.assign(new Error(`${new URL(basis).hostname} ${EN ? "cannot be reached" : "is niet te bereiken"}`), { status: 0 }); }
  let data = null;
  try { data = await res.json(); } catch {}
  if (!res.ok) throw Object.assign(new Error(data?.error || `HTTP ${res.status}`), { status: res.status });
  return data;
}
/** Navigatie, meldingen, bronnen en schakelaars: de server van Laadvrij, die Routevrij ook gebruikt. */
async function api(method, path, body) {
  try { return await vraag(LAAD, token, method, path, body); }
  catch (e) { if (e.status === 401 && path !== "/beheer/login") logout(); throw e; }
}
/** App Store Connect, reviews, TestFlight en weekoverzicht: stats.lrvdlinden.app, altijd alleen voor Routevrij. */
async function stats(method, path, body) {
  if (!statsToken) throw new Error(EN ? "Sign out and in again to load the App Store data." : "Log uit en weer in om de gegevens van de App Store te laden.");
  try { return await vraag(STATS, statsToken, method, path + (path.includes("?") ? "&" : "?") + "app=" + APP, body); }
  catch (e) {
    if (e.status === 401) { statsToken = null; store.set("rvbeheer.stats", null); return stats(); }
    if (/onbekende app/i.test(e.message)) throw new Error(EN ? "Routevrij is not on stats.lrvdlinden.app yet." : "Routevrij staat nog niet op stats.lrvdlinden.app. Zet daar eerst het nieuwe apps.php neer.");
    throw e;
  }
}
const when = (sec) => {
  if (!sec) return t("Nooit");
  const s = Math.round(Date.now() / 1000 - sec);
  if (s < 60) return EN ? "just now" : "zojuist";
  if (s < 3600) return `${Math.floor(s / 60)} min ${EN ? "ago" : "geleden"}`;
  if (s < 86400) return `${Math.floor(s / 3600)} ${EN ? "h ago" : "uur geleden"}`;
  const d = Math.floor(s / 86400);
  return EN ? `${d} day${d === 1 ? "" : "s"} ago` : `${d} ${d === 1 ? "dag" : "dagen"} geleden`;
};
const dayLabel = (d) => new Date(d + "T12:00:00").toLocaleDateString(EN ? "en-GB" : "nl-NL", { day: "numeric", month: "short" });

// ------------------------------------------------------------------ grafieken (SVG, geen externe bibliotheken)

/** Gestapelde staven per dag. series: [{key,label,color}] */
function barChart(rows, series, { height = 200 } = {}) {
  const W = 760, H = height, pad = { l: 34, r: 6, t: 8, b: 22 };
  const tot = rows.map((r) => series.reduce((s, x) => s + (r[x.key] || 0), 0));
  const max = Math.max(1, ...tot);
  const step = niceStep(max);
  const top = Math.ceil(max / step) * step;
  const bw = (W - pad.l - pad.r) / rows.length;
  const y = (v) => pad.t + (H - pad.t - pad.b) * (1 - v / top);
  let g = "";
  for (let v = 0; v <= top; v += step) g += `<line class="grid-line" x1="${pad.l}" x2="${W - pad.r}" y1="${y(v)}" y2="${y(v)}"/><text class="axis" x="${pad.l - 6}" y="${y(v) + 3}" text-anchor="end">${num(v)}</text>`;
  const every = Math.ceil(rows.length / 8);
  rows.forEach((r, i) => {
    let acc = 0;
    const x = pad.l + i * bw + Math.max(0.5, bw * 0.12);
    const w = Math.max(1, bw * 0.76);
    const tip = `${dayLabel(r.day)}: ` + series.map((s) => `${s.label} ${num(r[s.key] || 0)}`).join(", ");
    series.forEach((s) => {
      const v = r[s.key] || 0;
      if (!v) return;
      g += `<rect x="${x}" y="${y(acc + v)}" width="${w}" height="${Math.max(0, y(acc) - y(acc + v))}" fill="${s.color}" rx="1.5"><title>${esc(tip)}</title></rect>`;
      acc += v;
    });
    if (i % every === 0) g += `<text class="axis" x="${x + w / 2}" y="${H - 6}" text-anchor="middle">${esc(dayLabel(r.day))}</text>`;
  });
  const legend = series.map((s) => `<span><i style="background:${s.color}"></i>${esc(s.label)}</span>`).join("");
  const empty = tot.every((v) => !v) ? `<p class="muted">${t("Geen gegevens in deze periode.")}</p>` : "";
  return `<div class="chart">${empty}<svg viewBox="0 0 ${W} ${H}" role="img">${g}</svg><div class="legend">${legend}</div></div>`;
}
function niceStep(max) {
  const raw = max / 4, p = Math.pow(10, Math.floor(Math.log10(raw)));
  return Math.max(1, [1, 2, 5, 10].map((m) => m * p).find((s) => s >= raw));
}
const tile = (label, value, note = "", color) =>
  `<div class="card tile"><div class="label">${color ? `<span class="dot" style="background:${color}"></span>` : ""}${esc(t(label))}</div><div class="value">${num(value)}</div><div class="note">${note}</div></div>`;
const table = (head, rows) => `<table><thead><tr>${head.map((h) => `<th class="${h[1] || ""}">${esc(t(h[0]))}</th>`).join("")}</tr></thead><tbody>${rows.join("") || `<tr><td colspan="${head.length}" class="muted">${t("Geen gegevens in deze periode.")}</td></tr>`}</tbody></table>`;
const barCell = (v, max) => `<div class="bar-cell"><span style="width:${Math.round((v / Math.max(1, max)) * 120)}px"></span>${num(v)}</div>`;


const ratingNote = (r) => (r && r.length ? r.filter((x) => x.count).map((x) => `${x.country} ★${x.average.toFixed(1)}`).join(" · ") : "") || "–";
const fmtDate = (sec) => (sec ? new Date(sec * 1000).toLocaleString(EN ? "en-GB" : "nl-NL", { day: "numeric", month: "short", year: "numeric", hour: "2-digit", minute: "2-digit" }) : "–");

// ------------------------------------------------------------------ login en routing

function showLogin() { $("login").hidden = false; $("app").hidden = true; $("user").focus(); }
function showApp() { $("login").hidden = true; $("app").hidden = false; $("whoami").textContent = store.get("rvbeheer.user") || ""; route(); }
function logout() { token = statsToken = null; cache = {}; store.set("rvbeheer.token", null); store.set("rvbeheer.stats", null); $("view").replaceChildren(); showLogin(); }
$("loginForm").addEventListener("submit", async (e) => {
  e.preventDefault();
  $("loginBtn").disabled = true; $("loginError").hidden = true;
  try {
    const wie = { user: $("user").value.trim(), password: $("password").value };
    const r = await api("POST", "/beheer/login", wie);
    token = r.token; store.set("rvbeheer.token", r.token); store.set("rvbeheer.user", r.user);
    statsToken = (await vraag(STATS, null, "POST", "/beheer/login", wie).catch(() => null))?.token || null; store.set("rvbeheer.stats", statsToken);
    $("password").value = ""; showApp();
  } catch (err) { $("loginError").textContent = err.message; $("loginError").hidden = false; }
  finally { $("loginBtn").disabled = false; }
});
$("logout").addEventListener("click", logout);
$("refresh").addEventListener("click", () => { cache = {}; route(); });
$("range").value = store.get("rvbeheer.days") || "30";
for (const o of $("range").options) o.textContent = `${o.value} ${EN ? "days" : "dagen"}`;
$("range").addEventListener("change", () => { store.set("rvbeheer.days", $("range").value); cache = {}; route(); });
window.addEventListener("hashchange", route);

const VIEWS = { dashboard: viewDashboard, navigatie: viewNavigatie, bronnen: viewBronnen, website: viewWebsite, apple: viewApple, android: viewAndroid, feedback: viewFeedback, reviews: viewReviews, testflight: viewTestflight, report: viewReport, status: viewStatus };
async function route() {
  const name = (location.hash.slice(1) || "dashboard").split("?")[0];
  const view = VIEWS[name] ? name : "dashboard";
  document.querySelectorAll("#nav a").forEach((a) => a.classList.toggle("on", a.dataset.view === view));
  if (matchMedia("(max-width: 820px)").matches) { const a = document.querySelector("#nav a.on"), s = document.querySelector(".side"); s.scrollLeft = a.offsetLeft - (s.clientWidth - a.offsetWidth) / 2; }
  $("title").textContent = document.querySelector(`#nav a[data-view="${view}"]`).textContent;
  $("error").hidden = true; document.body.dataset.view = view;
  if (view !== route.was) { route.was = view; $("view").innerHTML = `<p class="muted">${EN ? "Loading" : "Bezig met laden"}</p>`; }
  try { await VIEWS[view](); $("updated").textContent = new Date().toLocaleTimeString(EN ? "en-GB" : "nl-NL", { hour: "2-digit", minute: "2-digit" }); }
  catch (err) { if (!token) return; $("view").replaceChildren(); $("error").textContent = err.message; $("error").hidden = false; }
}
async function overview() {
  const days = $("range").value;
  if (!cache.overview || cache.days !== days) { cache.overview = await stats("GET", `/beheer/overview?days=${days}`); cache.days = days; }
  return cache.overview;
}

// ------------------------------------------------------------------ dashboard

async function viewDashboard() {
  const [o, bron, navi, android] = await Promise.all([overview().catch((e) => ({ mis: e.message })), api("GET", "/beheer/bronnen").catch(() => null), api("GET", `/beheer/navigatie?dagen=${$("range").value}`), androidNu()]);
  if (!hier("dashboard")) return;
  const d = routesPerDag(navi), nu = d.at(-1)?.routes || 0, som = d.reduce((a, x) => a + x.routes, 0), zicht = navi.meldingen.filter((x) => x.actief).length, ok = !o.mis;
  const live = (pf) => (ok && o.live[pf]?.live?.version ? `${o.live[pf].live.version} (${o.live[pf].live.build ?? "?"})` : t("nog niet"));
  $("view").innerHTML = `
    ${bronAlarm(bron)}
    ${ok ? "" : `<div class="banner">App Store: ${esc(o.mis)}</div>`}
    <div class="grid">
      ${tile("Routes vandaag", nu, `${num(som)} ${EN ? "in" : "in"} ${d.length} ${EN ? "days" : "dagen"}`, "var(--s1)")}
      ${tile("Meldingen op de weg", zicht, `<a href="#navigatie">${EN ? "visible now" : "nu zichtbaar"}</a>`, "var(--s2)")}
      ${ok ? tile("Downloads (App Store)", o.totals.appleDownloads, `${num(o.totals.appleUpdates)} ${t("Updates").toLowerCase()}`) + tile("Paginaweergaven", o.website.views, `<a href="#website">${esc(SITE)}</a>`) + tile("Open feedback", o.counts.openFeedback, `<a href="#feedback">TestFlight</a>`) + tile("Reviews zonder antwoord", o.counts.unansweredReviews, ratingNote(o.counts.ratings)) : ""}
    </div>
    <div class="card"><h2>${t("Routes per dag")}<small>${samenNoot(navi)}</small></h2>${barChart(d, [{ key: "routes", label: t("Routes"), color: "var(--s1)" }], { height: 170 })}</div>
    ${ok ? `<div class="card"><h2>${t("Downloads per dag")}<small>${t("Eerste downloads uit App Store Connect")}</small></h2>${barChart(o.perDay, APPLE.map((k) => ({ key: k, label: PF[k][0], color: PF[k][1] })), { height: 170 })}</div>` : ""}
    <div class="cols">
      <div class="card"><h2>${t("Live in de App Store")}</h2><dl class="kv"><dt>iPhone / iPad</dt><dd>${esc(live("ios"))}</dd></dl></div>
      <div class="card"><h2>${t("Huidige Android-versie")}</h2><dl class="kv"><dt>${t("Versie")}</dt><dd>${android ? `${esc(android.versionName)} (${num(android.versionCode)})` : t("nog niet")}</dd></dl></div>
    </div>`;
}
/** Alleen aantallen routes per dag. Telt de server Routevrij apart, dan die; anders Routevrij en Laadvrij samen. */
const apart = (b) => Array.isArray(b.routevrij);
const routesPerDag = (b) => (apart(b) ? b.routevrij : b.dagen).map((x) => ({ day: x.dag, routes: x.routes || 0 }));
const samenNoot = (b) => (apart(b) ? (EN ? "Routevrij only" : "Alleen Routevrij") : EN ? "Routevrij and Laadvrij together" : "Routevrij en Laadvrij samen");

// ------------------------------------------------------------------ cijfers van de website: dagtotalen, zonder te weten wie er keek

async function viewWebsite() {
  const [o, navi] = await Promise.all([overview(), api("GET", `/beheer/navigatie?dagen=${$("range").value}`).catch(() => null)]); if (!hier("website")) return;
  const w = o.website, rd = navi ? routesPerDag(navi) : [];
  const max = Math.max(1, ...w.pages.map((p) => p.views)), maxR = Math.max(1, ...w.referrers.map((p) => p.views)), TAAL = { nl: "Nederlands", de: "Deutsch", fr: "Français", en: "English", other: PF.other[0] };
  const android = o.clicks.perPlatform?.android || 0, maxL = Math.max(1, ...w.languages.map((l) => l.views)), dev = w.devices || [], maxD = Math.max(1, ...dev.map((d) => d.views));
  $("view").innerHTML = `
    <div class="grid">${tile("Paginaweergaven", w.views, SITE, "var(--s1)")}${tile("Android-app gedownload", android, EN ? "clicks on the download button" : "klikken op de downloadknop", "var(--s2)")}${tile("Downloads (App Store)", o.totals.appleDownloads, `<a href="#apple">${EN ? "details" : "per versie en land"}</a>`)}${navi ? tile("Routes", rd.reduce((a, x) => a + x.routes, 0), samenNoot(navi)) : ""}</div>
    <div class="card"><h2>${t("Weergaven per dag")}</h2>${barChart(w.perDay, [{ key: "views", label: t("Paginaweergaven"), color: "var(--s1)" }])}</div>
    <div class="card"><h2>${t("Android-downloads per dag")}</h2>${barChart(o.perDay, [{ key: "androidClicks", label: "Android", color: "var(--s2)" }], { height: 140 })}</div>
    <div class="card"><h2>${t("Downloads per dag")}<small>App Store Connect</small></h2>${barChart(o.perDay, APPLE.map((k) => ({ key: k, label: PF[k][0], color: PF[k][1] })), { height: 140 })}</div>
    ${navi ? `<div class="card"><h2>${t("Routes per dag")}<small>${samenNoot(navi)}</small></h2>${barChart(rd, [{ key: "routes", label: t("Routes"), color: "var(--s1)" }], { height: 140 })}</div>` : ""}
    <div class="cols boven">
      <div class="card"><h2>${t("Pagina")}</h2>${table([["Pagina"], ["Paginaweergaven", "num"], ["Downloads", "num"]], w.pages.map((p) => `<tr><td><code>${esc(p.page)}</code></td><td class="num">${barCell(p.views, max)}</td><td class="num">${num(p.clicks)}</td></tr>`))}</div>
      <div><div class="card"><h2>${t("Verwijzers")}</h2>${table([["Bron"], ["Paginaweergaven", "num"]], w.referrers.map((x) => `<tr><td>${esc(x.ref || (EN ? "Direct or unknown" : "Direct of onbekend"))}</td><td class="num">${barCell(x.views, maxR)}</td></tr>`))}</div>
      <div class="card"><h2>${t("Taal")}</h2>${table([["Taal"], ["Paginaweergaven", "num"]], w.languages.map((l) => `<tr><td>${esc(TAAL[l.lang] || l.lang)}</td><td class="num">${barCell(l.views, maxL)}</td></tr>`))}</div>
      <div class="card"><h2>${EN ? "Type of device" : "Soort toestel"}</h2>${table([[EN ? "Device" : "Toestel"], ["Paginaweergaven", "num"]], dev.map((d) => `<tr><td>${esc(d.device === "Overig" && EN ? "Other" : d.device)}</td><td class="num">${barCell(d.views, maxD)}</td></tr>`))}<p class="muted noot klein">${EN ? "An iPad often reports itself as a Mac. Separate daily total, not linked to a page or source." : "Een iPad meldt zich vaak als Mac. Los dagtotaal, niet gekoppeld aan een pagina of bron."}</p></div></div>
    </div>
    <p class="muted noot">${EN ? "Totals per day, without cookies, IP addresses or visitors. Browsers that ask not to be tracked are not counted. Deleted after 13 months." : "Totalen per dag, zonder cookies, internetadressen of bezoekers. Browsers die vragen om niet gevolgd te worden tellen niet mee. Na 13 maanden gewist."}</p>`;
}

// ------------------------------------------------------------------ App Store

async function viewApple() {
  const o = await overview();
  const maxV = Math.max(1, ...o.appleVersions.map((v) => v.downloads + v.updates));
  const maxC = Math.max(1, ...o.countries.map((c) => c.downloads));
  $("view").innerHTML = `
    <div class="grid">
      ${tile("Downloads", o.totals.appleDownloads, "App Store Connect")}
      ${tile("Updates", o.totals.appleUpdates)}
      ${tile("Opnieuw gedownload", o.totals.appleRedownloads)}
    </div>
    <div class="card"><h2>${t("Downloads per dag")}<small>${t("Laatste dag uit App Store Connect")}: ${esc(o.status.salesLastDay || t("nog niet"))}</small></h2>
      ${barChart(o.perDay, APPLE.map((k) => ({ key: k, label: PF[k][0], color: PF[k][1] })))}
    </div>
    <div class="card"><h2>${t("Updates")}</h2>${barChart(o.perDay, [{ key: "updates", label: t("Updates"), color: "#8B5CF6" }], { height: 140 })}</div>
    <div class="cols">
      <div class="card"><h2>${t("Per versie")}</h2>${table([["Versie"], ["Downloads", "num"], ["Updates", "num"]],
        o.appleVersions.map((v) => `<tr><td>${esc(v.version)}</td><td class="num">${barCell(v.downloads, maxV)}</td><td class="num">${num(v.updates)}</td></tr>`))}</div>
      <div class="card"><h2>${t("Landen")}</h2>${table([["Land"], ["Downloads", "num"]],
        o.countries.map((c) => `<tr><td>${esc(c.country)}</td><td class="num">${barCell(c.downloads, maxC)}</td></tr>`))}</div>
    </div>`;
}



// ------------------------------------------------------------------ bronnen en schakelaars

const STAND = { goed: ["✓", "Goed", "on"], traag: ["!", "Traag", "warn"], fout: ["✕", "Storing", "stuk"], onbekend: ["–", "Niet gebruikt", ""] };
const BRONNEN = ["routes", "ndw-verkeer", "vlaanderen", "autobahn", "photon", "overpass", "parkeren"];   // de rest van de server is voor laadpalen
const BRON_EN = { vlaanderen: "Verkeerscentrum (Flanders)", photon: "Addresses abroad (Photon)", "ndw-verkeer": "NDW traffic", autobahn: "Autobahn traffic (Germany)", routes: "Routes (Valhalla)", overpass: "Search abroad (Overpass)", parkeren: "Parking garages (RDW)" };
const GRENS_EN = { routes: "Routes today", langs: "Searches abroad" };
const SCHAKEL_EN = { flits: ["Speed cameras and average speed checks", "Off: no cameras, average speed checks or reported speed checks in the app."], melden: ["Reports from drivers", "Off: reporting and voting is not possible and existing reports are hidden."],
  verkeer: ["Live traffic", "Off: no jams, closures, bridges and matrix signs, and routes ignore them. Reports from drivers have their own switch."], parkeren: ["Parking garages", "Off: the app finds no garages at the destination."], langs: ["Search along the route", "Off: coffee, toilets, food and supermarkets return nothing on Android. The iPhone searches through Apple."] };
const naamVan = (x, en) => (EN && en[x.id]) || x.naam || x.id;
const stand = (s) => { const [i, n, k] = STAND[s] || STAND.onbekend; return `<span class="pill ${k}"><span aria-hidden="true">${i}</span> ${esc(t(n))}</span>`; };
const foutTekst = (s) => (s || "").split(", ").map((x) => t(x)).join(", ");
const duur = (ms) => (!ms ? "–" : ms < 1000 ? `${num(ms)} ms` : `${nf.format(Math.round(ms / 100) / 10)} s`);
const hier = (naam) => (location.hash.slice(1) || "dashboard").split("?")[0] === naam;   // intussen naar een ander scherm? Dan niet meer tekenen
const scrol = (h) => `<div class="scroll">${h}</div>`;
/** Tabel die op een telefoon onder elkaar komt te staan: elk vakje krijgt dan zijn kop ervoor, en de knoppen blijven in beeld. */
const stapel = (kop, rijen) => { const d = document.createElement("div"); d.className = "scroll stapel"; d.innerHTML = table(kop, rijen); d.querySelectorAll("tbody tr").forEach((r) => [...r.children].forEach((c, i) => { if (i && kop[i]?.[0]) c.dataset.l = t(kop[i][0]); })); return d.outerHTML; };
function meter(g) {
  const deel = Math.min(100, Math.round((g.nu / Math.max(1, g.max)) * 100));
  return `<div class="adopt"><div class="adopt-head"><b>${esc(naamVan(g, GRENS_EN))}</b><span>${num(g.nu)} ${EN ? "of" : "van"} ${num(g.max)} <span class="muted">${deel}%</span></span></div>
    <div class="adopt-bar" role="meter" aria-valuemin="0" aria-valuemax="${+g.max}" aria-valuenow="${+g.nu}" aria-label="${esc(naamVan(g, GRENS_EN))}"><span class="${deel >= 100 ? "vol" : deel >= 80 ? "bijna" : ""}" style="width:${deel}%"></span></div></div>`;
}
/** Regel op het dashboard, alleen als er iets op rood staat of een daglimiet op is. */
function bronAlarm(b) {
  if (!b) return "";
  const l = b.bronnen.filter((x) => BRONNEN.includes(x.id) && x.status === "fout").map((x) => `${naamVan(x, BRON_EN)}: ${foutTekst(x.fout) || t("Storing").toLowerCase()}`).concat(b.grenzen.filter((g) => g.id !== "planner" && g.nu >= g.max).map((g) => `${naamVan(g, GRENS_EN)}: ${EN ? "limit reached" : "op voor vandaag"}`));
  return l.length ? `<a class="banner stuk" href="#bronnen"><b>${EN ? "Something is failing" : "Er is een storing"}</b> ${esc(l.join(" · "))}</a>` : "";
}
async function viewBronnen() {
  const [b, s] = await Promise.all([api("GET", "/beheer/bronnen"), api("GET", "/beheer/schakelaars")]);
  if (!hier("bronnen")) return;
  const orde = { fout: 0, traag: 1, goed: 2, onbekend: 3 }, l = b.bronnen.filter((x) => BRONNEN.includes(x.id)).sort((x, y) => (orde[x.status] ?? 3) - (orde[y.status] ?? 3)), stuk = l.filter((x) => x.status === "fout").length;
  $("view").innerHTML = `
    <div class="banner">${EN ? "Routevrij and Laadvrij share this server. What you switch here also applies to Laadvrij." : "Routevrij en Laadvrij delen deze server. Wat je hier omzet, geldt ook voor Laadvrij."}</div>
    <div class="card"><h2>${t("Bronnen")}<small>${stuk ? (EN ? `${stuk} failing` : `${stuk} met storing`) : EN ? "No failures" : "Geen storingen"}</small></h2>
      ${stapel([["Bron"], ["Status"], ["Reactietijd", "num"], ["Laatst gebruikt"], ["Vandaag goed", "num"], ["Vandaag fout", "num"], ["Laatste fout"]], l.map((x) => `<tr><td><b>${esc(naamVan(x, BRON_EN))}</b></td><td>${stand(x.status)}</td><td class="num">${duur(x.ms)}</td><td>${when(x.gezien)}</td>
        <td class="num">${num(x.vandaag?.goed)}</td><td class="num">${num(x.vandaag?.fout)}</td><td>${x.fout ? `${esc(foutTekst(x.fout))} <span class="muted">${when(x.foutAt)}</span>` : "–"}</td></tr>`))}
      <p class="muted" style="margin-bottom:0">${EN ? "Measured from real requests; we never send test requests. Failing = 3 errors in a row. Not used = no request today." : "Gemeten met echte vragen, we doen zelf geen proefvragen. Storing = 3 fouten op rij. Niet gebruikt = vandaag nog geen vraag."}</p></div>
    <div class="cols">
      <div class="card"><h2>${t("Daglimieten")}</h2>${b.grenzen.filter((g) => g.id !== "planner").map(meter).join("")}</div>
      <div class="card"><h2>${t("Meldingen")}</h2><label class="schakel"><input type="checkbox" role="switch" id="waarsch" ${b.waarschuwen ? "checked" : ""}><span><b>${EN ? "Notify me about failures" : "Melding bij storingen"}</b>
        <span class="muted">${EN ? "In LRbeheer: when a source fails for 10 minutes, or routes reach 80% and 100%. One when it works again. At most 6 a day, also for the charge points of Laadvrij." : "In LRbeheer: als een bron 10 minuten stuk is, of de routes op 80% en 100% zitten. En één als het weer werkt. Hooguit 6 per dag, ook voor de laadpalen van Laadvrij."}</span></span></label></div>
    </div>
    <div class="card"><h2>${t("Schakelaars")}<small>${EN ? "Applies at once to Routevrij and Laadvrij, no update needed" : "Geldt meteen voor Routevrij én Laadvrij, zonder update"}</small></h2>
      ${s.schakelaars.map((x) => { const [n, u] = (EN && SCHAKEL_EN[x.id]) || [x.naam, x.uitleg]; return `<label class="schakel"><input type="checkbox" role="switch" data-schakel="${esc(x.id)}" data-naam="${esc(n)}" ${x.aan ? "checked" : ""}><span><b>${esc(n)}</b> ${x.aan ? "" : `<span class="pill stuk">${EN ? "Off" : "Uit"}</span>`}
        <span class="muted">${esc(u)}${x.at ? ` ${EN ? "Changed" : "Gewijzigd"} ${esc(when(x.at))}.` : ""}</span></span></label>`; }).join("")}</div>`;
  $("waarsch").addEventListener("change", async (e) => { const aan = e.target.checked; try { await api("POST", "/beheer/bronnen", { waarschuwen: aan }); toast(t("Opgeslagen")); } catch (err) { e.target.checked = !aan; toast(err.message); } });
  $("view").querySelectorAll("[data-schakel]").forEach((k) => k.addEventListener("change", async () => {
    const aan = k.checked, naam = k.dataset.naam;
    if (!aan && !confirm(EN ? `Turn off "${naam}" for everyone, in Routevrij and Laadvrij?` : `"${naam}" uitzetten voor iedereen, in Routevrij en Laadvrij?`)) { k.checked = true; return; }
    k.disabled = true; try { await api("POST", "/beheer/schakelaars", { id: k.dataset.schakel, aan }); toast(t("Opgeslagen")); viewBronnen(); } catch (err) { k.checked = !aan; k.disabled = false; toast(err.message); }
  }));
}

// ------------------------------------------------------------------ navigatie: dagtotalen, meldingen op de kaart, melders

const WEGSOORT = { flitser: ["Snelheidscontrole", "Speed check"], file: ["File", "Traffic jam"], ongeval: ["Ongeval", "Accident"], pech: ["Stilstaand voertuig", "Stopped vehicle"], obstakel: ["Voorwerp op de weg", "Object on road"], zicht: ["Slecht zicht", "Poor visibility"], glad: ["Gladde weg", "Slippery road"] };
const FOUT_EN = { "geen route": "no route found", "routeserver reageert niet": "route server not responding", "daglimiet bereikt": "daily limit reached", "fout in onze server": "error on our server", "zoeken langs de route mislukt": "search along the route failed", "antwoord mislukt": "request failed" };
const wegNaam = (s) => (WEGSOORT[s] || [s, s])[EN ? 1 : 0];
const maps = (x) => `https://www.openstreetmap.org/?mlat=${+x.lat}&mlon=${+x.lon}#map=16/${+x.lat}/${+x.lon}`;
const OSM = EN ? "On the map" : "Op de kaart";
async function viewNavigatie() {
  const dagen = $("range").value, pad = `/beheer/navigatie?dagen=${dagen}`, b = await api("GET", pad);
  if (hier("navigatie")) tekenNavigatie(b, pad);
}
const GEMELD = EN ? "Reports" : "Meldingen";   // onderweg gemeld, dus geen pushmeldingen
function tekenNavigatie(b, pad, kies = null) {
  const d = routesPerDag(b), nu = b.dagen.at(-1) || {}, somR = d.reduce((a, x) => a + x.routes, 0), alle = b.dagen.reduce((a, x) => a + x.routes, 0), msGem = alle ? b.dagen.reduce((a, x) => a + x.ms * x.routes, 0) / alle : 0;
  // de server kent per melder een code die elke dag verandert; hier tonen we alleen een volgnummer
  const nr = new Map(); [...b.melders, ...b.meldingen, ...b.geblokkeerd].forEach((x) => x.melder && !nr.has(x.melder) && nr.set(x.melder, nr.size + 1));
  const wie = (c) => { if (!c) return EN ? "Earlier reporter" : "Eerdere melder"; if (!nr.has(c)) nr.set(c, nr.size + 1); return `${t("Melder")} ${nr.get(c)}`; }, code = (c, dicht) => (c ? `${wie(c)}${dicht ? ` <span class="pill stuk">${t("Geblokkeerd")}</span>` : ""}` : `<span class="muted">–</span>`);
  $("view").innerHTML = `
    <div class="grid">${tile("Routes vandaag", d.at(-1)?.routes, `${num(somR)} ${EN ? "in" : "in"} ${d.length} ${EN ? "days" : "dagen"}`)}
      <div class="card tile"><div class="label">${EN ? "Wait for a route" : "Wachten op een route"}</div><div class="value">${duur(nu.ms)}</div><div class="note">${EN ? "average today" : "gemiddeld vandaag"} · ${duur(Math.round(msGem))} ${EN ? "over the period" : "over de periode"}</div></div>
      ${tile("Mislukte vragen", nu.fouten, EN ? "today" : "vandaag")}${tile(GEMELD, b.meldingen.length, EN ? "last 24 hours" : "laatste 24 uur")}</div>
    <p class="muted noot">${EN ? "Reports are shared: drivers with Routevrij and Laadvrij see the same ones. Deleting and blocking applies to both." : "Meldingen zijn gedeeld: rijders met Routevrij en Laadvrij zien dezelfde. Wissen en blokkeren geldt dus voor allebei."}</p>
    <div class="card"><h2>${t("Kaart")}<small>${EN ? "Reports from drivers, last 24 hours" : "Meldingen van gebruikers, laatste 24 uur"}</small></h2>
      <div class="legend" style="margin:0 0 10px"><span><i class="stip aan"></i>${t("Zichtbaar")}</span><span><i class="stip uit"></i>${t("Verlopen")}</span><span><i class="stip blok"></i>${t("Geblokkeerd")}</span></div>
      <div id="kaart"></div><div id="gekozen" class="gekozen" aria-live="polite"></div></div>
    <div class="card"><h2>${GEMELD}<small>${num(b.meldingen.length)}</small></h2>
      ${b.meldingen.length ? stapel([["Melding"], ["Wanneer"], ["Ja", "num"], ["Nee", "num"], ["Status"], ["Melder"], [""]], b.meldingen.map((x) => `<tr data-rij="${esc(x.mid)}"><td><button type="button" class="link lees" data-toon="${esc(x.mid)}">${esc(wegNaam(x.soort))}</button></td><td>${when(x.at)}</td><td class="num">${num(x.bij)}</td><td class="num">${num(x.af)}</td>
        <td>${x.actief ? `<span class="pill on">${t("Zichtbaar")}</span>` : `<span class="muted">${t("Verlopen")}</span>`}</td><td>${code(x.melder, x.geblokkeerd)}</td><td class="acties"><a class="btn" href="${esc(maps(x))}" target="_blank" rel="noopener">${OSM}</a> <button class="btn" type="button" data-doe="wis" data-w="${esc(x.mid)}">${t("Wissen")}</button></td></tr>`)) : `<p class="muted">${EN ? "No reports in the last 24 hours." : "Geen meldingen in de laatste 24 uur."}</p>`}</div>
    <div class="card"><h2>${t("Melders")}<small>${EN ? "Only numbers, different every time. Gone after 24 hours" : "Alleen een volgnummer, elke keer anders. Na 24 uur weg"}</small></h2>
      ${b.melders.length ? stapel([["Melder"], [GEMELD, "num"], ["Nee", "num"], ["Gewist", "num"], [""]], b.melders.map((x) => `<tr><td>${code(x.melder, x.geblokkeerd)}</td><td class="num">${num(x.aantal)}</td><td class="num">${num(x.nee)}</td><td class="num">${num(x.gewist)}</td>
        <td class="acties"><button class="btn" type="button" data-doe="wisMelder" data-w="${esc(x.melder)}">${t("Alles wissen")}</button>${x.geblokkeerd ? "" : ` <button class="btn" type="button" data-doe="blokkeer" data-w="${esc(x.melder)}">${t("Blokkeren")}</button>`}</td></tr>`)) : `<p class="muted">${EN ? "No reporters in the last 24 hours." : "Geen melders in de laatste 24 uur."}</p>`}
      <p class="muted" style="margin-bottom:0">${EN ? "No = how often others said it was not there. Deleted = voted away or deleted here." : "Nee = zo vaak zeiden anderen dat het er niet was. Gewist = weggestemd of hier gewist."}</p></div>
    <div class="card"><h2>${t("Geblokkeerd")}<small>${EN ? "30 days, only reporting and voting" : "30 dagen, alleen melden en stemmen"}</small></h2>
      ${b.geblokkeerd.length ? stapel([["Melder"], ["Sinds"], ["Tot"], [""]], b.geblokkeerd.map((x) => `<tr><td>${esc(wie(x.melder))}</td><td>${fmtDate(x.sinds)}</td><td>${fmtDate(x.tot)}</td><td class="acties"><button class="btn" type="button" data-doe="deblokkeer" data-w="${esc(x.id)}">${t("Deblokkeren")}</button></td></tr>`)) : `<p class="muted">${EN ? "Nobody is blocked." : "Niemand is geblokkeerd."}</p>`}</div>
    <div class="card"><h2>${t("Routes per dag")}<small>${samenNoot(b)}</small></h2>${barChart(d, [{ key: "routes", label: t("Routes"), color: "var(--s1)" }])}
      <p class="muted" style="margin-bottom:0">${EN ? "Only the number per day. We keep no place, route, device or IP address." : "Alleen het aantal per dag. We bewaren geen plek, route, toestel of internetadres."}</p></div>
    <div class="cols">
      <div class="card"><h2>${t("Mislukte vragen per dag")}<small>${EN ? "whole server" : "hele server"}</small></h2>${barChart(b.dagen.map((x) => ({ day: x.dag, fouten: x.fouten })), [{ key: "fouten", label: t("Mislukte vragen"), color: "var(--red)" }], { height: 160 })}</div>
      <div class="card"><h2>${t("Wat ging er mis")}</h2>${table([["Soort"], ["Vandaag", "num"], ["7 dagen", "num"]], b.fouten.map((x) => `<tr><td>${esc((EN && FOUT_EN[x.soort]) || x.soort)}</td><td class="num">${num(x.vandaag)}</td><td class="num">${num(x.week)}</td></tr>`))}</div>
    </div>`;
  const doe = async (wat, w, knop) => {
    const vraag = { wis: EN ? "Delete this report? It disappears for everyone." : "Deze melding wissen? Hij verdwijnt bij iedereen.", wisMelder: EN ? `Delete all reports of ${wie(w)}? They disappear for everyone.` : `Alle meldingen van ${wie(w)} wissen? Ze verdwijnen bij iedereen.`,
      blokkeer: EN ? `Block ${wie(w)} for 30 days? Reporting and voting then no longer counts. The rest of the app keeps working.` : `${wie(w)} 30 dagen blokkeren? Melden en stemmen telt dan niet meer mee. De rest van de app blijft werken.`, deblokkeer: EN ? "Unblock this device?" : "Dit toestel deblokkeren?" }[wat];
    if (!confirm(vraag)) return; knop.disabled = true;
    try { const n = await api("POST", pad, { [wat]: w }); toast(t("Klaar")); if (hier("navigatie")) { const y = scrollY; tekenNavigatie(n, pad, wat === "wis" ? null : gekozen); scrollTo(0, y); } } catch (err) { knop.disabled = false; toast(err.message); }
  };
  const knoppen = (el) => el.querySelectorAll("[data-doe]").forEach((k) => k.addEventListener("click", () => doe(k.dataset.doe, k.dataset.w, k)));
  let gekozen = null;
  const kiesPunt = (mid) => {
    const x = b.meldingen.find((m) => m.mid === mid); if (!x) return; gekozen = mid; $("view").querySelectorAll("[data-rij]").forEach((r) => r.classList.toggle("sel", r.dataset.rij === mid));
    $("gekozen").innerHTML = `<div><b>${esc(wegNaam(x.soort))}</b> <span class="muted">${fmtDate(x.at)}</span><br>${t("Ja")} ${num(x.bij)} · ${t("Nee")} ${num(x.af)} · ${x.actief ? t("Zichtbaar") : t("Verlopen")} · ${t("Melder")} ${code(x.melder, x.geblokkeerd)}</div>
      <div class="row"><a class="btn" href="${esc(maps(x))}" target="_blank" rel="noopener">${OSM}</a><button class="btn" type="button" data-doe="wis" data-w="${esc(x.mid)}">${t("Wissen")}</button>${x.melder && !x.geblokkeerd ? `<button class="btn" type="button" data-doe="blokkeer" data-w="${esc(x.melder)}">${t("Blokkeren")}</button>` : ""}</div>`;
    knoppen($("gekozen"));
  };
  const k = kaart($("kaart"), b.meldingen.map((x) => ({ id: x.mid, lat: +x.lat, lon: +x.lon, naam: `${wegNaam(x.soort)}, ${when(x.at)}`, kleur: x.geblokkeerd ? "blok" : x.actief ? "aan" : "uit" })), { kies: kiesPunt,
    teksten: EN ? { kaart: "Map of reports in the Netherlands, Belgium and Germany", in: "Zoom in", uit: "Zoom out", nl: "Show the whole of the Netherlands", alles: "Show the three countries", groep: "reports, zoom in" } : { kaart: "Kaart met meldingen in Nederland, België en Duitsland", in: "Inzoomen", uit: "Uitzoomen", nl: "Heel Nederland", alles: "De drie landen", groep: "meldingen, zoom in" } });
  knoppen($("view"));
  $("view").querySelectorAll("[data-toon]").forEach((n) => n.addEventListener("click", () => { k.toon(n.dataset.toon); kiesPunt(n.dataset.toon); $("kaart").scrollIntoView({ block: "center", behavior: matchMedia("(prefers-reduced-motion: reduce)").matches ? "auto" : "smooth" }); }));
  if (kies) { k.toon(kies); kiesPunt(kies); }
}

// ------------------------------------------------------------------ status

async function viewStatus() {
  const gezond = async (basis, pad) => { const t0 = performance.now(); try { await vraag(basis, null, "GET", pad); return { ok: true, ms: Math.round(performance.now() - t0) }; } catch (e) { return { ok: false, fout: e.message }; } };
  const [laad, st, android, o, berichten] = await Promise.all([gezond(LAAD, "/health"), gezond(STATS, "/health"), androidNu(), overview().catch((e) => ({ mis: e.message })), api("GET", "/beheer/push/notices").catch(() => ({ notices: [] }))]);
  if (!hier("status")) return;
  const s = o.status, flag = (b) => `<span class="${b ? "ok" : "bad"}">${b ? "✓" : "✗"}</span>`, rij = (x) => (x.ok ? `${flag(true)} ${duur(x.ms)}` : `${flag(false)} ${esc(x.fout)}`);
  const storing = berichten.notices.filter((n) => n.kind === "error");
  $("view").innerHTML = `
    <div class="card"><h2>${t("Server")}</h2><dl class="kv">
      <dt>laadvrij.lrvdlinden.app</dt><dd>${rij(laad)} <span class="muted">${EN ? "routes, traffic and reports" : "routes, verkeer en meldingen"}</span></dd>
      <dt>stats.lrvdlinden.app</dt><dd>${rij(st)} <span class="muted">App Store</span></dd>
      <dt>android.json</dt><dd>${android ? `${flag(true)} ${esc(android.versionName)} (${num(android.versionCode)})` : `<span class="muted">${t("nog niet")}</span>`}</dd></dl></div>
    <div class="card"><h2>App Store Connect</h2>${o.mis ? `<p class="bad" style="margin:0">${esc(o.mis)}</p>` : `<dl class="kv">
      <dt>${EN ? "Connection" : "Koppeling"}</dt><dd>${flag(s.appStoreConnect)}</dd>
      <dt>Sales &amp; Trends</dt><dd>${when(s.lastSalesSync)} · ${t("Laatste dag uit App Store Connect")}: ${esc(s.salesLastDay || t("nog niet"))}${(s.salesErrors || []).length ? `<br><span class="bad">${esc(s.salesErrors.join(", "))}</span>` : ""}</dd>
      <dt>${t("Live in de App Store")}</dt><dd>${when(s.lastAppleCheck)}</dd></dl>
      <div class="row" style="margin-top:12px"><button class="btn" id="sync">${t("Nu ophalen")}</button></div>`}</div>
    <div class="card"><h2>${EN ? "Failures reported to you" : "Storingen die je doorkreeg"}<small>LRbeheer</small></h2>${stapel([["Tijd"], ["Melding"]], storing.map((n) => `<tr><td>${when(n.at)}</td><td><b>${esc(n.title)}</b><br><span class="muted">${esc(n.body || "")}</span></td></tr>`))}</div>`;
  $("sync")?.addEventListener("click", async (e) => { e.target.disabled = true; try { await stats("POST", "/beheer/sync", {}); toast(t("Klaar")); } catch (err) { toast(err.message); } cache = {}; viewStatus(); });
}

// ------------------------------------------------------------------ Android: de versie die op de site staat

/** android.json van onze eigen site. Zolang er geen app klaarstaat, is versionCode 0. */
async function androidNu() { try { const a = await (await fetch("/download/android.json", { cache: "no-store", credentials: "omit" })).json(); return a.versionCode > 0 ? a : null; } catch { return null; } }
async function viewAndroid() {
  const a = await androidNu(); if (!hier("android")) return;
  const notes = Object.entries(a?.notes || {}).filter(([, v]) => v);
  $("view").innerHTML = `
    <div class="card"><h2>${t("Huidige Android-versie")}<small>android.json</small></h2>
      ${a ? `<dl class="kv"><dt>${t("Versie")}</dt><dd><b>${esc(a.versionName)}</b> (${num(a.versionCode)})</dd><dt>${EN ? "Published" : "Gepubliceerd"}</dt><dd>${fmtDate(Date.parse(a.published) / 1000)}</dd><dt>${EN ? "Size" : "Grootte"}</dt><dd>${nf.format(Math.round((a.size || 0) / 1e5) / 10)} MB</dd>
        <dt>SHA-256</dt><dd><code style="word-break:break-all">${esc(a.sha256 || "–")}</code></dd></dl>
        <div class="row" style="margin-top:12px"><a class="btn" href="/download/routevrij.apk" download>${EN ? "Download APK" : "APK downloaden"}</a><a class="btn" href="/android/" target="_blank" rel="noopener">${EN ? "Android page" : "Android-pagina"}</a></div>`
        : `<p class="muted" style="margin:0">${EN ? "There is no app on the site yet. The Android page says Coming soon." : "Er staat nog geen app op de site. De Android-pagina zegt Binnenkort."}</p>`}</div>
    ${notes.length ? `<div class="card"><h2>${EN ? "What is new" : "Wat is nieuw"}</h2><dl class="kv">${notes.map(([k, v]) => `<dt>${esc(k.toUpperCase())}</dt><dd>${esc(v)}</dd>`).join("")}</dl></div>` : ""}
    <div class="card"><h2>${EN ? "A new version" : "Een nieuwe versie"}</h2><p style="margin:0;line-height:1.55">${EN
      ? "The Android workflow on GitHub builds the signed app and a website ZIP with the app in it. Once you upload that ZIP, this page shows the new version. The app checks the site a few times a day and tells people itself."
      : "De workflow Android op GitHub bouwt de ondertekende app en een website-ZIP waar de app al in zit. Zet je die ZIP online, dan staat hier de nieuwe versie. De app kijkt een paar keer per dag op de site en meldt het zelf."}</p></div>`;
}

// ------------------------------------------------------------------ TestFlight-feedback

async function viewFeedback() {
  const f = await stats("GET", "/beheer/feedback");
  const filter = store.get("rvbeheer.fbfilter") || "open";
  const items = f.items.filter((x) => filter === "all" || !x.handled);
  $("view").innerHTML = `
    <div class="row" style="margin-bottom:14px"><button class="btn ${filter === "open" ? "primary" : ""}" data-f="open">${t("Open feedback")} (${num(f.open)})</button>
      <button class="btn ${filter === "all" ? "primary" : ""}" data-f="all">${t("Alles")} (${num(f.items.length)})</button>
      <button class="btn" id="fbSync">${t("Nu ophalen")}</button><span class="muted">${when(f.lastSync)}</span>
      ${f.error ? `<span class="bad">${esc(f.error)}</span>` : ""}</div>
    ${items.map((x) => `<div class="card fb ${x.handled ? "done" : ""}">
      <div class="fb-head"><span class="pill ${x.kind === "crash" ? "warn" : "on"}">${x.kind === "crash" ? "Crash" : "Feedback"}</span>
        <b>${esc(x.device || "?")}</b><span class="muted">${esc(x.platform || "")} ${esc(x.os || "")} · build ${esc(x.build || "?")} · ${fmtDate(x.created)}</span></div>
      ${x.comment ? `<p class="fb-text">${esc(x.comment)}</p>` : ""}
      ${x.shots.length ? `<div class="shots">${x.shots.map((s) => `<a href="${esc(s.url)}" target="_blank" rel="noopener"><img src="${esc(s.url)}" alt="" loading="lazy"></a>`).join("")}</div>` : ""}
      <div class="row">${x.email ? `<a class="btn" href="mailto:${esc(x.email)}?subject=Routevrij">${esc(x.email)}</a>` : ""}
        ${x.kind === "crash" ? `<button class="btn" data-log="${esc(x.id)}">${t("Crashlog")}</button>` : ""}
        <label class="row"><input type="checkbox" data-done="${esc(x.id)}" ${x.handled ? "checked" : ""}> ${t("Afgehandeld")}</label></div>
      <pre class="log" id="log-${esc(x.id)}" hidden></pre></div>`).join("") || `<div class="card muted">${t("Geen gegevens in deze periode.")}</div>`}`;
  document.querySelectorAll("[data-f]").forEach((b) => b.addEventListener("click", () => { store.set("rvbeheer.fbfilter", b.dataset.f); viewFeedback(); }));
  $("fbSync").addEventListener("click", async (e) => { e.target.disabled = true; try { await stats("POST", "/beheer/feedback/sync", {}); } catch (err) { toast(err.message); } viewFeedback(); });
  document.querySelectorAll("[data-done]").forEach((c) => c.addEventListener("change", async () => {
    try { await stats("POST", "/beheer/feedback", { id: c.dataset.done, handled: c.checked }); cache = {}; toast(t("Opgeslagen")); viewFeedback(); } catch (err) { toast(err.message); }
  }));
  document.querySelectorAll("[data-log]").forEach((b) => b.addEventListener("click", async () => {
    const el = $("log-" + b.dataset.log);
    if (!el.hidden) { el.hidden = true; return; }
    try { el.textContent = (await stats("GET", `/beheer/feedback/crashlog?id=${encodeURIComponent(b.dataset.log)}`)).log || "–"; el.hidden = false; } catch (err) { toast(err.message); }
  }));
}

// ------------------------------------------------------------------ reviews

async function viewReviews() {
  const r = await stats("GET", "/beheer/reviews");
  const total = Object.values(r.distribution).reduce((a, b) => a + b, 0);
  const stars = (n) => "★".repeat(n) + "☆".repeat(5 - n);
  $("view").innerHTML = `
    <div class="cols">
      <div class="card"><h2>${t("Sterren per land")}<small>App Store</small></h2>${table([["Land"], ["Gemiddeld", "num"], ["Aantal", "num"]],
        r.ratings.map((x) => `<tr><td>${esc(x.country)}</td><td class="num">${x.count ? "★ " + x.average.toFixed(1) : "–"}</td><td class="num">${num(x.count)}</td></tr>`))}</div>
      <div class="card"><h2>${t("Reviews")}<small>${num(total)} · ${num(r.unanswered)} ${EN ? "unanswered" : "zonder antwoord"}</small></h2>
        ${[5, 4, 3, 2, 1].map((n) => `<div class="bar-cell"><span class="muted" style="width:70px;background:none">${stars(n)}</span><span style="width:${Math.round(((r.distribution[n] || 0) / Math.max(1, total)) * 160)}px"></span>${num(r.distribution[n] || 0)}</div>`).join("")}
        <div class="row" style="margin-top:12px"><button class="btn" id="rvSync">${t("Nu ophalen")}</button><span class="muted">${when(r.lastSync)}</span></div></div>
    </div>
    ${r.items.map((x) => `<div class="card review">
      <div class="fb-head"><span class="stars">${stars(x.rating)}</span><b>${esc(x.title || "")}</b><span class="muted">${esc(x.nickname || "")} · ${esc(x.territory || "")} · ${fmtDate(x.created)}</span></div>
      <p class="fb-text">${esc(x.body || "")}</p>
      ${x.response ? `<div class="response"><b>${t("Antwoord")}</b> <span class="pill">${esc(x.response.state || "")}</span><p>${esc(x.response.body || "")}</p></div>` : ""}
      <form class="form reply" data-id="${esc(x.id)}"><label class="wide"><textarea name="body" maxlength="5970" placeholder="${t("Antwoorden")}…">${esc(x.response?.body || "")}</textarea></label>
        <div class="row wide"><button class="btn primary" type="submit">${t("Antwoorden")}</button>${x.response ? `<button class="btn" type="button" data-del="${esc(x.id)}">${t("Verwijderen")}</button>` : ""}</div></form>
    </div>`).join("") || `<div class="card muted">${t("Geen gegevens in deze periode.")}</div>`}`;
  $("rvSync").addEventListener("click", async (e) => { e.target.disabled = true; try { await stats("POST", "/beheer/reviews/sync", {}); } catch (err) { toast(err.message); } viewReviews(); });
  document.querySelectorAll("form.reply").forEach((f) => f.addEventListener("submit", async (e) => {
    e.preventDefault();
    try { await stats("POST", "/beheer/reviews/reply", { id: f.dataset.id, body: new FormData(f).get("body") }); toast(t("Verstuurd")); cache = {}; viewReviews(); } catch (err) { toast(err.message); }
  }));
  document.querySelectorAll("[data-del]").forEach((b) => b.addEventListener("click", async () => {
    if (!confirm(t("Verwijderen") + "?")) return;
    try { await stats("POST", "/beheer/reviews/delete", { id: b.dataset.del }); toast(t("Klaar")); viewReviews(); } catch (err) { toast(err.message); }
  }));
}

// ------------------------------------------------------------------ TestFlight

async function viewTestflight() {
  const tf = await stats("GET", "/beheer/testflight");
  $("view").innerHTML = `
    ${tf.error ? `<div class="banner">${esc(tf.error)}</div>` : ""}
    <div class="grid">${tile("Testers", tf.testers || 0, "TestFlight")}${tile("Groepen", (tf.groups || []).length)}</div>
    <div class="card"><h2>Builds<small>${when(tf.at)}</small></h2>${table([["Versie"], ["Platform"], ["Status"], ["Verloopt"]],
      (tf.builds || []).map((b) => `<tr><td>${esc(b.version || "?")} <span class="muted">(${esc(b.build || "?")})</span></td><td>${esc(b.platform || "")}</td>
        <td>${esc(b.processing || "")}${b.external ? ` · <span class="muted">${esc(b.external)}</span>` : ""}</td>
        <td class="${b.expired ? "bad" : b.daysLeft != null && b.daysLeft <= 7 ? "bad" : ""}">${b.expired ? (EN ? "expired" : "verlopen") : b.daysLeft != null ? `${b.daysLeft} ${EN ? "days" : "dagen"}` : "–"}</td></tr>`))}</div>
    <div class="card"><h2>${t("Groepen")}</h2>${table([["Groepen"], ["Openbare link"]],
      (tf.groups || []).map((g) => `<tr><td>${esc(g.name)} ${g.internal ? '<span class="pill">intern</span>' : ""}</td><td>${g.publicLink ? `<a href="${esc(g.publicLink)}" target="_blank" rel="noopener">${esc(g.publicLink)}</a>` : "–"}</td></tr>`))}
      <div class="row" style="margin-top:12px"><button class="btn" id="tfSync">${t("Nu ophalen")}</button></div></div>`;
  $("tfSync").addEventListener("click", async (e) => { e.target.disabled = true; await stats("GET", "/beheer/testflight?force=1").catch((err) => toast(err.message)); viewTestflight(); });
}

// ------------------------------------------------------------------ weekoverzicht en export

async function viewReport() {
  const r = await stats("GET", "/beheer/report");
  const c = r.current.current, p = r.current.previous;
  const row = (label, k) => `<tr><td>${esc(label)}</td><td class="num">${num(c[k])}</td><td class="num muted">${num(p[k])}</td>
    <td class="num ${c[k] > p[k] ? "ok" : c[k] < p[k] ? "bad" : ""}">${c[k] === p[k] ? "–" : (c[k] > p[k] ? "+" : "") + num(c[k] - p[k])}</td></tr>`;
  const days = $("range").value;
  const exp = [["sales", "App Store Connect"], ["pages", t("Paginaweergaven")], ["reviews", t("Reviews")], ["feedback", t("TestFlight-feedback")]];
  $("view").innerHTML = `
    <div class="card"><h2>${t("Weekoverzicht")} ${esc(r.current.week)}<small>${esc(c.from)} – ${esc(c.to)}</small></h2>
      ${table([["Soort"], ["Deze week", "num"], ["Vorige week", "num"], ["", "num"]], [
        row("Downloads (App Store)", "appleDownloads"), row(t("Updates"), "appleUpdates"), row(t("Android-downloads"), "androidClicks"),
        row(t("Paginaweergaven"), "pageviews"),
        row(t("Reviews"), "reviews"), row(t("TestFlight-feedback"), "feedback")])}
      <p class="muted">${t("Open feedback")}: ${num(r.current.openFeedback)} · ${t("Reviews zonder antwoord")}: ${num(r.current.unanswered)}</p>
      <p class="muted" style="margin-bottom:0">${EN ? "Every Monday from 08:00 in LRbeheer, together with your other apps." : "Elke maandag vanaf 8:00 in LRbeheer, samen met je andere apps."}</p></div>
    <div class="card"><h2>${t("Exporteren (CSV)")}<small>${days} ${EN ? "days" : "dagen"}</small></h2>
      <div class="row">${exp.map(([k, l]) => `<button class="btn" data-exp="${k}">${esc(l)}</button>`).join("")}</div></div>
    ${r.history.length ? `<div class="card"><h2>${t("Eerdere weken")}</h2>${table([["Week"], ["Downloads (App Store)", "num"], ["Android-downloads", "num"], ["Paginaweergaven", "num"]],
      r.history.map((h) => `<tr><td>${esc(h.week)}</td><td class="num">${num(h.current.appleDownloads)}</td><td class="num">${num(h.current.androidClicks)}</td><td class="num">${num(h.current.pageviews)}</td></tr>`))}</div>` : ""}`;
  document.querySelectorAll("[data-exp]").forEach((b) => b.addEventListener("click", async () => {
    try {
      const res = await fetch(`${STATS}/beheer/export?app=${APP}&type=${b.dataset.exp}&days=${days}`, { credentials: "omit", headers: { authorization: `Bearer ${statsToken}` } });
      if (!res.ok) throw new Error(`HTTP ${res.status}`);
      const blob = await res.blob();
      const name = (res.headers.get("content-disposition") || "").match(/filename="([^"]+)"/)?.[1] || `routevrij-${b.dataset.exp}.csv`;
      const a = document.createElement("a"); a.href = URL.createObjectURL(blob); a.download = name; document.body.append(a); a.click(); a.remove();
      setTimeout(() => URL.revokeObjectURL(a.href), 2000);
    } catch (err) { toast(err.message); }
  }));
}

token ? showApp() : showLogin();
