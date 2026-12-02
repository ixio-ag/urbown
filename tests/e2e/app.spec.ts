import { expect, test } from "@playwright/test";
import { expectNoAxeViolations } from "./helpers";
import { account, APP, login, pathOf } from "./app-helpers";

// Netzwerk-App (UB05 Block 3, Teile C, D, G1). Läuft gegen den lokalen Stack mit Testdaten aus seed-local.sh.
// Der Reihe nach in einem Worker: mehrere Tests teilen sich Testkonten und deren «zuletzt besucht».
test.describe.configure({ mode: "default" });

test.describe("Adressen und Weiterleitung", () => {
  test("Kurzadresse lokal: mannheim.localhost → app.localhost/mannheim (302); app und localhost unverändert", async ({ request }) => {
    const r = await request.get("http://mannheim.localhost:3100/irgendwas?x=1", { maxRedirects: 0 });
    expect(r.status()).toBe(302);
    expect(r.headers()["location"]).toBe(`${APP}/mannheim`);
    for (const url of [`${APP}/`, "http://localhost:3100/"]) {
      const res = await request.get(url, { maxRedirects: 0 });
      expect(res.status(), url).toBe(200);
    }
  });

  test("ohne Sitzung: Netzwerk-Pfad → Login mit next und «Anmelden bei urbown Mannheim»; next wirkt", async ({ page }) => {
    await page.goto(`${APP}/mannheim/forum`);
    expect(pathOf(page)).toBe("/?next=%2Fmannheim%2Fforum");
    await expect(page.getByRole("status").filter({ hasText: "Anmelden bei urbown Mannheim" })).toBeVisible();
    await login(page, "mitglied-mannheim", { next: "/mannheim/forum" });
    await expect(page).toHaveURL(`${APP}/mannheim/forum`);
    await expect(page.getByRole("heading", { level: 1, name: "Forum" })).toBeVisible();
    await expect(page).toHaveTitle("Forum – urbown Mannheim");
  });

  test("Login generisch bei Netzwerk in Vorbereitung und unbekanntem Kürzel", async ({ page }) => {
    for (const slug of ["heidelberg", "gibtsnicht"]) {
      await page.goto(`${APP}/?next=%2F${slug}`);
      await expect(page.getByText(/Anmelden bei urbown/)).toHaveCount(0);
    }
  });

  test("next=//evil.example wird ignoriert", async ({ page }) => {
    await login(page, "mitglied-mannheim", { next: "//evil.example/x" });
    await expect(page).toHaveURL(`${APP}/mannheim`);
  });

  test("Login mit 1 Netzwerk → direkt ins Netzwerk", async ({ page }) => {
    await login(page, "mitglied-mannheim");
    await expect(page).toHaveURL(`${APP}/mannheim`);
    await expect(page).toHaveTitle("Dashboard – urbown Mannheim");
  });

  test("Login mit 2 Netzwerken → /auswahl; bestehende Sitzung → zuletzt besuchtes Netzwerk", async ({ page }) => {
    await login(page, "mitglied-beide");
    await expect(page).toHaveURL(`${APP}/auswahl`);
    await expect(page.getByRole("heading", { level: 1, name: "Welches Netzwerk?" })).toBeVisible();
    await page.getByRole("link", { name: "Mannheim" }).click();
    await expect(page).toHaveURL(`${APP}/mannheim`);
    await page.goto(`${APP}/`);
    await expect(page).toHaveURL(`${APP}/mannheim`);
  });

  test("Superadmin ohne Mitgliedschaft → /superadmin; im Netzwerk mit Leiste «Als urbown.com in …»", async ({ page }) => {
    await login(page, "superadmin");
    await expect(page).toHaveURL(`${APP}/superadmin`);
    await page.goto(`${APP}/heidelberg`);
    const bar = page.getByRole("region", { name: "Superadmin" });
    await expect(bar).toContainText("Als urbown.com in Heidelberg");
    await bar.getByRole("link", { name: "Verlassen" }).click();
    await expect(page).toHaveURL(`${APP}/superadmin`);
  });
});

