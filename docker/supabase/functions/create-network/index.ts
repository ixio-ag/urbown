// «Neue Stadt anlegen» (UB05 2.8). Nur Superadmin.
// 1. Admin-Konto finden oder ohne Passwort und ohne Mail anlegen (GoTrue-Admin-API)
// 2. Netzwerk, Struktur aus der Vorlage, Admin-Mitgliedschaft und Audit-Log in EINER Transaktion (admin_create_network)
// 3. Scheitert Schritt 2, wird ein eben angelegtes Konto wieder entfernt.
import {
  createUserWithoutMail,
  deleteUser,
  EMAIL_RE,
  handler,
  HttpError,
  json,
  requireSuperadmin,
  rpc,
  SLUG_RE,
  str,
} from "../_shared/urbown.ts";

Deno.serve(
  handler(async (req) => {
    const actor = await requireSuperadmin(req);
    const body = (await req.json().catch(() => ({}))) as Record<string, unknown>;

    const name = str(body.name, 80);
    const slug = str(body.slug, 40).toLowerCase();
    const country = str(body.country, 2);
    const currency = str(body.currency, 3) || (country === "CH" ? "CHF" : "EUR");
    const contract = str(body.contract, 10);
    const adminEmail = str(body.adminEmail, 200).toLowerCase();
    const orgName = str(body.orgName, 160);
    const startedYear = Number(body.startedYear) || null;
    const pilot = body.pilot === true;

    if (!name) throw new HttpError(400, "Bitte geben Sie die Stadt ein.", "name");
    if (slug.length < 3 || slug.length > 40 || !SLUG_RE.test(slug)) {
      throw new HttpError(400, "Kürzel: 3–40 Zeichen, nur a–z, 0–9 und einzelne Bindestriche.", "slug");
    }
    if (!["DE", "CH"].includes(country)) throw new HttpError(400, "Bitte wählen Sie das Land.", "country");
    if (!["EUR", "CHF"].includes(currency)) throw new HttpError(400, "Ungültige Währung.", "currency");
    if (!["pilot", "lizenz"].includes(contract)) throw new HttpError(400, "Bitte wählen Sie den Vertrag.", "contract");
    if (!EMAIL_RE.test(adminEmail)) throw new HttpError(400, "Bitte geben Sie eine gültige E-Mail-Adresse ein.", "adminEmail");
    if (startedYear !== null && (startedYear < 1990 || startedYear > 2100)) throw new HttpError(400, "Ungültiges Jahr.", "startedYear");

    const state = await rpc<string>("check_slug_service", { p_slug: slug });
    if (state === "reserviert") throw new HttpError(409, "Dieses Kürzel ist reserviert.", "slug");
    if (state === "vergeben") throw new HttpError(409, "Dieses Kürzel ist schon vergeben.", "slug");

    let adminId = await rpc<string | null>("admin_find_user_id", { p_email: adminEmail });
    const adminIsNew = !adminId;
    if (!adminId) adminId = await createUserWithoutMail(adminEmail);

    try {
      const id = await rpc<string>("admin_create_network", {
        p_actor: actor,
        p_name: name,
        p_slug: slug,
        p_country: country,
        p_currency: currency,
        p_contract: contract,
        p_pilot: pilot,
        p_org_name: orgName || null,
        p_started_year: startedYear,
        p_admin_user: adminId,
        p_admin_is_new: adminIsNew,
      });
      return json({ id, slug, adminIsNew }, 201);
    } catch (e) {
      if (adminIsNew) await deleteUser(adminId);
      throw e;
    }
  }),
);
