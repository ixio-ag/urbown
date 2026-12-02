// «Netzwerk klonen» (UB05 2.9). Nur Superadmin. Struktur und Einstellungen über private.copy_network_structure,
// auf Wunsch Organisation, Website und die Dateien von Logo/Titelbild (kopiert, nicht verlinkt). Keine Personendaten.
import { copyObject, handler, HttpError, json, patch, requireSuperadmin, rpc, selectOne, SLUG_RE, str } from "../_shared/urbown.ts";

const BUCKET = "network-branding";

Deno.serve(
  handler(async (req) => {
    const actor = await requireSuperadmin(req);
    const body = (await req.json().catch(() => ({}))) as Record<string, unknown>;

    const source = str(body.sourceId, 36);
    const name = str(body.name, 80);
    const slug = str(body.slug, 40).toLowerCase();
    const contract = str(body.contract, 10) || (slug === "demo" ? "demo" : "pilot");
    const withBranding = body.withBranding === true;

    if (!/^[0-9a-f-]{36}$/.test(source)) throw new HttpError(400, "Quelle fehlt.");
    if (!name) throw new HttpError(400, "Bitte geben Sie den Namen ein.", "name");
    if (slug.length < 3 || slug.length > 40 || !SLUG_RE.test(slug)) {
      throw new HttpError(400, "Kürzel: 3–40 Zeichen, nur a–z, 0–9 und einzelne Bindestriche.", "slug");
    }
    if (!["pilot", "lizenz", "demo"].includes(contract)) throw new HttpError(400, "Bitte wählen Sie den Vertrag.", "contract");

    const state = await rpc<string>("check_slug_service", { p_slug: slug });
    if (state === "reserviert") throw new HttpError(409, "Dieses Kürzel ist reserviert.", "slug");
    if (state === "vergeben") throw new HttpError(409, "Dieses Kürzel ist schon vergeben.", "slug");

    const id = await rpc<string>("admin_clone_network", {
      p_actor: actor,
      p_source: source,
      p_name: name,
      p_slug: slug,
      p_contract: contract,
      p_with_branding: withBranding,
    });

    if (withBranding) {
      const src = await selectOne<{ logo_path: string | null; cover_path: string | null }>("networks", `id=eq.${source}`, "logo_path,cover_path");
      const values: Record<string, string> = {};
      for (const key of ["logo_path", "cover_path"] as const) {
        const from = src?.[key];
        if (!from) continue;
        const to = `${id}/${from.split("/").pop()}`;
        if (await copyObject(BUCKET, from, to)) values[key] = to;
      }
      if (Object.keys(values).length) await patch("networks", `id=eq.${id}`, values);
    }
    return json({ id, slug }, 201);
  }),
);
