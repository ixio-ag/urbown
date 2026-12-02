import "server-only";
import { cache } from "react";
import type { SupabaseClient } from "@supabase/supabase-js";
import { displayName, loadAccess, type Access, type MyNetwork } from "./access";
import { createSupabaseServer } from "./supabase";

export type NetworkRow = {
  id: string;
  slug: string;
  name: string;
  status: "in_vorbereitung" | "aktiv" | "gesperrt";
  org_name: string | null;
  logo_path: string | null;
  website_url: string | null;
  website_label: string;
  cover_path: string | null;
};

export type NetworkContext = {
  sb: SupabaseClient;
  access: Access;
  network: NetworkRow;
  membership: MyNetwork | null;
  /** Admin des Netzwerks oder Superadmin (Verwaltung sichtbar und erreichbar). */
  isAdmin: boolean;
  /** Superadmin ohne eigene Mitgliedschaft (Leiste «Als urbown.com in …»). */
  asSuperadmin: boolean;
  personName: string;
};

/** Netzwerk der Seite über RLS laden (einmal je Anfrage). null = kein Zugang oder unbekannt. */
export const getNetworkContext = cache(async (slug: string): Promise<NetworkContext | null> => {
  const sb = await createSupabaseServer();
  const access = await loadAccess(sb);
  if (!access) return null;
  const { data } = await sb
    .from("networks")
    .select("id, slug, name, status, org_name, logo_path, website_url, website_label, cover_path")
    .eq("slug", slug)
    .maybeSingle();
  if (!data) return null;
  const membership = access.networks.find((n) => n.slug === slug) ?? null;
  if (!membership && !access.isSuperadmin) return null;
  return {
    sb,
    access,
    network: data as NetworkRow,
    membership,
    isAdmin: membership?.role === "admin" || access.isSuperadmin,
    asSuperadmin: !membership && access.isSuperadmin,
    personName: displayName(access.profile, access.user.email ?? "Konto"),
  };
});

/** Seitentitel nach UB02 9.11: «[Bereich] – urbown [Stadt]». */
export function appTitle(area: string, networkName: string | undefined): string {
  return networkName ? `${area} – urbown ${networkName}` : `${area} – urbown`;
}
