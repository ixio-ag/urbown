// Gemeinsame Hilfen der urbown-Edge-Functions (UB05 Block 3). Nur fetch gegen Kong, keine Fremdpakete.
// Aufruf von der Web-App (Server) mit Authorization: Bearer <Zugriffstoken der Person> und apikey: <anon>.

const SUPABASE_URL = Deno.env.get("SUPABASE_URL") ?? "http://kong:8000";
const ANON = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
const SERVICE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";

export function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json; charset=utf-8", "Cache-Control": "no-store" },
  });
}

/** Fehler mit Status und Meldung für die Oberfläche; field = betroffenes Formularfeld. */
export class HttpError extends Error {
  constructor(public status: number, message: string, public field?: string) {
    super(message);
  }
}

function serviceHeaders(extra: Record<string, string> = {}): Record<string, string> {
  return { apikey: SERVICE, Authorization: `Bearer ${SERVICE}`, "Content-Type": "application/json", ...extra };
}

/** Aufrufende Person über ihr Zugriffstoken (GoTrue prüft Signatur und Ablauf) und Superadmin-Recht prüfen. */
export async function requireSuperadmin(req: Request): Promise<string> {
  const auth = req.headers.get("Authorization") ?? "";
  if (!auth.startsWith("Bearer ")) throw new HttpError(401, "Anmeldung fehlt.");
  const res = await fetch(`${SUPABASE_URL}/auth/v1/user`, { headers: { apikey: ANON, Authorization: auth } });
  if (!res.ok) throw new HttpError(401, "Anmeldung ungültig.");
  const user = (await res.json()) as { id?: string };
  if (!user.id) throw new HttpError(401, "Anmeldung ungültig.");
  const isSa = await rpc<boolean>("admin_is_superadmin", { p_user: user.id });
  if (isSa !== true) throw new HttpError(403, "Nur für urbown.com.");
  return user.id;
}

/** RPC mit der Service-Rolle. Datenbankfehler mit Hinweis «slug_taken» werden zu 409 am Feld Kürzel. */
export async function rpc<T>(fn: string, args: Record<string, unknown>): Promise<T> {
  const res = await fetch(`${SUPABASE_URL}/rest/v1/rpc/${fn}`, { method: "POST", headers: serviceHeaders(), body: JSON.stringify(args) });
  const text = await res.text();
  if (!res.ok) {
    let err: { message?: string; hint?: string; code?: string } = {};
    try {
      err = JSON.parse(text);
    } catch { /* kein JSON */ }
    if (err.hint === "slug_taken" || err.hint === "slug_reserved") throw new HttpError(409, err.message ?? "Kürzel nicht verfügbar.", "slug");
    console.error(`rpc ${fn} ${res.status}: ${err.code ?? ""} ${err.message ?? text.slice(0, 200)}`);
    throw new HttpError(res.status === 403 ? 403 : 500, err.message ?? "Datenbankfehler.");
  }
  return (text ? JSON.parse(text) : null) as T;
}

/** Konto ohne Passwort und ohne Mail anlegen (GoTrue-Admin-API). Gibt die ID zurück. */
export async function createUserWithoutMail(email: string): Promise<string> {
  const res = await fetch(`${SUPABASE_URL}/auth/v1/admin/users`, {
    method: "POST",
    headers: serviceHeaders(),
    body: JSON.stringify({ email, email_confirm: true, user_metadata: { first_name: "", last_name: "" } }),
  });
  const body = (await res.json().catch(() => ({}))) as { id?: string; msg?: string; message?: string };
  if (!res.ok || !body.id) {
    console.error(`create user ${res.status}: ${body.msg ?? body.message ?? ""}`);
    throw new HttpError(500, "Das Konto für die Administration konnte nicht angelegt werden.", "adminEmail");
  }
  return body.id;
}

export async function deleteUser(id: string): Promise<void> {
  await fetch(`${SUPABASE_URL}/auth/v1/admin/users/${id}`, { method: "DELETE", headers: serviceHeaders() });
}

/** Datei im Speicher kopieren (Service-Rolle). */
export async function copyObject(bucket: string, from: string, to: string): Promise<boolean> {
  const res = await fetch(`${SUPABASE_URL}/storage/v1/object/copy`, {
    method: "POST",
    headers: serviceHeaders(),
    body: JSON.stringify({ bucketId: bucket, sourceKey: from, destinationKey: to }),
  });
  if (!res.ok) console.error(`copy ${from} → ${to}: ${res.status}`);
  return res.ok;
}

/** Zeilen ändern (Service-Rolle, umgeht RLS). */
export async function patch(table: string, filter: string, values: Record<string, unknown>): Promise<void> {
  const res = await fetch(`${SUPABASE_URL}/rest/v1/${table}?${filter}`, {
    method: "PATCH",
    headers: serviceHeaders({ Prefer: "return=minimal" }),
    body: JSON.stringify(values),
  });
  if (!res.ok) throw new HttpError(500, "Speichern fehlgeschlagen.");
}

export async function selectOne<T>(table: string, filter: string, columns: string): Promise<T | null> {
  const res = await fetch(`${SUPABASE_URL}/rest/v1/${table}?${filter}&select=${columns}&limit=1`, { headers: serviceHeaders() });
  if (!res.ok) return null;
  const rows = (await res.json()) as T[];
  return rows[0] ?? null;
}

// Eingaben prüfen -----------------------------------------------------------------------------------------------------
export const SLUG_RE = /^[a-z0-9]+(-[a-z0-9]+)*$/;
export const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

export function str(v: unknown, max: number): string {
  return typeof v === "string" ? v.trim().slice(0, max) : "";
}

/** Einheitlicher Rahmen: nur POST, Fehler als JSON { error, field }. */
export function handler(fn: (req: Request) => Promise<Response>) {
  return async (req: Request): Promise<Response> => {
    if (req.method !== "POST") return json({ error: "Nur POST." }, 405);
    try {
      return await fn(req);
    } catch (e) {
      if (e instanceof HttpError) return json({ error: e.message, field: e.field }, e.status);
      console.error(e);
      return json({ error: "Unerwarteter Fehler." }, 500);
    }
  };
}