test.describe("Zugang", () => {
  test("nicht Mitglied und unbekanntes Kürzel → dieselbe Seite «Kein Zugang» mit Status 404", async ({ page }) => {
    await login(page, "mitglied-mannheim");
    const texts: string[] = [];
    for (const slug of ["demo", "gibtsnicht", "gesperrt-test", "mannheim/gibtsnicht"]) {
      const res = await page.goto(`${APP}/${slug}`);
      expect(res?.status(), slug).toBe(404);
      texts.push(await page.locator("main").innerText());
    }
    expect(new Set(texts).size).toBe(1);
    expect(texts[0]).toContain("Dieses Netzwerk gibt es nicht, oder Sie sind dort nicht Mitglied.");
  });

  test("Netzwerk in Vorbereitung: Admin hat Zugang, Mitglied nicht", async ({ page, browser }) => {
    await login(page, "admin-heidelberg");
    await expect(page).toHaveURL(`${APP}/heidelberg`);
    const ctx = await browser.newContext();
    const member = await ctx.newPage();
    await login(member, "mitglied-heidelberg");
    await expect(member).toHaveURL(`${APP}/kein-netzwerk`);
    expect((await member.goto(`${APP}/heidelberg`))?.status()).toBe(404);
    await ctx.close();
  });

  test("Mitgliedschaft gesperrt → kein Netzwerk; Konto gesperrt → neutrale Meldung", async ({ page }) => {
    await login(page, "mitgliedschaft-gesperrt");
    await expect(page).toHaveURL(`${APP}/kein-netzwerk`);
    expect((await page.goto(`${APP}/mannheim`))?.status()).toBe(404);

    const a = account("konto-gesperrt");
    await page.context().clearCookies();
    await page.goto(`${APP}/`);
    await page.getByLabel("E-Mail").fill(a.email);
    await page.getByRole("button", { name: "Weiter" }).click();
    await page.getByLabel("Passwort").fill(a.password);
    await page.getByRole("button", { name: "Anmelden" }).click();
    await expect(page.getByText("E-Mail oder Passwort stimmen nicht.")).toBeVisible();
  });

  test("falsches Passwort und unbekannte Adresse: gleiche neutrale Meldung", async ({ page }) => {
    for (const email of [account("mitglied-mannheim").email, "niemand@urbown.test"]) {
      await page.goto(`${APP}/`);
      await page.getByLabel("E-Mail").fill(email);
      await page.getByRole("button", { name: "Weiter" }).click();
      await expect(page.getByRole("heading", { name: "Passwort eingeben" })).toBeVisible();
      await page.getByLabel("Passwort").fill("falsches-passwort-123");
      await page.getByRole("button", { name: "Anmelden" }).click();
      await expect(page.getByText("E-Mail oder Passwort stimmen nicht.")).toBeVisible();
    }
  });

  test("Verwaltung: Mitglieder ohne Eintrag und ohne Zugang, Admins mit", async ({ page, browser }) => {
    await page.setViewportSize({ width: 1280, height: 900 });
    await login(page, "mitglied-mannheim");
    const nav = page.getByRole("navigation", { name: "Hauptnavigation" });
    await expect(nav.getByRole("link", { name: "Admin Mannheim" })).toHaveCount(0);
    await expect(nav.getByRole("link", { name: "urbown.com" })).toHaveCount(0);
    expect((await page.goto(`${APP}/mannheim/admin`))?.status()).toBe(404);

    const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 } });
    const admin = await ctx.newPage();
    await login(admin, "admin-mannheim", { next: "/mannheim" });
    await admin.getByRole("navigation", { name: "Hauptnavigation" }).getByRole("link", { name: "Admin Mannheim" }).click();
    await expect(admin).toHaveURL(`${APP}/mannheim/admin`);
    await expect(admin.getByRole("heading", { level: 1, name: "Admin Mannheim" })).toBeVisible();
    await ctx.close();
  });

  test("Abmelden per POST → Login", async ({ page }) => {
    await page.setViewportSize({ width: 1280, height: 900 });
    await login(page, "mitglied-mannheim");
    await page.getByRole("button", { name: "Abmelden" }).first().click();
    await expect(page).toHaveURL(`${APP}/`);
    await page.goto(`${APP}/mannheim`);
    expect(pathOf(page)).toBe("/?next=%2Fmannheim");
  });
});

test.describe("Netzwerk-Wechsel", () => {
  test("Desktop: Liste von Links, gleiches Modul im Ziel, aktives mit aria-current", async ({ page }) => {
    await page.setViewportSize({ width: 1280, height: 900 });
    await login(page, "mitglied-beide", { next: "/mannheim/forum" });
    await expect(page).toHaveURL(`${APP}/mannheim/forum`);
    const switcher = page.getByRole("button", { name: /Netzwerk: Mannheim/ });
    await expect(switcher).toHaveAttribute("aria-expanded", "false");
    await switcher.click();
    await expect(switcher).toHaveAttribute("aria-expanded", "true");
    await expect(page.getByRole("link", { name: /Mannheim/ }).and(page.locator("[aria-current=page]")).first()).toBeVisible();
    await page.getByRole("link", { name: "Demo", exact: true }).click();
    await expect(page).toHaveURL(`${APP}/demo/forum`);
  });

  test("«admin» nur mit Recht im Ziel, sonst Dashboard", async ({ page }) => {
    await page.setViewportSize({ width: 1280, height: 900 });
    await login(page, "admin-mannheim", { next: "/mannheim/admin" });
    await expect(page).toHaveURL(`${APP}/mannheim/admin`);
    await page.getByRole("button", { name: /Netzwerk: Mannheim/ }).click();
    await page.getByRole("link", { name: "Demo", exact: true }).click();
    await expect(page).toHaveURL(`${APP}/demo`);
  });
});

