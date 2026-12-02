import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { ComingSoon, NetworkHeader, PageHeader } from "@/components/app/shell";
import { appTitle, getNetworkContext } from "@/lib/app/network";
import { brandingUrl } from "@/lib/app/supabase";

export async function generateMetadata({ params }: PageProps<"/app-intern/[netzwerk]">): Promise<Metadata> {
  const ctx = await getNetworkContext((await params).netzwerk);
  return { title: { absolute: appTitle("Dashboard", ctx?.network.name) } };
}

/** Dashboard (UB05 2.11): Netzwerk-Kopf mit Branding, darunter der Platzhalter. */
export default async function DashboardPage({ params }: PageProps<"/app-intern/[netzwerk]">) {
  const ctx = await getNetworkContext((await params).netzwerk);
  if (!ctx) notFound();
  const { network } = ctx;
  return (
    <>
      <PageHeader label={network.name} title="Dashboard" />
      <NetworkHeader
        logoUrl={brandingUrl(network.logo_path)}
        orgName={network.org_name}
        networkName={network.name}
        websiteUrl={network.website_url}
        websiteLabel={network.website_label}
      />
      <ComingSoon />
    </>
  );
}
