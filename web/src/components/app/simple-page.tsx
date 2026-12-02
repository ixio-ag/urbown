import Link from "next/link";
import type { ReactNode } from "react";
import { buttonVariants } from "@/components/ui/button";
import { Logo } from "@/components/ui/logo";
import { cn } from "@/lib/cn";
import { SkipLink } from "@/components/ui/skip-link";

/** Einfache App-Seite ohne Netzwerk (Auswahl, kein Netzwerk, kein Zugang): Logo oben, Inhalt max-w-login. */
export function SimplePage({ label, title, children }: { label: string; title: ReactNode; children: ReactNode }) {
  return (
    <>
      <SkipLink />
      <header className="band border-b border-line bg-white py-3">
        <Link href="/" aria-label="urbown, zum Login" className="inline-flex min-h-11 items-center">
          <Logo variant="web" height={26} />
        </Link>
      </header>
      <main id="main" tabIndex={-1} className="band py-10 outline-none lg:py-16">
        <div className="mx-auto flex w-full max-w-modal flex-col gap-6">
          <div className="flex flex-col gap-2">
            <span className="lbl">{label}</span>
            <h1 className="text-h1-sm font-extrabold sm:text-4xl">{title}</h1>
          </div>
          {children}
        </div>
      </main>
    </>
  );
}

/** Abmelden als POST-Formular (UB05 2.3). */
export function LogoutButton({ variant = "secondary" }: { variant?: "secondary" | "link" }) {
  return (
    <form action="/abmelden" method="post">
      <button type="submit" className={cn(buttonVariants({ variant }), "cursor-pointer", variant === "link" && "px-0")}>
        Abmelden
      </button>
    </form>
  );
}