test.describe("Handy: Tab-Leiste und Sheets", () => {
  test.use({ viewport: { width: 390, height: 844 } });

  test("Tab-Leiste, Erstellen-Sheet per Tastatur, Fokus bleibt im Sheet, Esc schliesst", async ({ page }) => {
    await login(page, "mitglied-mannheim");
    const tabs = page.getByRole("navigation", { name: "Navigation Handy" });
    await expect(tabs).toBeVisible();
    await expect(tabs.getByRole("link", { name: "Start" })).toHaveAttribute("aria-current", "page");

    const create = tabs.getByRole("button", { name: "Erstellen" });
    await create.focus();
    await page.keyboard.press("Enter");
    const sheet = page.getByRole("dialog", { name: "Erstellen" });
    await expect(sheet).toBeVisible();
    await expect(sheet.getByRole("link")).toHaveCount(9);
    // Natives modales <dialog>: alles ausserhalb ist inert. Nach dem letzten Element springt der Fokus in die
    // Browserleiste (activeElement = body), nie auf ein Element der Seite ausserhalb des Sheets.
    for (let i = 0; i < 24; i++) {
      await page.keyboard.press("Tab");
      const where = await page.evaluate(() => {
        const a = document.activeElement;
        if (!a || a === document.body) return "browser";
        return a.closest("dialog[open]") ? "sheet" : `aussen: ${a.tagName} ${a.textContent?.trim().slice(0, 30)}`;
      });
      expect(where === "sheet" || where === "browser", `Tab ${i + 1}: ${where}`).toBe(true);
    }
    await page.keyboard.press("Escape");
    await expect(sheet).toBeHidden();
    await expect(create).toBeFocused();

    await create.click();
    await page.getByRole("dialog", { name: "Erstellen" }).getByRole("link", { name: "Vakante Fläche" }).click();
    await expect(page).toHaveURL(`${APP}/mannheim/erstellen/flaeche`);
    await expect(page.getByRole("heading", { level: 1, name: "Fläche inserieren" })).toBeVisible();
  });

  test("Menü-Sheet per Tastatur mit allen übrigen Zielen und Abmelden", async ({ page }) => {
    await login(page, "mitglied-beide", { next: "/demo" });
    const menuButton = page.getByRole("navigation", { name: "Navigation Handy" }).getByRole("button", { name: "Menü" });
    await menuButton.focus();
    await page.keyboard.press("Enter");
    const sheet = page.getByRole("dialog", { name: "Menü" });
    await expect(sheet).toBeVisible();
    for (const name of ["Immobilien", "Forum", "City News", "Events", "Dokumente", "Gruppen", "Karte", "Mitglieder", "Mein Portfolio", "Personen einladen"]) {
      await expect(sheet.getByRole("link", { name, exact: true })).toBeVisible();
    }
    await expect(sheet.getByRole("link", { name: /^Mannheim/ })).toBeVisible();
    await expect(sheet.getByRole("button", { name: "Abmelden" })).toBeVisible();
    await page.keyboard.press("Escape");
    await expect(menuButton).toBeFocused();
  });

  test("Netzwerk wechseln über die Kopfzeile (Sheet)", async ({ page }) => {
    await login(page, "mitglied-beide", { next: "/mannheim/events" });
    await page.getByRole("button", { name: /Netzwerk: Mannheim/ }).click();
    const sheet = page.getByRole("dialog", { name: "Netzwerk wechseln" });
    await sheet.getByRole("link", { name: "Demo", exact: true }).click();
    await expect(page).toHaveURL(`${APP}/demo/events`);
  });
});

test.describe("Barrierefreiheit App", () => {
  test("axe: Login, Auswahl, Dashboard, Modulseite, Kein Zugang", async ({ page }) => {
    await page.goto(`${APP}/`);
    await expectNoAxeViolations(page);
    await login(page, "mitglied-beide");
    await expect(page).toHaveURL(`${APP}/auswahl`);
    await expectNoAxeViolations(page);
    for (const p of ["/mannheim", "/mannheim/flaechen"]) {
      await page.goto(`${APP}${p}`);
      await expect(page.locator("h1")).toHaveCount(1);
      await expectNoAxeViolations(page);
    }
    await page.goto(`${APP}/gibtsnicht`);
    await expectNoAxeViolations(page);
  });

  test("Seitenkopf: Sprunglink zuerst, Landmarken, aria-current in der Sidebar", async ({ page }) => {
    await page.setViewportSize({ width: 1280, height: 900 });
    await login(page, "mitglied-mannheim", { next: "/mannheim/karte" });
    await page.goto(`${APP}/mannheim/karte`);
    // gestreamter Inhalt wird kurz nach «load» freigegeben
    await expect(page.getByRole("heading", { level: 1, name: "Karte" })).toBeVisible();
    await page.keyboard.press("Tab");
    await expect(page.getByRole("link", { name: "Zum Inhalt springen" })).toBeFocused();
    await expect(page.getByRole("main")).toHaveCount(1);
    await expect(page.getByRole("navigation", { name: "Hauptnavigation" }).getByRole("link", { name: "Karte" })).toHaveAttribute("aria-current", "page");
    await expect(page.locator("html")).toHaveAttribute("lang", "de");
  });
});
