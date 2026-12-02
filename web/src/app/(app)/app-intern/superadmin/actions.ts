"use server";

import { revalidatePath } from "next/cache";
import { createSupabaseServer, supabaseEnv } from "@/lib/app/supabase";

// Superadmin «Netzwerke» (UB05 2.8–2.10). Rechte prüft die Datenbank bzw. die Edge Function (nur Superadmin);
// diese Aktionen sammeln nur die Eingaben und geben Meldungen am Feld zurück.

export type FieldErrors = Partial<Record<string, string>>;
export type ActionState = { ok?: boolean; message?: string; errors?: FieldErrors; slug?: string; nonce?: number };

const SLUG_RE = /^[a-z0-9]+(-[a-z0-9]+)*$/;
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

function s(form: FormData, key: string, max = 200): string {
  const v = form.get(key);
  return typeof v === "string" ? v.trim().slice(0, max) : "";
}

/** Edge Function mit dem Zugriffstoken der angemeldeten Person aufrufen. */
async function callFunction(name: string, body: unknown): Promise<{ status: number; data: { error?: string; field?: string; slug?: string } }> {
  const sb = await createSupabaseServer();
  const {
    data: { session },
  } = await sb.auth.getSession();
  if (!session) return { status: 401, data: { error: "Bitte melden Sie sich neu an." } };
  const { url, anonKey } = supabaseEnv();
  const res = await fetch(`${url}/functions/v1/${name}`, {
    method: "POST",
    headers: { apikey: anonKey, Authorization: `Bearer ${session.access_token}`, "Content-Type": "application/json" },
    body: JSON.stringify(body),
    cache: "no-store",
  });
  const data = (await res.json().catch(() => ({}))) as { error?: string; field?: string; slug?: string };
  return { status: res.status, data };
}

function fromFunction(status: number, data: { error?: string; field?: string }, nonce: number): ActionState {
  const message = data.error ?? "Das hat leider nicht geklappt. Bitte versuchen Sie es nochmals.";
  if (data.field) return { ok: false, errors: { [data.field]: message }, nonce };
  return { ok: false, message: status === 403 ? "Nur für urbown.com." : message, nonce };
}

/** Live-Prüfung des Kürzels: frei | vergeben | reserviert | ungueltig */
export async function checkSlugAction(slug: string): Promise<string> {
  const sb = await createSupabaseServer();
  const { data, error } = await sb.rpc("check_network_slug", { p_slug: slug.trim().toLowerCase() });
  return error ? "fehler" : String(data);
}

/** «Neue Stadt anlegen» → Edge Function create-network */
export async function createNetworkAction(_prev: ActionState, form: FormData): Promise<ActionState> {
  const nonce = Date.now();
  const name = s(form, "name", 80);
  const slug = s(form, "slug", 40).toLowerCase();
  const country = s(form, "country", 2);
  const contract = s(form, "contract", 10);
  const adminEmail = s(form, "adminEmail").toLowerCase();
  const currency = s(form, "currency", 3);
  const orgName = s(form, "orgName", 160);
  const startedYear = s(form, "startedYear", 4);

  const errors: FieldErrors = {};
  if (!name) errors.name = "Bitte geben Sie die Stadt ein.";
  if (slug.length < 3 || slug.length > 40 || !SLUG_RE.test(slug)) errors.slug = "Kürzel: 3–40 Zeichen, nur a–z, 0–9 und einzelne Bindestriche.";
  if (!["DE", "CH"].includes(country)) errors.country = "Bitte wählen Sie das Land.";
  if (!["pilot", "lizenz"].includes(contract)) errors.contract = "Bitte wählen Sie den Vertrag.";
  if (!EMAIL_RE.test(adminEmail)) errors.adminEmail = "Bitte geben Sie eine gültige E-Mail-Adresse ein.";
  if (startedYear && !/^(19|20)\d\d$/.test(startedYear)) errors.startedYear = "Bitte als Jahr mit vier Ziffern, z. B. 2022.";
  if (Object.keys(errors).length) return { ok: false, errors, nonce };

  const { status, data } = await callFunction("create-network", {
    name,
    slug,
    country,
    currency: currency || (country === "CH" ? "CHF" : "EUR"),
    contract,
    adminEmail,
    pilot: form.get("pilot") === "on",
    orgName,
    startedYear: startedYear ? Number(startedYear) : null,
  });
  if (status !== 201) return fromFunction(status, data, nonce);
  revalidatePath("/app-intern/superadmin");
  return { ok: true, slug, message: "Netzwerk angelegt. Jetzt Logo und Website eintragen, dann auf «aktiv» stellen.", nonce };
}

