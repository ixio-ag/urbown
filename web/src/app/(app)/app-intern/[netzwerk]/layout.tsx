import { notFound } from "next/navigation";
import { Suspense, type ReactNode } from "react";
import { AppShell, SuperadminBar } from "@/components/app/shell";
import type { AppNavProps } from "@/components/app/nav-types";
import { getNetworkContext } from "@/lib/app/network";

/**
 * Netzwerk-Kontext (UB05 2.4, 2.11): Netzwerk über RLS laden, Besuch merken (höchstens alle 30 Min.),
 * Superadmin ohne Mitgliedschaft: Leiste und einmal je Sitzung ein Audit-Eintrag. Zugang prüft proxy.ts vorher.
 */
export default function NetworkLayout({ children, params }: LayoutProps<"/app-intern/[netzwerk]">) {
  return (
    <Suspense fallback={null}>
      <NetworkFrame params={params}>{children}</NetworkFrame>
    </Suspense>
  );
}

async function NetworkFrame({ children, params }: { children: ReactNode; params: Promise<{ netzwerk: string }> }) {
  const { netzwerk } = await params;
  const ctx = await getNetworkContext(netzwerk);
  if (!ctx) notFound();
  const { sb, access, network, membership, isAdmin, asSuperadmin, personName } = ctx;

  if (membership) {
    await sb.rpc("touch_network_visit", { p_network_id: network.id });
  } else if (asSuperadmin) {
    await sb.rpc("log_superadmin_enter", { p_network_id: network.id });
  }

  const nav: AppNavProps = {
    slug: network.slug,
    networkName: network.name,
    options: access.networks.map((n) => ({ slug: n.slug, name: n.name, isAdmin: n.role === "admin" || access.isSuperadmin })),
    showAdmin: isAdmin,
    showSuperadmin: access.isSuperadmin,
    personName,
  };

  return (
    <AppShell nav={nav} superadminBar={asSuperadmin ? <SuperadminBar networkName={network.name} /> : null}>
      {children}
    </AppShell>
  );
}
