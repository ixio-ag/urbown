# urbown web – Next.js-Standalone-Build (Profil «prod» im lokalen Stack, später Server)
FROM node:25-bookworm-slim AS deps
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --no-audit --no-fund

FROM node:25-bookworm-slim AS build
WORKDIR /app
ENV NEXT_TELEMETRY_DISABLED=1
# Build-Speicher begrenzen (Server standard.small mit 2 GB RAM + 4 GB Swap)
ENV NODE_OPTIONS=--max-old-space-size=1536
ARG NEXT_PUBLIC_SITE_URL=https://urbown.com
ARG NEXT_PUBLIC_APP_URL=https://app.urbown.com
ARG NEXT_PUBLIC_DEMO_URL=https://demo.urbown.com
ARG NEXT_PUBLIC_TURNSTILE_SITE_KEY=
ENV NEXT_PUBLIC_SITE_URL=$NEXT_PUBLIC_SITE_URL \
    NEXT_PUBLIC_APP_URL=$NEXT_PUBLIC_APP_URL \
    NEXT_PUBLIC_DEMO_URL=$NEXT_PUBLIC_DEMO_URL \
    NEXT_PUBLIC_TURNSTILE_SITE_KEY=$NEXT_PUBLIC_TURNSTILE_SITE_KEY
COPY --from=deps /app/node_modules ./node_modules
COPY . .
# Keine .env-Datei im Build (Lehre drivers.one: Next.js kopiert sie sonst nach .next/standalone)
RUN find . -path ./node_modules -prune -o -name ".env*" ! -name "*.example" -print | grep . && { echo "Abbruch: .env-Datei im Build-Kontext" >&2; exit 1; } || true
RUN npm run build && rm -f .next/standalone/.env .next/standalone/.env.*

FROM node:25-bookworm-slim AS run
WORKDIR /app
ENV NODE_ENV=production \
    NEXT_TELEMETRY_DISABLED=1 \
    PORT=3000 \
    HOSTNAME=0.0.0.0
RUN groupadd --system --gid 1001 nodejs && useradd --system --uid 1001 --gid nodejs nextjs
COPY --from=build --chown=nextjs:nodejs /app/.next/standalone ./
COPY --from=build --chown=nextjs:nodejs /app/.next/static ./.next/static
COPY --from=build --chown=nextjs:nodejs /app/public ./public
# Prüfung: 0 .env-Dateien im Image
RUN test "$(find /app -name ".env*" ! -name "*.example" | wc -l)" = 0 || { echo "Abbruch: .env im Image" >&2; exit 1; }
USER nextjs
EXPOSE 3000
CMD ["node", "server.js"]
