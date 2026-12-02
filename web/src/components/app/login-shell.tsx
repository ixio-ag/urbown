import type { ReactNode } from "react";
import { Logo } from "@/components/ui/logo";
import { SkipLink } from "@/components/ui/skip-link";

/**
 * Login-Rahmen (UB02 8.17): ab 900 px zweiteilig – links Weiss mit Logo (Original 40 px), Adresse als Mono-Kasten
 * und grossem Titel mit Konturwort (als Absatz – die h1 trägt der jeweilige Schritt rechts); rechts paper mit dem Formular (max-w-login). Handy: Titel oben, Formular darunter.
 */
export function LoginShell({ title, aside, children }: { title: ReactNode; aside?: ReactNode; children: ReactNode }) {
  return (
    <div className="grid min-h-dvh lg:grid-cols-2">
      <SkipLink />
      <header className="band flex flex-col gap-6 border-b border-line bg-white pt-[max(1.5rem,env(safe-area-inset-top))] pb-8 lg:justify-between lg:border-r lg:border-b-0 lg:py-12">
        <Logo variant="original" height={40} />
        <div className="flex flex-col gap-4 lg:mx-auto lg:w-full lg:max-w-[30rem]">
          <span className="self-start border border-ink px-2.5 py-1 font-mono text-sm">app.urbown.com</span>
          <p className="font-display text-login-sm font-extrabold tracking-tight text-balance lg:text-5xl">{title}</p>
          {aside}
        </div>
        <span className="hidden lbl lg:block">urbown.com · IXIO AG · Zug</span>
      </header>
      <main id="main" tabIndex={-1} className="band grid place-items-center py-10 outline-none lg:py-16">
        <div className="flex w-full max-w-login flex-col gap-6">{children}</div>
      </main>
    </div>
  );
}

/** Konturwort im Login-Titel (ab 30 px, UB02 3.2). */
export function OutlineWord({ children }: { children: ReactNode }) {
  return <span className="text-outline">{children}</span>;
}
