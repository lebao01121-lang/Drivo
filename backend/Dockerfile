# syntax=docker/dockerfile:1.7
# Drivo Backend — Hardened Production Multi-Stage Image (Node 22 Alpine, Non-Root, Zero Secrets)

FROM node:22-alpine AS prod-deps
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --omit=dev && npm cache clean --force

FROM node:22-alpine AS builder
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci
COPY tsconfig.json tsconfig.build.json nest-cli.json ./
COPY src ./src
RUN npm run build

FROM node:22-alpine AS runner
WORKDIR /app

ENV NODE_ENV=production \
    PORT=3001 \
    API_PREFIX=v1 \
    APP_CHECK_ENFORCE=true \
    ENABLE_SANDBOX_IPN=false

RUN addgroup -S -g 1001 drivo \
  && adduser -S -u 1001 -G drivo -H -s /sbin/nologin drivo

COPY --from=prod-deps --chown=drivo:drivo /app/node_modules ./node_modules
COPY --from=builder --chown=drivo:drivo /app/dist ./dist
COPY --chown=drivo:drivo package.json ./package.json

USER drivo

EXPOSE 3001

HEALTHCHECK --interval=30s --timeout=5s --start-period=15s --retries=3 \
  CMD wget -qO- http://127.0.0.1:3001/v1/health/live > /dev/null || exit 1

CMD ["node", "dist/main.js"]
