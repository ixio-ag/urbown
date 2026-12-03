import { execFileSync } from "node:child_process";
import path from "node:path";
import { expect, test } from "@playwright/test";
import { expectNoAxeViolations } from "./helpers";
import { APP, login } from "./app-helpers";

// Superadmin «Netzwerke» (UB05 Teil E). Legt Netzwerke e2e-… im LOKALEN Stack an und räumt sie wieder ab.
test.describe.configure({ mode: "serial" });

const COMPOSE = path.join(import.meta.dirname, "..", "..", "docker", "compose.yml");
function sql(query: string): string {
  return execFileSync("docker", ["compose", "-f", COMPOSE, "exec", "-T", "db", "psql", "-U", "supabase_admin", "-d", "postgres", "-qtAc", query], {
    encoding: "utf8",
    env: { ...process.env, MSYS_NO_PATHCONV: "1" },
  }).trim();
}
const cleanup = () => sql("delete from public.networks where slug like 'e2e-%'; delete from auth.users where email like 'e2e-%@urbown.test';");

// 1 × 1 Pixel PNG (68 Byte)
const PNG = Buffer.from("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==", "base64");

test.beforeAll(cleanup);
test.afterAll(cleanup);

test("Neue Stadt anlegen, Logo & Website, betreten, aktiv setzen (Klicktest mit Zeit)", async ({ page }) => {
  await page.setViewportSize({ width: 1280, height: 900 });
  await login(page, "superadmin");
  await expect(page).toHaveURL(`${APP}/superadmin`);
  await expect(page.getByRole("tab", { name: "Netzwerke" })).toHaveAttribute("aria-selected", "true");
  await expectNoAxeViolations(page);

  const start = Date.now();
  await page.getByRole("button", { name: "Neue Stadt anlegen" }).click();
  const dialog = page.getByRole("dialog", { name: "Neue Stadt anlegen" });
  await expect(dialog).toBeVisible();
  await expectNoAxeViolations(page);

  // Live-Prüfung des Kürzels
  const slug = dialog.getByLabel("Kürzel");
  await slug.fill("admin");
  await expect(dialog.getByText("Dieses Kürzel ist reserviert.")).toBeVisible();
  await slug.fill("mannheim");
  await expect(dialog.getByText("Dieses Kürzel ist schon vergeben.")).toBeVisible();
  await slug.fill("");

  // Vorschlag aus der Stadt (ä → ae), dann eigenes Kürzel
  await dialog.getByLabel("Stadt", { exact: true }).fill("Bad Säckingen");
  await expect(slug).toHaveValue("bad-saeckingen");
  await expect(dialog.getByText("app.urbown.com/bad-saeckingen · Kurzadresse bad-saeckingen.urbown.com")).toBeVisible();
  await dialog.getByLabel("Stadt", { exact: true }).fill("E2E Teststadt");
  await expect(slug).toHaveValue("e2e-teststadt");
  await dialog.getByLabel("Land").selectOption("CH");
  await dialog.getByLabel("E-Mail Stadt-Admin").fill("e2e-stadtadmin@urbown.test");
  await dialog.getByRole("button", { name: "Anlegen", exact: true }).click();
  await expect(page.getByRole("status")).toContainText("Netzwerk angelegt. Jetzt Logo und Website eintragen, dann auf «aktiv» stellen.");

  const table = page.getByRole("region", { name: "Netzwerke" });
  const row = table.getByRole("row").filter({ hasText: "E2E Teststadt" });
  await expect(row).toContainText("app.urbown.com/e2e-teststadt");
  await expect(row).toContainText("in Vorbereitung");
  await expect(row).toContainText("CH");

  // Logo & Website
  await row.getByRole("button", { name: "Logo & Website E2E Teststadt" }).click();
  const brand = page.getByRole("dialog", { name: "Logo & Website · E2E Teststadt" });
  await brand.getByLabel("Name von Netzwerk, Verein oder Organisation").fill("Stadt E2E, Wirtschaftsförderung");
  await brand.locator("input[name=logo]").setInputFiles({ name: "logo.png", mimeType: "image/png", buffer: PNG });
  await expect(brand.getByText("Gewählt: logo.png")).toBeVisible();
  await brand.getByLabel("Website").fill("www.e2e-teststadt.ch");
  await brand.getByLabel("Text auf dem Button").fill("Zur Stadt");
  await brand.getByRole("button", { name: "Speichern", exact: true }).click();
  await expect(page.getByRole("status")).toContainText("Logo und Website gespeichert.");
  const seconds = Math.round((Date.now() - start) / 1000);
  console.log(`Klicktest «Neue Stadt anlegen» inkl. Branding: ${seconds} s (automatisiert)`);
  expect(seconds).toBeLessThan(300);
  expect(sql("select website_url || '|' || website_label || '|' || (logo_path like id::text || '/logo-%.png') from networks where slug = 'e2e-teststadt'")).toBe(
    "https://www.e2e-teststadt.ch/|Zur Stadt|true",
  );

  // Betreten: Dashboard mit Netzwerk-Kopf und Superadmin-Leiste
  await row.getByRole("link", { name: "E2E Teststadt betreten" }).click();
  await expect(page).toHaveURL(`${APP}/e2e-teststadt`);
  await expect(page.getByRole("region", { name: "Superadmin" })).toContainText("Als urbown.com in E2E Teststadt");
  await expect(page.getByRole("img", { name: "Logo Stadt E2E, Wirtschaftsförderung" })).toBeVisible();
  await expect(page.getByRole("link", { name: "Zur Stadt (öffnet neues Fenster)" })).toHaveAttribute("href", "https://www.e2e-teststadt.ch/");
  await expect(page.getByRole("link", { name: "Zur Stadt (öffnet neues Fenster)" })).toHaveAttribute("target", "_blank");

  // Status ändern (Bestätigungsdialog)
  await page.goto(`${APP}/superadmin`);
  await page.getByRole("region", { name: "Netzwerke" }).getByRole("row").filter({ hasText: "E2E Teststadt" }).getByRole("button", { name: "Status ändern: E2E Teststadt" }).click();
  const statusDialog = page.getByRole("alertdialog", { name: "Status von E2E Teststadt ändern?" });
  await expect(statusDialog.getByRole("button", { name: "Abbrechen" })).toBeFocused();
  await statusDialog.getByLabel(/^aktiv/).check();
  await statusDialog.getByRole("button", { name: "Status speichern" }).click();
  await expect(page.getByRole("status")).toContainText("Status von E2E Teststadt: aktiv.");
  expect(sql("select status from networks where slug = 'e2e-teststadt'")).toBe("aktiv");
  expect(sql("select count(*) from private.audit_log a join networks n on n.id = a.network_id where n.slug = 'e2e-teststadt' and a.action = 'netzwerk_status'")).toBe("1");
});

