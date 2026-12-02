"use server";

import { cookies } from "next/headers";
import { redirect } from "next/navigation";
import { landingPath, loadAccess } from "@/lib/app/access";
import { createSupabaseServer, REMEMBER_COOKIE } from "@/lib/app/supabase";

// VORLÄUFIGER LOGIN (UB05 Block 3, UB02 8.17): E-Mail → Passwort, ohne 6-stelligen Code und ohne 2FA.
// Wird in UB06 durch den eigentlichen Login ersetzt (Code für übernommene Konten, Passwort vergessen, 2FA).

export type LoginState = {
  step: "email" | "passwort";
  email?: string;
  error?: string;
  /** Wechselt bei jeder Antwort (Fokus setzen). */
  nonce?: number;
};

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const WRONG = "E-Mail oder Passwort stimmen nicht.";

function readNext(formData: FormData): string | null {
  const v = formData.get("next");
  return typeof v === "string" ? v : null;
}

/** Schritt 1: nur Format prüfen. Auch unbekannte Adressen gehen in den Passwort-Schritt (verrät keine Konten). */
export async function loginEmail(_prev: LoginState, formData: FormData): Promise<LoginState> {
  const email = String(formData.get("email") ?? "").trim().toLowerCase();
  const nonce = Date.now();
  if (!email) return { step: "email", error: "Bitte geben Sie Ihre E-Mail-Adresse ein.", nonce };
  if (!EMAIL_RE.test(email) || email.length > 200) {
    return { step: "email", email, error: "Bitte geben Sie eine gültige E-Mail-Adresse ein.", nonce };
  }
  return { step: "passwort", email, nonce };
}

/** Schritt 2: anmelden, «Angemeldet bleiben» merken, Ziel nach UB05 2.3 (frischer Login). */
export async function loginPassword(_prev: LoginState, formData: FormData): Promise<LoginState> {
  const email = String(formData.get("email") ?? "").trim().toLowerCase();
  const password = String(formData.get("password") ?? "");
  const remember = formData.get("remember") === "on";
  const nonce = Date.now();
  if (formData.get("back") === "1") return { step: "email", email, nonce };
  if (!EMAIL_RE.test(email)) return { step: "email", email, nonce };
  if (!password) return { step: "passwort", email, error: "Bitte geben Sie Ihr Passwort ein.", nonce };

  // Zuerst die Wahl setzen, damit die Sitzungs-Cookies mit der richtigen Dauer geschrieben werden
  const store = await cookies();
  store.set(REMEMBER_COOKIE, remember ? "1" : "0", {
    path: "/",
    sameSite: "lax",
    httpOnly: true,
    secure: process.env.NODE_ENV === "production",
    ...(remember ? { maxAge: 60 * 60 * 24 * 30 } : {}),
  });

  const sb = await createSupabaseServer();
  const { error } = await sb.auth.signInWithPassword({ email, password });
  if (error) {
    // Neutral, auch bei gesperrten oder unbekannten Konten
    return { step: "passwort", email, error: WRONG, nonce };
  }
  const access = await loadAccess(sb);
  if (!access) return { step: "passwort", email, error: WRONG, nonce };
  if (access.profile?.status === "gesperrt") {
    await sb.auth.signOut();
    return { step: "passwort", email, error: WRONG, nonce };
  }
  redirect(landingPath(access, readNext(formData), true));
}

/** Ein Einstieg für beide Schritte (ein Formular-Zustand, funktioniert auch ohne JavaScript). */
export async function loginAction(prev: LoginState, formData: FormData): Promise<LoginState> {
  return formData.get("step") === "passwort" ? loginPassword(prev, formData) : loginEmail(prev, formData);
}
