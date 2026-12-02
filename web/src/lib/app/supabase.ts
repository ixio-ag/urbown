import "server-only";
import { createServerClient } from "@supabase/ssr";
import type { SupabaseClient } from "@supabase/supabase-js";
import { cookies } from "next/headers";
import { connection } from "next/server";

// Supabase für die Netzwerk-App, nur auf dem Server (Server-Komponenten, Server Actions, Route Handler, proxy.ts).
// Der Browser spricht nie direkt mit Supabase; Logos lädt er über SUPABASE_PUBLIC_URL (öffentlicher Speicher).

/** Cookie «Angemeldet bleiben»: 1 = Sitzungs-Cookies 30 Tage, sonst enden sie mit dem Browser. */
export const REMEMBER_COOKIE = "ub-remember";
const REMEMBER_MAX_AGE = 60 * 60 * 24 * 30;

export function supabaseEnv(): { url: string; anonKey: string } {
  const url = process.env.SUPABASE_URL?.trim();
  const anonKey = process.env.SUPABASE_ANON_KEY?.trim();
  if (!url || !anonKey) {
    throw new Error("SUPABASE_URL und SUPABASE_ANON_KEY fehlen (lokal: sh docker/scripts/link-web-env.sh).");
  }
  return { url, anonKey };
}

type CookieOptions = { maxAge?: number; expires?: Date; [key: string]: unknown };

/** Cookie-Optionen je nach «Angemeldet bleiben» (Sitzungs-Cookie ohne maxAge/expires). */
export function sessionCookieOptions(options: CookieOptions | undefined, remember: boolean, value: string): CookieOptions {
  const base: CookieOptions = { ...options, path: "/", sameSite: "lax", httpOnly: true, secure: process.env.NODE_ENV === "production" };
  if (value === "") return { ...base, maxAge: 0 };
  if (remember) return { ...base, maxAge: REMEMBER_MAX_AGE, expires: undefined };
  return { ...base, maxAge: undefined, expires: undefined };
}

/** Client für Server-Komponenten und Server Actions (Cookies aus next/headers). */
export async function createSupabaseServer(): Promise<SupabaseClient> {
  // Ab hier Anfrage-Zeit (Sitzung, Date.now in supabase-js) – nie im Prerender (cacheComponents)
  await connection();
  const { url, anonKey } = supabaseEnv();
  const store = await cookies();
  const remember = store.get(REMEMBER_COOKIE)?.value === "1";
  return createServerClient(url, anonKey, {
    cookies: {
      getAll: () => store.getAll(),
      setAll: (list) => {
        try {
          for (const { name, value, options } of list) store.set(name, value, sessionCookieOptions(options, remember, value));
        } catch {
          // In Server-Komponenten dürfen keine Cookies gesetzt werden; proxy.ts frischt die Sitzung auf.
        }
      },
    },
  });
}

/** Öffentliche Adresse einer Datei im Speicherbereich network-branding (Logo, Titelbild). */
export function brandingUrl(path: string | null | undefined): string | null {
  if (!path) return null;
  const base = (process.env.SUPABASE_PUBLIC_URL || process.env.SUPABASE_URL || "").replace(/\/+$/, "");
  if (!base) return null;
  return `${base}/storage/v1/object/public/network-branding/${path.split("/").map(encodeURIComponent).join("/")}`;
}
