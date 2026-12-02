import Link from "next/link";
import type { ReactNode } from "react";
import { buttonVariants } from "@/components/ui/button";
import { Card, EmptyState } from "@/components/ui/card";
import { cn } from "@/lib/cn";
import { Icon } from "@/components/ui/icons";
import { SkipLink } from "@/components/ui/skip-link";
import { MobileNav } from "./mobile-nav";
import type { AppNavProps } from "./nav-types";
import { Sidebar } from "./sidebar";

/**
 * App-Shell (UB02 7.1, UB05 2.11): Desktop Sidebar 248 px + Inhalt auf paper (max-w-app); Handy Kopfzeile + Tab-Leiste.
 * Sprunglink zuerst, Landmarken header/nav/main, Fokus nicht hinter Kopfzeile oder Tab-Leiste (scroll-padding in .app-shell).
 */
export function AppShell({ nav, superadminBar, children }: { nav: AppNavProps; superadminBar?: ReactNode; children: ReactNode }) {
  return (
    <div className="app-shell flex min-h-dvh">
      <SkipLink />
      <Sidebar {...nav} />
      <div className="flex min-w-0 flex-1 flex-col">
        <MobileNav {...nav} />
        {superadminBar}
        <main id="main" tabIndex={-1} className="band flex-1 pt-6 pb-tabbar outline-none">
          <div className="mx-auto flex w-full max-w-app flex-col gap-6">{children}</div>
        </main>
      </div>
    </div>
  );
}

/** Leiste beim Superadmin-Besuch ohne eigene Mitgliedschaft (UB02 8.13): paper, Linie unten, Mono, kein schwarzer Balken. */
export function SuperadminBar({ networkName }: { networkName: string }) {
  return (
    <div role="region" aria-label="Superadmin" className="band flex min-h-11 items-center justify-between gap-3 border-b border-ink bg-paper font-mono text-sm">
      <span>Als urbown.com in {networkName}</span>
      <Link href="/superadmin" className="inline-flex min-h-11 items-center underline underline-offset-[3px] hover:decoration-2">
        Verlassen
      </Link>
    </div>
  );
}

/** Seitenkopf (UB02 7.1): links Label (Netzwerk/Bereich) + h1 + optionale Einleitung, rechts die Hauptaktion. */
export function PageHeader({ label, title, intro, action }: { label: string; title: ReactNode; intro?: ReactNode; action?: ReactNode }) {
  return (
    <div className="flex flex-col gap-4 md:flex-row md:items-end md:justify-between">
      <div className="flex min-w-0 flex-col gap-1.5">
        <span className="lbl">{label}</span>
        <h1 className="text-h1-sm font-extrabold sm:text-4xl">{title}</h1>
        {intro ? <p className="max-w-[60ch] text-ink-2">{intro}</p> : null}
      </div>
      {action ? <div className="shrink-0 [&>*]:w-full md:[&>*]:w-auto">{action}</div> : null}
    </div>
  );
}

/** Platzhalter für Module, die mit späteren Paketen kommen (UB05 2.11). */
export function ComingSoon() {
  return (
    <Card>
      <EmptyState>Dieser Bereich kommt bald.</EmptyState>
    </Card>
  );
}

/** Netzwerk-Kopf im Dashboard (UB02 8.13, UB05 2.10): Logo max. 48 px, Organisation, Button «Zur Website». */
export function NetworkHeader({
  logoUrl,
  orgName,
  networkName,
  websiteUrl,
  websiteLabel,
}: {
  logoUrl: string | null;
  orgName: string | null;
  networkName: string;
  websiteUrl: string | null;
  websiteLabel: string;
}) {
  const name = orgName || `Netzwerk ${networkName}`;
  return (
    <Card className="flex flex-col gap-4 p-4 sm:flex-row sm:items-center sm:justify-between">
      <div className="flex min-w-0 items-center gap-4">
        {logoUrl ? (
          // Logo der Stadt: kleines, öffentliches Bild aus dem Speicher (kein next/image nötig)
          // eslint-disable-next-line @next/next/no-img-element
          <img src={logoUrl} alt={`Logo ${name}`} className="h-12 max-w-40 shrink-0 bg-white object-contain" />
        ) : null}
        <div className="flex min-w-0 flex-col">
          <span className="lbl">app.urbown.com</span>
          <p className="font-display text-xl font-bold">{name}</p>
        </div>
      </div>
      {websiteUrl ? (
        <a
          href={websiteUrl}
          target="_blank"
          rel="noopener noreferrer"
          aria-label={`${websiteLabel} (öffnet neues Fenster)`}
          className={cn(buttonVariants({ variant: "secondary" }), "self-start sm:self-auto")}
        >
          {websiteLabel}
          <Icon name="external" size={18} />
        </a>
      ) : null}
    </Card>
  );
}
