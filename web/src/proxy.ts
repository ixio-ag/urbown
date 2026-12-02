import { createServerClient } from "@supabase/ssr";
import { NextResponse, type NextRequest } from "next/server";
import { isAnliegen } from "@/content/contact";
import { APP_TOP_ROUTES, landingPath, loadAccess, type Access } from "@/lib/app/access";
import { findCreateType, findModule } from "@/lib/app/modules";
import { REMEMBER_COOKIE, sessionCookieOptions, supabaseEnv } from "@/lib/app/supabase";

/**
 * Auslieferung nach Hostname (UB03 Teil C2, UB01 2.3, UB05 2.1–2.3).
 * - Kurzadresse «[kürzel].urbown.com» bzw. lokal «[kürzel].localhost» → 302 auf app…/[kürzel] (Rückfall zur Cloudflare-Regel).
 * - Host «app.*» → Netzwerk-App unter /app-intern: Sitzung auffrischen, Weiterleitung nach 2.3,
 *   «Kein Zugang» mit Status 404 – vor dem Rendern, damit Status und Weiterleitung echt sind.
 * - Alle anderen Hosts → Landingpage; /app-intern ist dort nicht erreichbar (404).
 * - /_styleguide nur mit ENABLE_STYLEGUIDE=true, sonst 404.
 * - Ohne SITE_INDEXABLE=true: X-Robots-Tag «noindex, nofollow» auf allen Antworten; die App immer noindex.
 */
const APP_AREA = "/app-intern";
const NOT_FOUND = "/__nicht-gefunden";
// «Kein Zugang»: /app-intern/kein-zugang ruft notFound() auf → app-intern/not-found.tsx mit echtem Status 404
const NO_ACCESS = `${APP_AREA}/kein-zugang`;

// Feste Namen, die keine Kurzadresse sind (UB05 2.2)
const FIXED_HOSTS = new Set(["www", "app", "api", "staging", "staging-app", "mail", "send"]);

function hostOf(request: NextRequest): string {
  return (request.headers.get("x-forwarded-host") ?? request.headers.get("host") ?? "").toLowerCase();
}

/** Teile des Hosts: Name ohne Port, Unterdomain (erste Ebene) und Basis (urbown.com bzw. localhost). */
function splitHost(host: string): { name: string; sub: string | null; base: string | null; port: string } {
  const [name, port = ""] = host.split(":");
  for (const base of ["urbown.com", "localhost"]) {
    if (name.endsWith(`.${base}`)) {
      const sub = name.slice(0, -(base.length + 1));
      return { name, sub: /^[a-z0-9-]+$/.test(sub) ? sub : null, base, port };
    }
  }
  return { name, sub: null, base: null, port };
}

function isAsset(pathname: string): boolean {
  return pathname.startsWith("/_next/") || /\.[a-z0-9]+$/i.test(pathname);
}

function withRobots(response: NextResponse): NextResponse {
  if (process.env.SITE_INDEXABLE !== "true") {
    response.headers.set("X-Robots-Tag", "noindex, nofollow");
  }
  return response;
}

export async function proxy(request: NextRequest) {
  const { pathname } = request.nextUrl;
  const host = hostOf(request);
  const { sub, base, port } = splitHost(host);

  // Kurzadresse → app…/[kürzel] (Pfad und Abfrage werden nicht übernommen)
  if (sub && base && !FIXED_HOSTS.has(sub)) {
    const target = base === "localhost" ? `http://app.localhost${port ? `:${port}` : ""}/${sub}` : `https://app.urbown.com/${sub}`;
    const response = NextResponse.redirect(target, 302);
    response.headers.set("X-Robots-Tag", "noindex, nofollow");
    return response;
  }

  if (sub === "app") {
    return appProxy(request);
  }

  if (isAsset(pathname)) {
    return withRobots(NextResponse.next());
  }

  // Landing-Host: interner App-Bereich nicht erreichbar
  if (pathname === APP_AREA || pathname.startsWith(`${APP_AREA}/`)) {
    return withRobots(NextResponse.rewrite(new URL(NOT_FOUND, request.url)));
  }

  if (pathname === "/_styleguide" || pathname.startsWith("/_styleguide/")) {
    if (process.env.ENABLE_STYLEGUIDE !== "true") {
      return withRobots(NextResponse.rewrite(new URL(NOT_FOUND, request.url)));
    }
    const response = NextResponse.next();
    response.headers.set("X-Robots-Tag", "noindex, nofollow");
    return response;
  }

  // Kontakt: ?anliegen=… auf die statisch vorgerenderte Variante umschreiben (Vorauswahl auch ohne JavaScript)
  if (pathname === "/kontakt") {
    const anliegen = request.nextUrl.searchParams.get("anliegen");
    if (anliegen && anliegen !== "demo" && isAnliegen(anliegen)) {
      const url = request.nextUrl.clone();
      url.pathname = `/kontakt/${anliegen}`;
      url.search = "";
      return withRobots(NextResponse.rewrite(url));
    }
  }

  return withRobots(NextResponse.next());
}

