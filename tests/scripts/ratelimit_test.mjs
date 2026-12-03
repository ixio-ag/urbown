// Rate-Limit Kontaktformular (UB05 F1.4): zählt nur X-Real-IP; ein gefälschtes X-Forwarded-For hilft nicht.
//   node tests/scripts/ratelimit_test.mjs http://127.0.0.1:3000
// Gegen Staging (S7) mit Basic-Auth: BASIC_AUTH aus der Umgebung (wird nicht ausgegeben). Hinter Caddy setzt Caddy
// X-Real-IP selbst; dort wird der mitgeschickte Wert überschrieben und alle Versuche zählen auf die echte IP.
import { chromium } from "@playwright/test";

const base = (process.argv[2] ?? "http://127.0.0.1:3000").replace(/\/$/, "");
const realIp = `203.0.113.${10 + Math.floor(Math.random() * 200)}`;
const browser = await chromium.launch();
const results = [];

async function attempt(xRealIp, i) {
  const headers = { "X-Real-IP": xRealIp, "X-Forwarded-For": `198.51.100.${i}, 192.0.2.${i}` };
  if (process.env.BASIC_AUTH) headers.Authorization = `Basic ${Buffer.from(process.env.BASIC_AUTH).toString("base64")}`;
  const ctx = await browser.newContext({ extraHTTPHeaders: headers });
  const page = await ctx.newPage();
  await page.goto(`${base}/kontakt`);
  await page.locator('input[name="cf-turnstile-response"]').waitFor({ state: "attached", timeout: 20_000 });
  await page.locator("#k-vorname").fill("Rate");
  await page.locator("#k-name").fill(`Limit ${i}`);
  await page.locator("#k-email").fill("ratelimit@urbown.test");
  await page.waitForFunction(() => (document.querySelector('input[name="cf-turnstile-response"]')?.value ?? "") !== "", null, { timeout: 20_000 });
  await page.getByRole("button", { name: "Anfrage senden" }).click();
  const ok = page.getByText("Danke, Ihre Anfrage ist bei uns.");
  const limited = page.getByText("Sie haben gerade mehrere Anfragen gesendet.");
  await Promise.race([ok.waitFor({ timeout: 20_000 }), limited.waitFor({ timeout: 20_000 })]);
  const result = (await limited.count()) ? "Limit" : "ok";
  await ctx.close();
  return result;
}

for (let i = 1; i <= 6; i++) results.push(await attempt(realIp, i));
results.push(await attempt(`203.0.113.250`, 7));
await browser.close();

console.log(`Versuche 1–6 (gleiche X-Real-IP, jedes Mal anderes X-Forwarded-For): ${results.slice(0, 6).join(", ")}`);
console.log(`Versuch 7 (andere X-Real-IP): ${results[6]}`);
const pass = results.slice(0, 5).every((r) => r === "ok") && results[5] === "Limit" && results[6] === "ok";
console.log(pass ? "PASS · Rate-Limit zählt nur X-Real-IP" : "FAIL · Rate-Limit");
process.exit(pass ? 0 : 1);
