import type { Metadata } from "next";
import { SimplePage } from "@/components/app/simple-page";

export const metadata: Metadata = { title: { absolute: "Netzwerke – urbown.com" } };

/** Superadmin «urbown.com» (Teil E baut den Reiter «Netzwerke»). Zugang prüft proxy.ts. */
export default function SuperadminPage() {
  return <SimplePage label="urbown.com" title="Netzwerke">{null}</SimplePage>;
}
