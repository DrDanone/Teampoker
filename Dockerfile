# syntax=docker/dockerfile:1

# ---- Abhängigkeiten (nur Laufzeit) ----
FROM node:22-alpine AS deps
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --omit=dev --ignore-scripts && npm cache clean --force

# ---- Laufzeit-Image ----
FROM node:22-alpine
ENV NODE_ENV=production \
    PORT=3000 \
    DATA_DIR=/data

WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY package.json ./
COPY server ./server
COPY public ./public

# Paketmanager aus dem Basis-Image entfernen: Zur Laufzeit startet nur
# `node server/index.js`, npm, npx, corepack und yarn werden nie gebraucht.
# Das mitgelieferte npm bringt eigene Abhängigkeiten mit (tar, cross-spawn,
# sigstore …), deren Sicherheitslücken die wöchentliche Trivy-Prüfung sonst
# rot machen, ohne dass ein Update von Teampoker sie beheben könnte.
# Datenverzeichnis gehört dem unprivilegierten Benutzer „node“ (UID 1000).
RUN rm -rf /usr/local/lib/node_modules/npm /usr/local/lib/node_modules/corepack /opt/yarn-v* \
      /usr/local/bin/npm /usr/local/bin/npx /usr/local/bin/corepack /usr/local/bin/yarn /usr/local/bin/yarnpkg \
  && mkdir -p /data && chown node:node /data
USER node

EXPOSE 3000
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD ["node", "-e", "fetch('http://127.0.0.1:' + (process.env.PORT || 3000) + '/healthz').then((r) => process.exit(r.ok ? 0 : 1)).catch(() => process.exit(1))"]

CMD ["node", "server/index.js"]