test("Netzwerk klonen: ohne Personendaten, Logo-Datei kopiert", async ({ page }) => {
  await page.setViewportSize({ width: 1280, height: 900 });
  await login(page, "superadmin");
  await page.getByRole("region", { name: "Netzwerke" }).getByRole("row").filter({ hasText: "E2E Teststadt" }).getByRole("button", { name: "E2E Teststadt klonen" }).click();
  const dialog = page.getByRole("dialog", { name: "Netzwerk klonen" });
  await dialog.getByLabel("Name").fill("E2E Klon");
  await expect(dialog.getByLabel("Kürzel")).toHaveValue("e2e-klon");
  await dialog.getByLabel("Logo und Website übernehmen").check();
  await dialog.getByRole("button", { name: "Klonen", exact: true }).click();
  await expect(page.getByRole("status")).toContainText("Netzwerk app.urbown.com/e2e-klon angelegt (in Vorbereitung).");
  expect(
    sql(
      "select (select count(*) from memberships m where m.network_id = n.id) || '|' || (select count(*) from categories c where c.network_id = n.id) || '|' || (n.logo_path like n.id::text || '/logo-%') || '|' || n.website_label from networks n where n.slug = 'e2e-klon'",
    ),
  ).toBe("0|15|true|Zur Stadt");
});

test("Handy: Netzwerke als Kartenliste", async ({ page }) => {
  await page.setViewportSize({ width: 360, height: 800 });
  await login(page, "superadmin");
  const cards = page.getByRole("list", { name: "Netzwerke" });
  await expect(cards).toBeVisible();
  await expect(cards.getByRole("listitem").filter({ hasText: "Mannheim" }).getByRole("link", { name: "Mannheim betreten" })).toBeVisible();
  await expect(page.getByRole("region", { name: "Netzwerke" })).toBeHidden();
  const overflow = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
  expect(overflow).toBe(0);
  await expectNoAxeViolations(page);
});
