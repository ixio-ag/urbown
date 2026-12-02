import Link from "next/link";
import { buttonVariants } from "@/components/ui/button";
import { LogoutButton, SimplePage } from "@/components/app/simple-page";

/**
 * «Kein Zugang» (UB05 2.3): eine Seite für alle Fälle (Kürzel unbekannt, gesperrt, in Vorbereitung ohne Admin-Rolle,
 * nicht Mitglied), keine Unterscheidung. proxy.ts schreibt um, Next zeigt
 * (via /app-intern/kein-zugang und app-intern/not-found.tsx) diesen Inhalt mit echtem Status 404.
 */
export function NoAccess() {
  return (
    <div className="min-h-dvh bg-paper text-base lg:text-ui">
      <SimplePage label="Kein Zugang" title="Dieses Netzwerk ist nicht verfügbar">
        <p>Dieses Netzwerk gibt es nicht, oder Sie sind dort nicht Mitglied.</p>
        <div className="flex flex-wrap items-center gap-3">
          <Link href="/" className={buttonVariants({ variant: "primary" })}>
            Zu meinem Netzwerk
          </Link>
          <LogoutButton />
        </div>
      </SimplePage>
    </div>
  );
}