// ---------------------------------------------------------------------------------------------------------------------
// Netzwerk-App (app.urbown.com, lokal app.localhost:3100)

async function appProxy(request: NextRequest): Promise<NextResponse> {
  const { pathname, search } = request.nextUrl;
  if (pathname.startsWith("/_next/") || (isAsset(pathname) && !pathname.startsWith(APP_AREA))) {
    return noindex(NextResponse.next());
  }
  // Interner Bereich nie direkt
  if (pathname === APP_AREA || pathname.startsWith(`${APP_AREA}/`)) {
    return noindex(NextResponse.rewrite(new URL(NO_ACCESS, request.url)));
  }

  // Sitzung lesen und auffrischen; neue Cookies werden an die endgültige Antwort gehängt
  const remember = request.cookies.get(REMEMBER_COOKIE)?.value === "1";
  const pending: { name: string; value: string; options: Record<string, unknown> }[] = [];
  const { url, anonKey } = supabaseEnv();
  const sb = createServerClient(url, anonKey, {
    cookies: {
      getAll: () => request.cookies.getAll(),
      setAll: (list) => {
        for (const c of list) {
          request.cookies.set(c.name, c.value);
          pending.push({ name: c.name, value: c.value, options: sessionCookieOptions(c.options, remember, c.value) });
        }
      },
    },
  });
  const finish = (response: NextResponse) => {
    for (const c of pending) response.cookies.set(c.name, c.value, c.options);
    response.headers.set("Cache-Control", "private, no-store");
    return noindex(response);
  };
  const rewrite = (path: string, status?: number) => {
    const target = new URL(`${APP_AREA}${path === "/" ? "" : path}`, request.url);
    target.search = search;
    return finish(NextResponse.rewrite(target, status ? { status } : undefined));
  };
  const redirect = (path: string) => finish(NextResponse.redirect(new URL(path, request.url), 307));
  const noAccess = () => finish(NextResponse.rewrite(new URL(NO_ACCESS, request.url)));

  const segments = pathname.split("/").filter(Boolean);
  const [first = "", second = ""] = segments;

  // Abmelden: nur POST (Route Handler), GET führt zum Login
  if (first === "abmelden") {
    return request.method === "POST" ? rewrite("/abmelden") : redirect("/");
  }

  let access: Access | null = null;
  try {
    access = await loadAccess(sb);
  } catch {
    access = null;
  }

  if (first === "") {
    // Login; mit bestehender Sitzung direkt weiter (zuletzt besuchtes Netzwerk, sonst Regel 2/3)
    if (access && request.method === "GET") return redirect(landingPath(access, null, false));
    return rewrite("/");
  }

  if (!access) {
    const next = encodeURIComponent(pathname + search);
    return redirect(`/?next=${next}`);
  }

  if (first === "auswahl" || first === "kein-netzwerk") return rewrite(pathname);
  if (first === "superadmin") return access.isSuperadmin ? rewrite(pathname) : noAccess();
  if (APP_TOP_ROUTES.has(first)) return noAccess();

  // Nur bekannte Bereiche eines Netzwerks (Modul, admin, erstellen/[typ]); alles andere wie «Kein Zugang»
  if (!knownNetworkPath(segments)) return noAccess();

  // Netzwerk: Mitglied (zugänglich laut my_networks) oder Superadmin; «admin» nur für Admins
  const membership = access.networks.find((n) => n.slug === first);
  if (membership) {
    if (second === "admin" && membership.role !== "admin" && !access.isSuperadmin) return noAccess();
    return rewrite(pathname);
  }
  if (access.isSuperadmin) {
    const { data } = await sb.from("networks").select("id").eq("slug", first).maybeSingle();
    if (data) return rewrite(pathname);
  }
  return noAccess();
}

function knownNetworkPath(segments: string[]): boolean {
  const [, area, typ, ...rest] = segments;
  if (area === undefined) return true;
  if (area === "admin" || findModule(area)) return typ === undefined;
  if (area === "erstellen") return typ !== undefined && Boolean(findCreateType(typ)) && rest.length === 0;
  return false;
}

function noindex(response: NextResponse): NextResponse {
  response.headers.set("X-Robots-Tag", "noindex, nofollow");
  return response;
}

export const config = {
  matcher: ["/:path*"],
};
