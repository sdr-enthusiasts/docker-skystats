# The Go binary is cross-compiled and the web UI is architecture independent,
# so both build stages run natively on the build host instead of under QEMU.
FROM --platform=$BUILDPLATFORM golang:1.27.5-trixie@sha256:0927a69e8e51ee2a7c8a9eebd81faf0dc9b363f3192a7e84f8c9b41635565f3c AS builder

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

WORKDIR /app

COPY go.mod go.sum ./
RUN go mod download

COPY core ./core
COPY data ./data

ARG TARGETOS TARGETARCH TARGETVARIANT VERSION_SHA
RUN set -x && \
    commit="${VERSION_SHA:-local}" && \
    CGO_ENABLED=0 GOOS="${TARGETOS}" GOARCH="${TARGETARCH}" GOARM="${TARGETVARIANT#v}" \
    go build \
    -trimpath \
    -ldflags "-s -w -X main.version=dev -X main.commit=${commit:0:7} -X main.date=$(date -u +'%Y-%m-%dT%H:%M:%SZ')" \
    -o skystats ./core

FROM --platform=$BUILDPLATFORM node:26.15.0-trixie-slim@sha256:d1bc497dd8ceb2b022365a924f667bca16d1cfe64079911ede70f426a8346818 AS web

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

WORKDIR /app

COPY web/package.json web/package-lock.json ./
RUN npm ci --loglevel=error

COPY web ./
RUN npm run build

FROM ghcr.io/sdr-enthusiasts/docker-baseimage:base

ENV S6_KILL_GRACETIME=100 \
    API_PORT=8080 \
    DOCKER_ENV=true \
    LOG_LEVEL=INFO \
    ABOVE_RADIUS=20 \
    RADIUS=1000 \
    DB_HOST=skystats-db \
    DB_PORT=5432

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

COPY --from=web /app/dist /app/dist
COPY --from=builder /app/skystats /app/core/skystats
COPY docs/logo /app/docs/logo
COPY migrations /app/migrations
COPY rootfs/ /

ARG VERSION_SHA
RUN set -x && \
    commit="${VERSION_SHA:-local}" && \
    echo "$(TZ=UTC date +%Y%m%d-%H%M%S)_${commit:0:7}_main" > /.CONTAINER_VERSION

EXPOSE 80

HEALTHCHECK --start-period=120s --interval=60s --timeout=30s CMD ["/scripts/healthcheck.sh"]
