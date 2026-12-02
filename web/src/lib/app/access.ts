import "server-only";
import type { SupabaseClient, User } from "@supabase/supabase-js";

// Zugang und Weiterleitung der Netzwerk-App (UB05 2.3–2.5). Wird von proxy.ts (vor dem Rendern) und den Seiten genutzt.
// Rechte entscheidet die Datenbank (RLS, my_networks); hier wird nur ausgewertet, was sie liefert.

export type MyNetwork = {
  id: string;
  slug: string;
  name: string;
  status: "in_vorbereitung" | "aktiv" | "gesperrt";
  logo_path: string | null;
  role: "admin" | "moderator" | "member";
  badge: string;
  last_visit_at: string | null;
};

export type Profile = {
  id: string;
  first_name: string;
  last_name: string;
  company: string;
  is_superadmin: boolean;
  status: "aktiv" | "gesperrt";
};

export type Access = {
  user: User;
  profile: Profile | null;
  networks: MyNetwork[];
  isSuperadmin: boolean;
};

/** Seiten der obersten Ebene (keine Netzwerk-Kürzel; in der Datenbank reserviert). */
export const APP_TOP_ROUTES = new Set(["auswahl", "kein-netzwerk", "superadmin", "abmelden"]);

export async function loadAccess(sb: SupabaseClient): Promise<Access | null> {
  const {
    data: { user },
  } = await sb.auth.getUser();
  if (!user) return null;
  const [nets, prof] = await Promise.all([
    sb.rpc("my_networks"),
    sb.from("profiles").select("id, first_name, last_name, company, is_superadmin, status").eq("id", user.id).maybeSingle(),
  ]);
  const profile = (prof.data as Profile | null) ?? null;
  return {
    user,
    profile,
    networks: (nets.data as MyNetwork[] | null) ?? [],
    isSuperadmin: Boolean(profile?.is_superadmin && profile.status === "aktiv"),
  };
}

/**
 * Nur Pfade der App sind als «next» erlaubt: beginnt mit «/», nicht mit «//» oder «/\», kein Schema,
 * keine Steuerzeichen, nicht der interne Bereich. Sonst null.
 */
export function safeNext(next: string | null | undefined): string | null {
  if (!next || next.length > 300) return null;
  if (!next.startsWith("/") || next.startsWith("//") || next.startsWith("/\\")) return null;
  if (/[\u0000-\u001f\\]/.test(next) || /^\/[^/]*:/.test(next)) return null;
  if (next === "/" || next.startsWith("/app-intern") || next.startsWith("/_next")) return null;
  try {
    const u = new URL(next, "https://app.invalid");
    if (u.origin !== "https://app.invalid") return null;
    return u.pathname + u.search;
  } catch {
    return null;
  }
}

/** Darf die Person diesen App-Pfad sehen? (für «next»; das Netzwerk selbst prüft proxy.ts beim Aufruf erneut) */
export function canSeePath(access: Access, path: string): boolean {
  const [first = "", second = ""] = path.split("?")[0].split("/").filter(Boolean);
  if (first === "" || first === "auswahl" || first === "kein-netzwerk") return true;
  if (first === "superadmin") return access.isSuperadmin;
  if (APP_TOP_ROUTES.has(first)) return false;
  if (access.isSuperadmin) return true;
  const net = access.networks.find((n) => n.slug === first);
  if (!net) return false;
  if (second === "admin") return net.role === "admin";
  return true;
}

/**
 * Ziel nach der Anmeldung (fresh) bzw. beim Besuch von «/» mit Sitzung (UB05 2.3):
 * 1. next (nur App-Pfade, die die Person sehen darf) · beim Besuch: zuletzt besuchtes Netzwerk
 * 2. Superadmin ohne Mitgliedschaft → /superadmin
 * 3. 0 → /kein-netzwerk · 1 → /[kürzel] · 2+ → /auswahl
 */
export function landingPath(access: Access, next: string | null, fresh: boolean): string {
  const target = safeNext(next);
  if (target && canSeePath(access, target)) return target;
  if (!fresh) {
    const last = access.networks.find((n) => n.last_visit_at);
    if (last) return `/${last.slug}`;
  }
  if (access.isSuperadmin && access.networks.length === 0) return "/superadmin";
  if (access.networks.length === 0) return "/kein-netzwerk";
  if (access.networks.length === 1) return `/${access.networks[0].slug}`;
  return "/auswahl";
}

export function displayName(profile: Pick<Profile, "first_name" | "last_name"> | null, fallback: string): string {
  const name = [profile?.first_name, profile?.last_name].filter(Boolean).join(" ").trim();
  return name || fallback;
}
