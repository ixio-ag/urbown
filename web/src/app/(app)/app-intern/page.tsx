import type { Metadata } from "next";
import { Suspense } from "react";
import { LoginForm } from "@/components/app/login-form";
import { LoginShell, OutlineWord } from "@/components/app/login-shell";
import { safeNext } from "@/lib/app/access";
import { createSupabaseServer } from "@/lib/app/supabase";

export const metadata: Metadata = { title: { absolute: "Anmelden – urbown" } };

/** Login (app.urbown.com/). Mit ?next=/[kürzel] und aktivem Netzwerk: Zeile «Anmelden bei urbown [Name]» (UB05 2.3). */
export default function LoginPage({ searchParams }: PageProps<"/app-intern">) {
  return (
    <Suspense fallback={null}>
      <Login searchParams={searchParams} />
    </Suspense>
  );
}

async function Login({ searchParams }: Pick<PageProps<"/app-intern">, "searchParams">) {
  const params = await searchParams;
  const next = safeNext(typeof params.next === "string" ? params.next : null);
  const slug = next?.split("/")[1]?.split("?")[0] ?? "";

  let networkName: string | null = null;
  if (/^[a-z0-9-]{3,40}$/.test(slug)) {
    const sb = await createSupabaseServer();
    const { data } = await sb.rpc("get_network_login_info", { p_slug: slug });
    networkName = (data as { name: string }[] | null)?.[0]?.name ?? null;
  }

  return (
    <LoginShell
      title={
        networkName ? (
          <>
            Das Netzwerk der Innenstadt <OutlineWord>{networkName}</OutlineWord>
          </>
        ) : (
          <>
            Das Netzwerk Ihrer <OutlineWord>Innenstadt</OutlineWord>
          </>
        )
      }
      aside={
        <p className="max-w-[44ch] text-ink-2">Eigentümer, Gewerbe und Stadt an einem Ort. Geschlossen, diskret und nur auf Einladung.</p>
      }
    >
      {networkName ? (
        <p role="status" className="self-start border-l-2 border-ink pl-3 text-ink-2">
          Anmelden bei urbown {networkName}
        </p>
      ) : null}
      <LoginForm next={next} />
    </LoginShell>
  );
}
