import type { NextConfig } from "next";

const isDev = process.env.NODE_ENV !== "production";

// Logos und Titelbilder der Netzwerke kommen aus dem öffentlichen Speicher (UB05 2.10): lokal Kong, live api.urbown.com
function originOf(url: string | undefined): string {
  try {
    return url ? new URL(url).origin : "";
  } catch {
    return "";
  }
}
const storageOrigin = originOf(process.env.SUPABASE_PUBLIC_URL);

// Content-Security-Policy (UB03 Teil C3): nur eigene Quelle, Turnstile von Cloudflare, keine Fremdschriften.
// 'unsafe-inline' bei Skripten ist nötig, weil die Seiten statisch vorgerendert werden (Nonces gingen nur dynamisch).
const csp = [
  "default-src 'self'",
  `script-src 'self' 'unsafe-inline'${isDev ? " 'unsafe-eval'" : ""} https://challenges.cloudflare.com`,
  "style-src 'self' 'unsafe-inline'",
  `img-src 'self' data: blob:${storageOrigin ? ` ${storageOrigin}` : ""}`,
  "font-src 'self'",
  `connect-src 'self'${isDev ? " ws: wss:" : ""} https://challenges.cloudflare.com`,
  "frame-src https://challenges.cloudflare.com",
  "frame-ancestors 'none'",
  "form-action 'self'",
  "base-uri 'self'",
  "object-src 'none'",
  "manifest-src 'self'",
  "worker-src 'self' blob:",
].join("; ");

const securityHeaders = [
  { key: "Content-Security-Policy", value: csp },
  { key: "X-Content-Type-Options", value: "nosniff" },
  { key: "Referrer-Policy", value: "strict-origin-when-cross-origin" },
  { key: "Permissions-Policy", value: "camera=(), microphone=(), geolocation=()" },
  { key: "X-Frame-Options", value: "DENY" },
  // HSTS setzt später Caddy (UB05).
];

const nextConfig: NextConfig = {
  output: "standalone",
  poweredByHeader: false,
  reactStrictMode: true,
  cacheComponents: true,
  // Superadmin «Logo & Website»: Titelbild bis 5 MB (UB05 2.10) über eine Server Action
  experimental: { serverActions: { bodySizeLimit: "6mb" } },
  partialPrefetching: true,
  // Auslieferung nach Hostname: app.localhost in der Entwicklung zulassen
  allowedDevOrigins: ["app.localhost", "localhost", "127.0.0.1"],
  images: {
    formats: ["image/avif", "image/webp"],
    deviceSizes: [360, 480, 640, 768, 960, 1200, 1600, 2400],
  },
  turbopack: {
    rules: {
      "*.css": {
        loaders: ["@tailwindcss/turbopack"],
        as: "*.css",
      },
    },
  },
  async headers() {
    // Downloads (UB04 Teil C3). noindex für das Infopaket setzt proxy.ts zur Laufzeit, solange SITE_INDEXABLE nicht true ist;
    // die beiden Vorlagen tragen noindex immer.
    const cache = { key: "Cache-Control", value: "public, max-age=3600" };
    const noindex = { key: "X-Robots-Tag", value: "noindex, nofollow" };
    return [
      { source: "/:path*", headers: securityHeaders },
      { source: "/downloads/:file(.*\\.pdf)", headers: [cache, { key: "Content-Disposition", value: "inline" }] },
      { source: "/downloads/:file(.*\\.docx)", headers: [cache, { key: "Content-Disposition", value: "attachment" }] },
      { source: "/downloads/:file(urbown-muster-beschlussvorlage\\..*)", headers: [noindex] },
      { source: "/downloads/:file(urbown-av-vertrag-entwurf\\..*)", headers: [noindex] },
    ];
  },
};

export default nextConfig;
