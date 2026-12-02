import fs from "node:fs";
import path from "node:path";
import { expect, type Page } from "@playwright/test";

// Netzwerk-App lokal unter app.localhost:3100. Testkonten aus tests/.test-accounts.json (erzeugt von
// docker/scripts/seed-local.sh, gitignoriert, nie angezeigt).
export const APP = "http://app.localhost:3100";

export type Persona =
  | "superadmin"
  | "admin-mannheim"
  | "moderator-mannheim"
  | "mitglied-mannheim"
  | "mitglied-demo"
  | "mitglied-beide"
  | "mitgliedschaft-gesperrt"
  | "konto-gesperrt"
  | "admin-heidelberg"
  | "mitglied-heidelberg";

type Account = { email: string; password: string; id: string };

let cache: Record<string, Account> | null = null;
function accounts(): Record<string, Account> {
  if (!cache) {
    const file = path.join(import.meta.dirname, "..", ".test-accounts.json");
    if (!fs.existsSync(file)) throw new Error("tests/.test-accounts.json fehlt – zuerst sh docker/scripts/seed-local.sh");
    cache = JSON.parse(fs.readFileSync(file, "utf8")) as Record<string, Account>;
  }
  return cache;
}

export function account(p: Persona): Account {
  const a = accounts()[p];
  if (!a) throw new Error(`Testkonto ${p} fehlt`);
  return a;
}

/** Über die Oberfläche anmelden (E-Mail → Passwort). Optional mit next. Wartet, bis der Login verlassen ist. */
export async function login(page: Page, p: Persona, opts: { next?: string; remember?: boolean } = {}) {
  const a = account(p);
  await page.goto(`${APP}/${opts.next ? `?next=${encodeURIComponent(opts.next)}` : ""}`);
  await page.getByLabel("E-Mail").fill(a.email);
  await page.getByRole("button", { name: "Weiter" }).click();
  await page.getByLabel("Passwort").fill(a.password);
  if (opts.remember === false) await page.getByLabel("Angemeldet bleiben").uncheck();
  await page.getByRole("button", { name: "Anmelden" }).click();
  await expect(page.getByRole("heading", { name: "Passwort eingeben" })).toHaveCount(0, { timeout: 15_000 });
}

export function pathOf(page: Page): string {
  const u = new URL(page.url());
  return u.pathname + u.search;
}
