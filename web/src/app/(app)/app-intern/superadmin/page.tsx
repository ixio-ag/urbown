import type { Metadata } from "next";
import Link from "next/link";
import { redirect } from "next/navigation";
import { Suspense } from "react";
import { Card, EmptyState, Stat, StatGrid } from "@/components/ui/card";
import { Logo } from "@/components/ui/logo";
import { SkipLink } from "@/components/ui/skip-link";
import { Tabs } from "@/components/ui/tabs";
import { LogoutForm } from "@/components/app/logout-form";
import { NetworksAdmin, type AdminNetwork } from "@/components/app/networks-admin";
import { PageHeader } from "@/components/app/shell";
import { loadAccess } from "@/lib/app/access";
import { brandingUrl, createSupabaseServer } from "@/lib/app/supabase";

export const metadata: Metadata = { title: { absolute: "Netzwerke – urbown.com" } };

/** Superadmin «urbown.com» (UB05 2.8–2.10): Reiter «Netzwerke»; die übrigen Reiter folgen mit UB08. Zugang prüft proxy.ts. */
export default function SuperadminPage() {
  return (
    <Suspense fallback={null}>
      <Superadmin />
    </Suspense>
  );
}

type NetworkRow = {
  id: string;
  slug: string;
  name: string;
  country: "DE" | "CH";
  contract: "pilot" | "lizenz" | "demo";
  status: "in_vorbereitung" | "aktiv" | "gesperrt";
  pilot_ends_at: string | null;
  org_name: string | null;
  website_url: string | null;
  website_label: string;
  logo_path: string | null;
  cover_path: string | null;
};

async function Superadmin() {
  const sb = await createSupabaseServer();
  const access = await loadAccess(sb);
  if (!access?.isSuperadmin) redirect("/");

  const [{ data: nets }, { data: stats }] = await Promise.all([
    sb
      .from("networks")
      .select("id, slug, name, country, contract, status, pilot_ends_at, org_name, website_url, website_label, logo_path, cover_path")
      .eq("is_template", false)
      .order("name"),
    sb.from("network_stats").select("network_id, members, active_30d"),
  ]);
  const statById = new Map((stats ?? []).map((s) => [s.network_id as string, s as { members: number; active_30d: number }]));
  const networks: AdminNetwork[] = ((nets ?? []) as NetworkRow[]).map((n) => ({
    id: n.id,
    slug: n.slug,
    name: n.name,
    country: n.country,
    contract: n.contract,
    status: n.status,
    pilotEndsAt: n.pilot_ends_at,
    members: Number(statById.get(n.id)?.members ?? 0),
    orgName: n.org_name,
    websiteUrl: n.website_url,
    websiteLabel: n.website_label,
    logoUrl: brandingUrl(n.logo_path),
    coverUrl: brandingUrl(n.cover_path),
  }));
  const totalMembers = networks.reduce((sum, n) => sum + n.members, 0);
  const active30 = (stats ?? []).reduce((sum, s) => sum + Number((s as { active_30d: number }).active_30d ?? 0), 0);
  const later = (
    <Card>
      <EmptyState>Dieser Bereich kommt bald.</EmptyState>
    </Card>
  );

  return (
    <div className="app-shell min-h-dvh">
      <SkipLink />
      <header className="band flex items-center justify-between gap-3 border-b border-line bg-white py-2">
        <Link href="/superadmin" aria-label="urbown.com, Superadmin" className="inline-flex min-h-11 items-center">
          <Logo variant="web" height={26} />
        </Link>
        <div className="flex items-center gap-2">
          {access.networks.length ? (
            <Link href="/auswahl" className="inline-flex min-h-11 items-center px-2 font-medium underline underline-offset-[3px] hover:decoration-2">
              Meine Netzwerke
            </Link>
          ) : null}
          <LogoutForm className="w-auto" />
        </div>
      </header>
      <main id="main" tabIndex={-1} className="band py-6 pb-24 outline-none">
        <div className="mx-auto flex w-full max-w-app flex-col gap-6">
          <PageHeader label="Superadmin" title="urbown.com" intro="Alle Netzwerke, alle User, alle Inhalte." />
          <Tabs
            label="Bereiche urbown.com"
            tabs={[
              {
                id: "netzwerke",
                label: "Netzwerke",
                content: (
                  <div className="flex flex-col gap-5">
                    <StatGrid className="md:grid-cols-3">
                      <Stat label="Netzwerke" value={networks.length} />
                      <Stat label="User gesamt" value={totalMembers} />
                      <Stat label="Aktiv (30 Tage)" value={active30} />
                    </StatGrid>
                    <NetworksAdmin networks={networks} />
                  </div>
                ),
              },
              { id: "user", label: "Alle User", content: later },
              { id: "einladungen", label: "Einladungen", content: later },
              { id: "inhalte", label: "Alle Inhalte", content: later },
              { id: "newsletter", label: "Newsletter", content: later },
            ]}
          />
        </div>
      </main>
    </div>
  );
}
