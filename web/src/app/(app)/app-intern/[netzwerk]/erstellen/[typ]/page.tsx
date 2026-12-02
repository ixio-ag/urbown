import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { ComingSoon, PageHeader } from "@/components/app/shell";
import { findCreateType } from "@/lib/app/modules";
import { appTitle, getNetworkContext } from "@/lib/app/network";

export async function generateMetadata({ params }: PageProps<"/app-intern/[netzwerk]/erstellen/[typ]">): Promise<Metadata> {
  const { netzwerk, typ } = await params;
  const ctx = await getNetworkContext(netzwerk);
  return { title: { absolute: appTitle(findCreateType(typ)?.title ?? "Erstellen", ctx?.network.name) } };
}

/** Ziel einer Kachel im Sheet «Erstellen» (Platzhalter, die Formulare folgen mit den Modulen). */
export default async function CreatePage({ params }: PageProps<"/app-intern/[netzwerk]/erstellen/[typ]">) {
  const { netzwerk, typ } = await params;
  const type = findCreateType(typ);
  const ctx = await getNetworkContext(netzwerk);
  if (!type || !ctx) notFound();
  return (
    <>
      <PageHeader label={`${ctx.network.name} · Erstellen`} title={type.title} />
      <ComingSoon />
    </>
  );
}