/** «Netzwerk klonen» → Edge Function clone-network */
export async function cloneNetworkAction(_prev: ActionState, form: FormData): Promise<ActionState> {
  const nonce = Date.now();
  const sourceId = s(form, "sourceId", 36);
  const name = s(form, "name", 80);
  const slug = s(form, "slug", 40).toLowerCase();
  const contract = s(form, "contract", 10);
  const errors: FieldErrors = {};
  if (!name) errors.name = "Bitte geben Sie den Namen ein.";
  if (slug.length < 3 || slug.length > 40 || !SLUG_RE.test(slug)) errors.slug = "Kürzel: 3–40 Zeichen, nur a–z, 0–9 und einzelne Bindestriche.";
  if (!["pilot", "lizenz", "demo"].includes(contract)) errors.contract = "Bitte wählen Sie den Vertrag.";
  if (Object.keys(errors).length) return { ok: false, errors, nonce };

  const { status, data } = await callFunction("clone-network", {
    sourceId,
    name,
    slug,
    contract,
    withBranding: form.get("withBranding") === "on",
  });
  if (status !== 201) return fromFunction(status, data, nonce);
  revalidatePath("/app-intern/superadmin");
  return { ok: true, slug, message: `Netzwerk app.urbown.com/${slug} angelegt (in Vorbereitung).`, nonce };
}

/** Status ändern (Bestätigungsdialog in der Oberfläche) */
export async function setStatusAction(networkId: string, status: string): Promise<ActionState> {
  const sb = await createSupabaseServer();
  const { error } = await sb.rpc("set_network_status", { p_network_id: networkId, p_status: status });
  if (error) return { ok: false, message: error.message, nonce: Date.now() };
  revalidatePath("/app-intern/superadmin");
  return { ok: true, message: "Status gespeichert.", nonce: Date.now() };
}

// Logo & Website (2.10) ---------------------------------------------------------------------------------------------
const LOGO_TYPES: Record<string, string> = { "image/png": "png", "image/jpeg": "jpg", "image/webp": "webp" };
const COVER_TYPES: Record<string, string> = { "image/jpeg": "jpg", "image/webp": "webp" };
const LOGO_MAX = 1.5 * 1024 * 1024;
const COVER_MAX = 5 * 1024 * 1024;

/** Website-Adresse: «https://» ergänzen, nur https zulassen. */
function normalizeWebsite(raw: string): string | null {
  if (!raw) return "";
  const v = /^https?:\/\//i.test(raw) ? raw.replace(/^http:\/\//i, "https://") : `https://${raw}`;
  try {
    const u = new URL(v);
    if (u.protocol !== "https:" || !u.hostname.includes(".")) return null;
    return u.toString();
  } catch {
    return null;
  }
}

export async function saveBrandingAction(_prev: ActionState, form: FormData): Promise<ActionState> {
  const nonce = Date.now();
  const networkId = s(form, "networkId", 36);
  const orgName = s(form, "orgName", 160);
  const website = normalizeWebsite(s(form, "website", 500));
  const label = s(form, "websiteLabel", 60) || "Zur Website";
  const logo = form.get("logo");
  const cover = form.get("cover");

  const errors: FieldErrors = {};
  if (website === null) errors.website = "Bitte geben Sie eine gültige Adresse ein, z. B. https://www.stadt.de.";
  if (label.length > 30) errors.websiteLabel = "Höchstens 30 Zeichen.";
  if (logo instanceof File && logo.size > 0) {
    if (!LOGO_TYPES[logo.type]) errors.logo = "Logo bitte als PNG, JPG oder WebP.";
    else if (logo.size > LOGO_MAX) errors.logo = "Das Logo ist grösser als 1,5 MB.";
  }
  if (cover instanceof File && cover.size > 0) {
    if (!COVER_TYPES[cover.type]) errors.cover = "Titelbild bitte als JPG oder WebP.";
    else if (cover.size > COVER_MAX) errors.cover = "Das Titelbild ist grösser als 5 MB.";
  }
  if (Object.keys(errors).length) return { ok: false, errors, nonce };

  const sb = await createSupabaseServer();
  const { data: current } = await sb.from("networks").select("logo_path, cover_path").eq("id", networkId).maybeSingle();
  if (!current) return { ok: false, message: "Netzwerk nicht gefunden.", nonce };

  const update: Record<string, string | null> = { org_name: orgName || null, website_url: website || null, website_label: label };
  const remove: string[] = [];
  const stamp = Date.now().toString(36);

  for (const [key, file, types, column] of [
    ["logo", logo, LOGO_TYPES, "logo_path"],
    ["cover", cover, COVER_TYPES, "cover_path"],
  ] as const) {
    const old = current[column] as string | null;
    if (file instanceof File && file.size > 0) {
      const path = `${networkId}/${key}-${stamp}.${types[file.type]}`;
      const { error } = await sb.storage.from("network-branding").upload(path, file, { contentType: file.type, upsert: false });
      if (error) return { ok: false, errors: { [key]: "Hochladen fehlgeschlagen. Bitte versuchen Sie es nochmals." }, nonce };
      update[column] = path;
      if (old) remove.push(old);
    } else if (form.get(`${key}Remove`) === "1" && old) {
      update[column] = null;
      remove.push(old);
    }
  }

  const { error } = await sb.from("networks").update(update).eq("id", networkId);
  if (error) return { ok: false, message: "Speichern fehlgeschlagen.", nonce };
  if (remove.length) await sb.storage.from("network-branding").remove(remove);
  revalidatePath("/app-intern/superadmin");
  return { ok: true, message: "Logo und Website gespeichert.", nonce };
}
