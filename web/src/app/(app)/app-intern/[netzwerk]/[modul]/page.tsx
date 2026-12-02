import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { ComingSoon, PageHeader } from "@/components/app/shell";
import { findModule } from "@/lib/app/modules";
import { appTitle, getNetworkContext } from "@/lib/app/network";

export async function generateMetadata({ params }: PageProps<"/app-intern/[netzwerk]/[modul]">): Promise<Metadata> {
  const { netzwerk, modul } = await params;
  const mod = findModule(modul);
  const ctx = await getNetworkContext(netzwerk);
  return { title: { absolute: appTitle(mod?.label ?? "Nicht gefunden", ctx?.network.name) } };
}

/** Modul als Platzhalter (UB05 2.11): Seitenkopf und leerer Zustand. Inhalte folgen ab UB11. */
export default async function ModulePage({ params }: PageProps<"/app-intern/[netzwerk]/[modul]">) {
  const { netzwerk, modul } = await params;
  const mod = findModule(modul);
  const ctx = await getNetworkContext(netzwerk);
  if (!mod || !ctx) notFound();
  return (
    <>
      <PageHeader label={ctx.network.name} title={mod.label} />
      <ComingSoon />
    </>
  );
}
