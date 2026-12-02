import type { Metadata } from "next";
import { NoAccess } from "@/components/app/no-access";

export const metadata: Metadata = { title: { absolute: "Kein Zugang – urbown" } };

/**
 * «Kein Zugang» (UB05 2.3) für alles unter app-intern, das notFound() auslöst (Ziel /kein-zugang aus proxy.ts).
 * Status 404 kommt vom Server; den Inhalt rendert Next 16.4 mit cacheComponents für vorgerenderte Seiten im Browser
 * (Entscheid 30 in docs/claude-code-uebergabe.md).
 */
export default function AppNotFound() {
  return <NoAccess />;
}
