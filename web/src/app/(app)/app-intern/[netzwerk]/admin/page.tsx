import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { ComingSoon, PageHeader } from "@/components/app/shell";
import { appTitle, getNetworkContext } from "@/lib/app/network";

export async function generateMetadata({ params }: PageProps<"/app-intern/[netzwerk]/admin">): Promise<Metadata> {
  const ctx = await getNetworkContext((await params).netzwerk);
  return { title: { absolute: appTitle(ctx ? `Admin ${ctx.network.name}` : "Admin", ctx?.network.name) } };
}

/** Admin [Stadt] (Platzhalter, UB10). Nur Admins des Netzwerks und Superadmin – serverseitig geprüft (proxy.ts und hier). */
export default async function AdminPage({ params }: PageProps<"/app-intern/[netzwerk]/admin">) {
  const ctx = await getNetworkContext((await params).netzwerk);
  if (!ctx || !ctx.isAdmin) notFound();
  return (
    <>
      <PageHeader label="Verwaltung" title={`Admin ${ctx.network.name}`} />
      <ComingSoon />
    </>
  );
}
