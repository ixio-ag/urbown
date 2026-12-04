// Lighthouse mobil für die Netzwerk-App (UB05 Teil G): Login (ohne Sitzung) und Dashboard (angemeldet).
//   npm --prefix web run build && node tests/lighthouse/app.mjs
// Startet «next start» auf Port 3105 (App unter app.localhost), meldet das Testkonto «mitglied-mannheim» aus
// tests/.test-accounts.json über die Oberfläche an und gibt die Sitzungs-Cookies als Kopfzeile an Lighthouse.
// Cookies und Passwort werden nie ausgegeben und vor dem Speichern aus den Berichten entfernt.
// Ausgabe: tests/output/lighthouse-app/ergebnis.md (+ JSON je Seite).
import { spawn, spawnSync } from "node:child_process";
import http from "node:http";
import { mkdir, readFile, writeFile } from "node:fs/promises";
import { fileURLToPath } from "node:url";
import path from "node:path";
import * as chromeLauncher from "chrome-launcher";
import lighthouse from "lighthouse";
import { chromium } from "@playwright/test";

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..", "..");
const OUT = path.join(ROOT, "tests", "output", "lighthouse-app");
const PORT = 3105;
const APP = `http://app.localhost:${PORT}`;
const CATS = ["performance", "accessibility", "best-practices", "seo"];
const sec = (v) => `${(v / 1000).toLocaleString("de-DE", { minimumFractionDigits: 1, maximumFractionDigits: 1 })} s`;
const METRICS = [
  ["fcp", "first-contentful-paint", sec],
  ["lcp", "largest-contentful-paint", sec],
  ["tbt", "total-blocking-time", (v) => `${Math.round(v)} ms`],
  ["cls", "cumulative-layout-shift", (v) => v.toLocaleString("de-DE", { minimumFractionDigits: 2, maximumFractionDigits: 3 })],
];
const TARGET = { performance: 90, accessibility: 95, "best-practices": 90 };

// Node löst «app.localhost» nicht auf (Chrome schon): direkt 127.0.0.1 mit Host-Kopfzeile
function get(url, headers = {}) {
  const u = new URL(url);
  return new Promise((resolve, reject) => {
    http
      .get({ host: "127.0.0.1", port: u.port, path: u.pathname + u.search, headers: { Host: u.host, ...headers } }, (r) => {
        r.resume();
        r.on("end", () => resolve(r.statusCode ?? 0));
      })
      .on("error", reject);
  });
}

async function waitFor(url, ms = 60_000) {
  const end = Date.now() + ms;
  while (Date.now() < end) {
    try {
      if ((await get(url)) < 500) return;
    } catch {}
    await new Promise((r) => setTimeout(r, 500));
  }
  throw new Error(`Server nicht erreichbar: ${url}`);
}

await mkdir(OUT, { recursive: true });
const accounts = JSON.parse(await readFile(path.join(ROOT, "tests", ".test-accounts.json"), "utf8"));
const acc = accounts["mitglied-mannheim"];
const server = spawn("npx", ["next", "start", "-p", String(PORT)], {
  cwd: path.join(ROOT, "web"),
  shell: true,
  env: { ...process.env, TURNSTILE_ALLOW_TEST_KEYS: "true", MAIL_TRANSPORT: "console", ENABLE_STYLEGUIDE: "false" },
  stdio: "ignore",
});

let chrome;
const rows = [];
try {
  await waitFor(`${APP}/`);
  // Anmelden wie im E2E-Test (E-Mail → Passwort), danach Cookies übernehmen
  const browser = await chromium.launch();
  const page = await browser.newPage();
  await page.goto(`${APP}/?next=%2Fmannheim`);
  await page.getByLabel("E-Mail").fill(acc.email);
  await page.getByRole("button", { name: "Weiter" }).click();
  await page.getByLabel("Passwort").fill(acc.password);
  await page.getByRole("button", { name: "Anmelden" }).click();
  await page.waitForURL(`${APP}/mannheim`, { timeout: 20_000 });
  const cookie = (await page.context().cookies()).map((c) => `${c.name}=${c.value}`).join("; ");
  await browser.close();

  chrome = await chromeLauncher.launch({ chromePath: chromium.executablePath(), chromeFlags: ["--headless=new", "--no-sandbox"] });
  const PAGES = [
    ["Login", "/", null],
    ["Dashboard (angemeldet)", "/mannheim", cookie],
  ];
  for (const [label, url, cookieHeader] of PAGES) {
    // Aufwärmen (erster Aufruf kompiliert/füllt Caches), dann messen
    await get(`${APP}${url}`, cookieHeader ? { Cookie: cookieHeader } : {});
    const result = await lighthouse(`${APP}${url}`, {
      port: chrome.port,
      output: "json",
      logLevel: "error",
      onlyCategories: CATS,
      formFactor: "mobile",
      ...(cookieHeader ? { extraHeaders: { Cookie: cookieHeader } } : {}),
    });
    const lhr = result.lhr;
    if (lhr.finalDisplayedUrl && !lhr.finalDisplayedUrl.startsWith(`${APP}${url}`)) throw new Error(`${label}: umgeleitet auf ${lhr.finalDisplayedUrl}`);
    const scores = Object.fromEntries(CATS.map((c) => [c, Math.round((lhr.categories[c]?.score ?? 0) * 100)]));
    const metrics = Object.fromEntries(METRICS.map(([k, id, fmt]) => [k, fmt(lhr.audits[id]?.numericValue ?? 0)]));
    rows.push({ label, url, ...scores, ...metrics });
    if (lhr.configSettings) delete lhr.configSettings.extraHeaders;
    await writeFile(path.join(OUT, `${url === "/" ? "login" : "dashboard"}.json`), JSON.stringify(lhr, null, 2));
    console.log(`${label.padEnd(24)} ${CATS.map((c) => `${c}: ${scores[c]}`).join(" · ")} · ${METRICS.map(([k]) => `${k.toUpperCase()} ${metrics[k]}`).join(" · ")}`);
  }
} finally {
  await chrome?.kill();
  if (process.platform === "win32" && server.pid) spawnSync("taskkill", ["/pid", String(server.pid), "/T", "/F"], { stdio: "ignore" });
  else server.kill();
}

const ok = (c, v) => (TARGET[c] === undefined || v >= TARGET[c] ? `${v}` : `**${v}** ✗`);
const md = [
  `# Lighthouse mobil App – ${new Date().toLocaleString("de-CH", { timeZone: "Europe/Zurich" })}`,
  "",
  "Gemessen gegen `next start` (app.localhost) mit lokalem Supabase-Stack, Lighthouse-Standard «mobil» (gedrosselt).",
  "Die App ist immer noindex, darum SEO ohne Ziel.",
  "",
  "| Seite | Performance | Accessibility | Best Practices | SEO | FCP | LCP | TBT | CLS |",
  "|---|---|---|---|---|---|---|---|---|",
  ...rows.map((r) => `| ${r.label} \`${r.url}\` | ${ok("performance", r.performance)} | ${ok("accessibility", r.accessibility)} | ${ok("best-practices", r["best-practices"])} | ${r.seo} | ${r.fcp} | ${r.lcp} | ${r.tbt} | ${r.cls} |`),
  "",
].join("\n");
await writeFile(path.join(OUT, "ergebnis.md"), md);
console.log(`\nTabelle: ${path.relative(ROOT, path.join(OUT, "ergebnis.md"))}`);
process.exit(0);
