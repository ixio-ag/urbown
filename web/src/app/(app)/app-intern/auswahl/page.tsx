import type { Metadata } from "next";
import { Suspense } from "react";
import Link from "next/link";
import { redirect } from "next/navigation";
import { Icon } from "@/components/ui/icons";
import { LogoutButton, SimplePage } from "@/components/app/simple-page";
import { loadAccess } from "@/lib/app/access";
import { createSupabaseServer } from "@/lib/app/supabase";

export const metadata: Metadata = { title: { absolute: "Netzwerk wählen – urbown" } };

/** Netzwerk-Auswahl nach dem Login (ab 2 Netzwerken, UB05 2.3, UB02 8.17): grosse klickbare Zeilen, zuletzt besuchtes oben. */
export default function AuswahlPage() {
  return (
    <Suspense fallback={null}>
      <Auswahl />
    </Suspense>
  );
}

async function Auswahl() {
  const sb = await createSupabaseServer();
  const access = await loadAccess(sb);
  if (!access) redirect("/");
  const lastSlug = access.networks.find((n) => n.last_visit_at)?.slug;

  return (
    <SimplePage label="Angemeldet" title="Welches Netzwerk?">
      <p className="text-ink-2">Sie sind Mitglied in mehreren Netzwerken. Wechseln können Sie jederzeit oben links.</p>
      <ul role="list" className="flex flex-col divide-y divide-line rounded-md border border-line bg-white">
        {access.networks.map((n) => (
          <li key={n.id} className="relative flex min-h-16 items-center gap-4 px-4 py-4 hover:bg-hover">
            <div className="flex min-w-0 flex-1 flex-col gap-0.5">
              {n.slug === lastSlug ? <span className="lbl">Zuletzt besucht</span> : null}
              <Link
                href={`/${n.slug}`}
                className="font-display text-2xl font-bold no-underline after:absolute after:inset-0 focus-visible:after:outline-2 focus-visible:after:outline-ink"
              >
                {n.name}
              </Link>
              <span className="font-mono text-sm break-all text-ink-2">app.urbown.com/{n.slug}</span>
            </div>
            <Icon name="chevron-right" size={20} />
          </li>
        ))}
        {access.isSuperadmin ? (
          <li className="relative flex min-h-16 items-center gap-4 px-4 py-4 hover:bg-hover">
            <div className="flex min-w-0 flex-1 flex-col gap-0.5">
              <Link href="/superadmin" className="font-display text-2xl font-bold no-underline after:absolute after:inset-0">
                urbown.com
              </Link>
              <span className="text-sm text-ink-2">Superadmin</span>
            </div>
            <Icon name="chevron-right" size={20} />
          </li>
        ) : null}
      </ul>
      <LogoutButton variant="link" />
    </SimplePage>
  );
}
