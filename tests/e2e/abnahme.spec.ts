import { expect, test, type Page } from "@playwright/test";
import path from "node:path";
import { loadAllImages } from "./helpers";
import { APP, login } from "./app-helpers";

// Abnahme-Bildschirmfotos (UB03 Teil F2): jede Hauptseite ganzseitig in 360, 768 und 1280 px.
// npm run abnahme → tests/output/abnahme/ (nicht einchecken)
const PAGES: [string, string][] = [
  ["start", "/"],
  ["eigentuemer", "/eigentuemer"],
  ["staedte", "/staedte"],
  ["funktionen", "/funktionen"],
  ["preise", "/preise"],
  ["netzwerke", "/netzwerke"],
  ["kontakt", "/kontakt"],
];
const WIDTHS = [360, 768, 1280];
const OUT = path.join(import.meta.dirname, "..", "output", "abnahme");

for (const [name, url] of PAGES) {
  for (const width of WIDTHS) {
    test(`${name} ${width} px`, async ({ page }) => {
      await page.setViewportSize({ width, height: 900 });
      await page.goto(url);
      await page.waitForLoadState("load");
      // K15: vor der Aufnahme alle Bilder laden und dekodieren, sonst bricht der Test ab
      await loadAllImages(page);
      await page.screenshot({ path: path.join(OUT, `${name}-${width}.png`), fullPage: true });
    });
  }
}

// Icon-Tafel (K8): alle Icons aus icons.tsx in 24 und 48 px mit Namen, neu gezeichnete markiert (Styleguide auf Port 3103)
test("Icon-Tafel", async ({ page }) => {
  await page.setViewportSize({ width: 1280, height: 900 });
  await page.goto("http://localhost:3103/_styleguide#icon-tafel");
  await page.locator("#icon-tafel").screenshot({ path: path.join(OUT, "icons.png") });
});

// App-Ansichten (UB05 Teil G): 360 und 1280 px. Testkonten aus dem lokalen Seed (docker/scripts/seed-local.sh).
// Sheets gibt es nur auf dem Handy; der Wechsel ist am Desktop ein Aufklapper, am Handy ein Sheet.
const APP_WIDTHS = [360, 1280];
for (const width of APP_WIDTHS) {
  test.describe(`App ${width} px`, () => {
    test.use({ viewport: { width, height: width === 360 ? 780 : 900 } });
    const shot = (page: Page, name: string, fullPage = true) =>
      page.screenshot({ path: path.join(OUT, `app-${name}-${width}.png`), fullPage });

    test("Login", async ({ page }) => {
      await page.goto(`${APP}/`);
      await expect(page.getByRole("heading", { level: 1 })).toBeVisible();
      await shot(page, "login");
    });

    test("Auswahl, Dashboard, Wechsel offen", async ({ page }) => {
      await login(page, "mitglied-beide");
      await page.goto(`${APP}/auswahl`);
      await expect(page.getByRole("heading", { level: 1 })).toBeVisible();
      await loadAllImages(page);
      await shot(page, "auswahl");
      await page.goto(`${APP}/mannheim`);
      await expect(page.getByRole("heading", { level: 1 })).toBeVisible();
      await loadAllImages(page);
      await shot(page, "dashboard");
      await page.getByRole("button", { name: /Netzwerk: Mannheim/ }).click();
      if (width === 360) await expect(page.getByRole("dialog", { name: "Netzwerk wechseln" })).toBeVisible();
      else await expect(page.getByRole("link", { name: "Demo", exact: true })).toBeVisible();
      await shot(page, "wechsel-offen", false);
    });

    if (width === 360) {
      test("Erstellen-Sheet und Menü-Sheet", async ({ page }) => {
        await login(page, "mitglied-beide", { next: "/mannheim" });
        const tabs = page.getByRole("navigation", { name: "Navigation Handy" });
        await tabs.getByRole("button", { name: "Erstellen" }).click();
        await expect(page.getByRole("dialog", { name: "Erstellen" })).toBeVisible();
        await shot(page, "erstellen-sheet", false);
        await page.keyboard.press("Escape");
        await tabs.getByRole("button", { name: "Menü" }).click();
        await expect(page.getByRole("dialog", { name: "Menü" })).toBeVisible();
        await shot(page, "menue-sheet", false);
      });
    }

    test("Superadmin Netzwerke, Neue Stadt anlegen", async ({ page }) => {
      await login(page, "superadmin");
      await expect(page).toHaveURL(`${APP}/superadmin`);
      // Tabelle ab 680 px, darunter Kartenliste
      await expect(width === 360 ? page.getByRole("list", { name: "Netzwerke" }) : page.getByRole("region", { name: "Netzwerke" })).toBeVisible();
      await loadAllImages(page);
      await shot(page, "superadmin-netzwerke");
      await page.getByRole("button", { name: "Neue Stadt anlegen" }).click();
      await expect(page.getByRole("dialog", { name: "Neue Stadt anlegen" })).toBeVisible();
      await shot(page, "neue-stadt-anlegen", false);
    });
  });
}
