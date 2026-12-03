# Majestic Hub требует Node.js 22.13+ (используется встроенный node:sqlite)

# ---------- Этап 1: сборка стилей Tailwind (dev-зависимости остаются только здесь) ----------
FROM node:22-slim AS build
WORKDIR /app
COPY package*.json ./
RUN npm ci --no-audit --no-fund
COPY tailwind.config.js ./
COPY src ./src
COPY server.js ./server.js
RUN mkdir -p public && npm run build:css

# ---------- Этап 2: итоговый образ (только то, что нужно для работы) ----------
FROM node:22-slim
ENV NODE_ENV=production
WORKDIR /app

# Сначала зависимости — этот слой кэшируется, пока не меняется package.json
COPY package*.json ./
RUN npm ci --omit=dev --no-audit --no-fund

COPY . .
COPY --from=build /app/public/app.css ./public/app.css

# Файл *.db не попадает в образ (.dockerignore), поэтому создаём демо-базу SQLite при сборке
RUN node --disable-warning=ExperimentalWarning db/init.js \
 && chown -R node:node /app/db

# Принцип наименьших привилегий: приложение работает не от root
USER node

ENV PORT=3000 HOST=0.0.0.0
EXPOSE 3000
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s CMD node -e "fetch('http://localhost:'+process.env.PORT+'/api/health').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"
CMD ["node", "--disable-warning=ExperimentalWarning", "server.js"]
