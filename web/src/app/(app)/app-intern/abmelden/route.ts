import { cookies } from "next/headers";
import { NextResponse } from "next/server";
import { createSupabaseServer, REMEMBER_COOKIE } from "@/lib/app/supabase";

/** Abmelden (UB05 2.3): nur POST, Sitzung beenden, zurück auf app…/ (303, damit der Browser GET macht). */
export async function POST() {
  const sb = await createSupabaseServer();
  await sb.auth.signOut();
  (await cookies()).delete(REMEMBER_COOKIE);
  // relative Adresse: bleibt auf dem App-Host, ohne Kopfzeilen auszuwerten
  return new NextResponse(null, { status: 303, headers: { Location: "/", "Cache-Control": "no-store" } });
}
