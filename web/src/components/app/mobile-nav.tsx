"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { useState } from "react";
import { Avatar } from "@/components/ui/avatar";
import { Dialog } from "@/components/ui/dialog";
import { Icon, type IconName } from "@/components/ui/icons";
import { Logo } from "@/components/ui/logo";
import { cn } from "@/lib/cn";
import { CREATE_TYPES } from "@/lib/app/modules";
import { LogoutForm } from "./logout-form";
import type { AppNavProps } from "./nav-types";
import { NetworkList } from "./network-switch";
import { isActive, navGroups, NavLink } from "./sidebar";

type Sheet = null | "erstellen" | "menu" | "netzwerk";

/**
 * Handy unter 900 px (UB02 8.13): Kopfzeile (Logo 24 px · Netzwerkname/Wechsel · Avatar → Mein Portfolio) und
 * Tab-Leiste Start · Flächen · Erstellen · Nachrichten · Menü. Sheets mit nativem <dialog> (Fokus bleibt im Sheet, Esc).
 */
export function MobileNav(props: AppNavProps) {
  const { slug, networkName, options, showSuperadmin, personName } = props;
  const pathname = usePathname();
  const [sheet, setSheet] = useState<Sheet>(null);
  const close = () => setSheet(null);
  const canSwitch = options.filter((o) => o.slug !== slug).length + (showSuperadmin ? 1 : 0) > 0;

  // «Menü» enthält alle Ziele ausser denen der Tab-Leiste
  const inTabBar = new Set([`/${slug}`, `/${slug}/flaechen`, `/${slug}/nachrichten`]);
  const menuGroups = navGroups(props)
    .map((g) => ({ ...g, items: g.items.filter((i) => !inTabBar.has(i.href)) }))
    .filter((g) => g.items.length > 0);

  return (
    <>
      <header className="band sticky top-0 z-(--z-mobtop) flex items-center justify-between gap-3 border-b border-line bg-white pt-[max(0.625rem,env(safe-area-inset-top))] pb-2.5 lg:hidden">
        <Link href={`/${slug}`} aria-label={`urbown ${networkName}, Dashboard`} className="inline-flex min-h-11 shrink-0 items-center">
          <Logo variant="web" height={24} />
        </Link>
        {canSwitch ? (
          <button
            type="button"
            aria-haspopup="dialog"
            onClick={() => setSheet("netzwerk")}
            className="flex min-h-11 min-w-0 cursor-pointer items-center gap-1 px-1 font-mono text-sm"
          >
            <span className="truncate">
              <span className="sr-only">Netzwerk: </span>
              {networkName}
            </span>
            <Icon name="chevron-down" size={18} />
            <span className="sr-only">, wechseln</span>
          </button>
        ) : (
          <span className="min-w-0 truncate font-mono text-sm">{networkName}</span>
        )}
        <Link href={`/${slug}/portfolio`} aria-label={`Mein Portfolio (${personName})`} className="hit inline-grid shrink-0 place-items-center">
          <Avatar name={personName} size="sm" />
        </Link>
      </header>

      <nav
        aria-label="Navigation Handy"
        className="fixed inset-x-0 bottom-0 z-(--z-tabbar) border-t border-ink bg-white pr-[env(safe-area-inset-right)] pb-[env(safe-area-inset-bottom)] pl-[env(safe-area-inset-left)] lg:hidden"
      >
        <ul role="list" className="grid grid-cols-5">
          <TabLink href={`/${slug}`} label="Start" icon="home" active={pathname === `/${slug}`} />
          <TabLink href={`/${slug}/flaechen`} label="Flächen" icon="store" active={isActive(pathname, `/${slug}/flaechen`, slug)} />
          <li>
            <button
              type="button"
              aria-haspopup="dialog"
              onClick={() => setSheet("erstellen")}
              className="flex min-h-14 w-full cursor-pointer flex-col items-center justify-center gap-0.5 text-xs text-ink-2"
            >
              <span aria-hidden="true" className="grid size-9 place-items-center rounded-full bg-ink text-white">
                <Icon name="plus" size={22} />
              </span>
              Erstellen
            </button>
          </li>
          <TabLink href={`/${slug}/nachrichten`} label="Nachrichten" icon="msg" active={isActive(pathname, `/${slug}/nachrichten`, slug)} />
          <li>
            <button
              type="button"
              aria-haspopup="dialog"
              onClick={() => setSheet("menu")}
              className="flex min-h-14 w-full cursor-pointer flex-col items-center justify-center gap-0.5 text-xs text-ink-2"
            >
              <Icon name="menu" size={22} />
              Menü
            </button>
          </li>
        </ul>
      </nav>

      <Dialog open={sheet === "erstellen"} onClose={close} title="Erstellen">
        <ul role="list" className="grid grid-cols-3 gap-2">
          {CREATE_TYPES.map((t) => (
            <li key={t.key}>
              <Link
                href={`/${slug}/erstellen/${t.key}`}
                onClick={close}
                className="flex min-h-[5.5rem] flex-col items-center justify-center gap-1.5 rounded-md border border-line p-2 text-center text-sm no-underline hover:border-ink focus-visible:border-ink"
              >
                <Icon name={t.icon} size={24} />
                {t.label}
              </Link>
            </li>
          ))}
        </ul>
      </Dialog>

      <Dialog open={sheet === "menu"} onClose={close} title="Menü">
        {menuGroups.map((g, i) => (
          <div key={g.title} className="flex flex-col gap-0.5">
            <p id={`menu-gruppe-${i}`} className="lbl px-2.5 pt-1 pb-1 text-ink-3">
              {g.title}
            </p>
            <ul role="list" aria-labelledby={`menu-gruppe-${i}`} className="flex flex-col gap-0.5">
              {g.items.map((item) => (
                <li key={item.href}>
                  <NavLink item={item} active={isActive(pathname, item.href, slug)} onClick={close} className="min-h-12" />
                </li>
              ))}
            </ul>
          </div>
        ))}
        {canSwitch ? (
          <div className="flex flex-col gap-0.5 border-t border-line pt-3">
            <p id="menu-netzwerke" className="lbl px-2.5 pb-1 text-ink-3">
              Netzwerk wechseln
            </p>
            <NetworkList slug={slug} options={options} showSuperadmin={showSuperadmin} onNavigate={close} />
          </div>
        ) : null}
        <div className="border-t border-line pt-3">
          <LogoutForm className="min-h-12" />
        </div>
      </Dialog>

      <Dialog open={sheet === "netzwerk"} onClose={close} title="Netzwerk wechseln">
        <NetworkList slug={slug} options={options} showSuperadmin={showSuperadmin} onNavigate={close} />
      </Dialog>
    </>
  );
}

function TabLink({ href, label, icon, active }: { href: string; label: string; icon: IconName; active: boolean }) {
  return (
    <li>
      <Link
        href={href}
        aria-current={active ? "page" : undefined}
        className={cn(
          "relative flex min-h-14 flex-col items-center justify-center gap-0.5 text-xs no-underline",
          active ? "font-semibold text-ink before:absolute before:inset-x-3 before:top-0 before:h-0.5 before:bg-ink" : "text-ink-2",
        )}
      >
        <Icon name={icon} size={22} />
        {label}
      </Link>
    </li>
  );
}
