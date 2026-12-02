"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import type { ReactNode } from "react";
import { Avatar } from "@/components/ui/avatar";
import { Icon, type IconName } from "@/components/ui/icons";
import { Logo } from "@/components/ui/logo";
import { cn } from "@/lib/cn";
import { MODULES } from "@/lib/app/modules";
import { LogoutForm } from "./logout-form";
import type { AppNavProps } from "./nav-types";
import { NetworkSwitchDesktop } from "./network-switch";

export type NavItem = { href: string; label: string; icon: IconName };

/** Ziele der Navigation in Gruppen (UB02 8.13). Verwaltung nur, wenn der Server sie freigibt. */
export function navGroups({ slug, networkName, showAdmin, showSuperadmin }: AppNavProps): { title: string; items: NavItem[] }[] {
  const groups = [
    {
      title: "Netzwerk",
      items: [
        { href: `/${slug}`, label: "Dashboard", icon: "home" as IconName },
        ...MODULES.filter((m) => m.group === "netzwerk").map((m) => ({ href: `/${slug}/${m.key}`, label: m.label, icon: m.icon })),
      ],
    },
    {
      title: "Persönlich",
      items: MODULES.filter((m) => m.group === "persoenlich").map((m) => ({ href: `/${slug}/${m.key}`, label: m.label, icon: m.icon })),
    },
  ];
  const admin: NavItem[] = [];
  if (showAdmin) admin.push({ href: `/${slug}/admin`, label: `Admin ${networkName}`, icon: "shield" });
  if (showSuperadmin) admin.push({ href: "/superadmin", label: "urbown.com", icon: "globe" });
  if (admin.length) groups.push({ title: "Verwaltung", items: admin });
  return groups;
}

/** Aktiv: genau dieser Pfad oder ein Unterpfad (Dashboard nur exakt). */
export function isActive(pathname: string, href: string, slug: string): boolean {
  if (href === `/${slug}`) return pathname === href;
  return pathname === href || pathname.startsWith(`${href}/`);
}

export function NavLink({ item, active, className, onClick, children }: { item: NavItem; active: boolean; className?: string; onClick?: () => void; children?: ReactNode }) {
  return (
    <Link
      href={item.href}
      aria-current={active ? "page" : undefined}
      onClick={onClick}
      className={cn(
        "flex min-h-10 items-center gap-2.5 rounded-md px-2.5 font-medium no-underline transition-colors duration-150",
        active ? "bg-ink text-white" : "text-ink-2 hover:bg-muted hover:text-ink",
        className,
      )}
    >
      <Icon name={item.icon} size={18} />
      <span className="min-w-0 flex-1">{item.label}</span>
      {children}
    </Link>
  );
}

/** Desktop-Sidebar ab 900 px (UB02 7.1, 8.13): 248 px, weiss, sticky. */
export function Sidebar(props: AppNavProps) {
  const pathname = usePathname();
  const { slug, personName } = props;
  return (
    <aside className="sticky top-0 hidden h-dvh w-[248px] shrink-0 flex-col overflow-auto border-r border-line bg-white lg:flex">
      <div className="flex flex-col gap-3 px-3 pt-5 pb-3">
        <Link href={`/${slug}`} aria-label={`urbown ${props.networkName}, Dashboard`} className="inline-flex min-h-11 items-center self-start px-2.5">
          <Logo variant="web" height={26} />
        </Link>
        <NetworkSwitchDesktop {...props} />
      </div>
      <nav aria-label="Hauptnavigation" className="flex flex-1 flex-col gap-1 px-3 pb-4">
        {navGroups(props).map((g) => (
          <div key={g.title} className="flex flex-col gap-0.5">
            <p id={`nav-${g.title}`} className="lbl px-2.5 pt-3 pb-1 text-ink-3">
              {g.title}
            </p>
            <ul role="list" aria-labelledby={`nav-${g.title}`} className="flex flex-col gap-0.5">
              {g.items.map((item) => (
                <li key={item.href}>
                  <NavLink item={item} active={isActive(pathname, item.href, slug)} />
                </li>
              ))}
            </ul>
          </div>
        ))}
      </nav>
      <div className="flex flex-col gap-1 border-t border-line px-3 py-3">
        <Link
          href={`/${slug}/portfolio`}
          className="flex min-h-11 items-center gap-2.5 rounded-md px-2.5 font-medium no-underline hover:bg-muted"
        >
          <Avatar name={personName} size="sm" />
          <span className="min-w-0 truncate">{personName}</span>
        </Link>
        <LogoutForm />
      </div>
    </aside>
  );
}
