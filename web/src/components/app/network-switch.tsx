"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { useId, useState } from "react";
import { Icon } from "@/components/ui/icons";
import { cn } from "@/lib/cn";
import { switchTarget } from "@/lib/app/modules";
import type { AppNavProps } from "./nav-types";

type ListProps = Pick<AppNavProps, "slug" | "options" | "showSuperadmin"> & { onNavigate?: () => void; className?: string };

/**
 * Liste der Netzwerke als Links (UB05 2.4): kein select, das beim Ändern sofort navigiert (WCAG 3.2.2).
 * Ziel = gleiches Modul im anderen Netzwerk, «admin» nur mit Recht. Aktives mit aria-current und Haken.
 */
export function NetworkList({ slug, options, showSuperadmin, onNavigate, className }: ListProps) {
  const pathname = usePathname();
  return (
    <ul role="list" className={cn("flex flex-col", className)}>
      {options.map((o) => {
        const active = o.slug === slug;
        return (
          <li key={o.slug}>
            <Link
              href={active ? pathname : switchTarget(pathname, o.slug, o.isAdmin)}
              aria-current={active ? "page" : undefined}
              onClick={onNavigate}
              className={cn(
                "flex min-h-11 items-center gap-2.5 rounded-md px-2.5 font-medium no-underline hover:bg-muted",
                active ? "text-ink" : "text-ink-2",
              )}
            >
              <span className="min-w-0 flex-1 truncate">{o.name}</span>
              {active ? <Icon name="check" size={18} /> : null}
              {active ? <span className="sr-only">(aktuell)</span> : null}
            </Link>
          </li>
        );
      })}
      {showSuperadmin ? (
        <li>
          <Link
            href="/superadmin"
            onClick={onNavigate}
            className="flex min-h-11 items-center gap-2.5 rounded-md px-2.5 font-medium text-ink-2 no-underline hover:bg-muted"
          >
            <Icon name="globe" size={18} />
            urbown.com
          </Link>
        </li>
      ) : null}
    </ul>
  );
}

/** Desktop-Sidebar: Netzwerkname in Mono; ab 2 Zielen ein Button, der die Liste aufklappt (Disclosure). */
export function NetworkSwitchDesktop({ slug, networkName, options, showSuperadmin }: AppNavProps) {
  const [open, setOpen] = useState(false);
  const listId = useId();
  const count = options.filter((o) => o.slug !== slug).length + (showSuperadmin ? 1 : 0);
  if (count === 0) {
    return <p className="px-2.5 font-mono text-sm break-all text-ink-2">app.urbown.com/{slug}</p>;
  }
  return (
    <div className="flex flex-col gap-1">
      <button
        type="button"
        aria-expanded={open}
        aria-controls={listId}
        onClick={() => setOpen((v) => !v)}
        className="flex min-h-11 w-full cursor-pointer items-center justify-between gap-2 rounded-md border border-line bg-white px-2.5 text-left font-mono text-sm hover:border-ink"
      >
        <span className="min-w-0 truncate">
          <span className="sr-only">Netzwerk: </span>
          {networkName}
        </span>
        <Icon name="chevron-down" size={18} className={cn("transition-transform duration-150", open && "rotate-180")} />
        <span className="sr-only">, wechseln</span>
      </button>
      <div id={listId} hidden={!open} className="rounded-md border border-line bg-white p-1">
        <NetworkList slug={slug} options={options} showSuperadmin={showSuperadmin} onNavigate={() => setOpen(false)} />
      </div>
    </div>
  );
}
