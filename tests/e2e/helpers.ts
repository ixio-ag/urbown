import AxeBuilder from "@axe-core/playwright";
import { expect, type Page } from "@playwright/test";

/** WCAG 2.2 AA (UB02 9, Auftrag F1). */
export const WCAG_TAGS = ["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa"];

export async function expectNoAxeViolations(page: Page) {
  const results = await new AxeBuilder({ page })
    .withTags(WCAG_TAGS)
    // Turnstile-Iframe von Cloudflare liegt ausserhalb unserer Kontrolle
    .exclude('iframe[src*="challenges.cloudflare.com"]')
    .analyze();
  const summary = results.violations.map((v) => `${v.id} (${v.impact}): ${v.nodes.map((n) => n.target.join(" ")).join(" | ")}`);
  expect(summary, "axe-Verstösse").toEqual([]);
}

/** Konsolenfehler sammeln (ab Aufruf). */
export function collectConsoleErrors(page: Page): string[] {
  const errors: string[] = [];
  page.on("console", (msg) => {
    if (msg.type() === "error") errors.push(msg.text());
  });
  page.on("pageerror", (err) => errors.push(String(err)));
  return errors;
}

export const MAILPIT_URL = process.env.MAILPIT_URL ?? "http://127.0.0.1:8125";

/**
 * Bilder vor einer Aufnahme vollständig laden (K15): durch die Seite scrollen (Lazy-Loading auslösen) und warten,
 * bis jedes sichtbare <img> geladen (`complete`, `naturalWidth` > 0) und dekodiert ist. Sonst Abbruch mit Liste.
 */
export async function loadAllImages(page: Page, timeoutMs = 20_000) {
  await page.evaluate(async () => {
    for (let y = 0; y < document.body.scrollHeight; y += 400) {
      window.scrollTo(0, y);
      await new Promise((r) => setTimeout(r, 60));
    }
    window.scrollTo(0, document.body.scrollHeight);
    await new Promise((r) => setTimeout(r, 60));
  });
  const pending = async () =>
    page.evaluate(async () => {
      const visible = [...document.images].filter((img) => img.getClientRects().length > 0);
      const missing = visible.filter((img) => !img.complete || img.naturalWidth === 0).map((img) => img.currentSrc || img.src);
      if (missing.length === 0) await Promise.all(visible.map((img) => img.decode().catch(() => undefined)));
      return missing;
    });
  const end = Date.now() + timeoutMs;
  let missing = await pending();
  while (missing.length > 0 && Date.now() < end) {
    await page.waitForTimeout(250);
    missing = await pending();
  }
  expect(missing, "Bilder nicht geladen").toEqual([]);
  await page.evaluate(() => window.scrollTo(0, 0));
  // Next.js entfernt den Unschärfe-Platzhalter beim onLoad; einen Frame abwarten
  await page.waitForTimeout(150);
}
