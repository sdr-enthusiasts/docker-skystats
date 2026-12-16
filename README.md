# sdr-enthusiasts/docker-skystats

[![Discord](https://img.shields.io/discord/734090820684349521)](https://discord.gg/86Tyxjcd94)

![Skystats logo](docs/logo/logo.jpg)

Skystats retrieves, stores and displays interesting aircraft ADS-B data received via an SDR. It reads the `aircraft.json` that [readsb](https://github.com/wiedehopf/readsb) and [docker-adsb-ultrafeeder](https://github.com/sdr-enthusiasts/docker-adsb-ultrafeeder) serve, and keeps its statistics in a PostgreSQL database.

This repository is the SDR Enthusiasts container of Skystats, forked from [tomcarman/skystats](https://github.com/tomcarman/skystats). All credit for the application goes to Tom Carman.

Skystats is still in early development and considered "beta", so expect bugs and instability.

The image is built for `linux/amd64`, `linux/arm64` and `linux/arm/v7`.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Up and running](#up-and-running)
- [Environment variables](#environment-variables)
- [Ports](#ports)
- [Data](#data)
- [plane-alert-db updates](#plane-alert-db-updates)
- [Custom plane-alert-db csv](#custom-plane-alert-db-csv)
- [Reset the database password](#reset-the-database-password)
- [Building from source](#building-from-source)
- [Screenshots](#screenshots)
- [Getting help](#getting-help)

## Overview

- A [Go](https://go.dev/) app with a [PostgreSQL](https://www.postgresql.org/) database and a [Svelte](https://svelte.dev/) + [DaisyUI](https://daisyui.com/) front end
- Aircraft data comes from the readsb [aircraft.json](https://github.com/wiedehopf/readsb-githist/blob/dev/README-json.md) file
- A [gin](https://gin-gonic.com/) API serves the statistics from the database to the web front end
- Registration and routing data comes from the [adsbdb](https://github.com/mrjackwills/adsbdb) API
- "Interesting" aircraft are identified with a local copy of [plane-alert-db](https://github.com/sdr-enthusiasts/plane-alert-db)

## Features

- "Above Me": a live view of the 5 nearest aircraft, with routing information
- Total aircraft seen (past hour, day, all time)
- Total aircraft with route data
- Unique countries
- Unique airports
- Top airlines
- Top airports (domestic, international)
- Top countries (origin, destination)
- Top routes
- Interesting aircraft (military, government, police, civilian)
- Fastest, slowest, highest and lowest aircraft

## Up and running

Skystats needs a separate PostgreSQL container. This example runs both, and reads `aircraft.json` from an `ultrafeeder` container on the same Docker network:

```yaml
services:
  skystats:
    image: ghcr.io/sdr-enthusiasts/docker-skystats:latest
    container_name: skystats
    hostname: skystats
    restart: unless-stopped
    depends_on:
      skystats-db:
        condition: service_healthy
    ports:
      - 5173:80
    environment:
      - READSB_AIRCRAFT_JSON=http://ultrafeeder/data/aircraft.json
      - DB_HOST=skystats-db
      - DB_USER=skystats
      - DB_PASSWORD=change-me
      - DB_NAME=skystats_db
      - LAT=51.4700
      - LON=-0.4543
      - DOMESTIC_COUNTRY_ISO=GB

  skystats-db:
    image: postgres:17
    container_name: skystats-db
    restart: unless-stopped
    environment:
      - POSTGRES_USER=skystats
      - POSTGRES_PASSWORD=change-me
      - POSTGRES_DB=skystats_db
    volumes:
      - /opt/adsb/skystats/postgres:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U skystats -d skystats_db"]
      interval: 5s
      timeout: 5s
      retries: 10
      start_period: 10s
```

`DB_USER`, `DB_PASSWORD` and `DB_NAME` must match `POSTGRES_USER`, `POSTGRES_PASSWORD` and `POSTGRES_DB`. The web interface is then on port `5173` of the Docker host.

If ultrafeeder runs on another host, point `READSB_AIRCRAFT_JSON` at it instead, for example `http://192.168.1.100:8080/data/aircraft.json`.

## Environment variables

| Variable               | Description                                                                                                                                                         | Default       |
| ---------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------- |
| `READSB_AIRCRAFT_JSON` | Required. URL of the readsb `aircraft.json`, for example `http://ultrafeeder/data/aircraft.json`.                                                                    | unset         |
| `DB_HOST`              | Hostname of the PostgreSQL container.                                                                                                                               | `skystats-db` |
| `DB_PORT`              | PostgreSQL port.                                                                                                                                                    | `5432`        |
| `DB_USER`              | Required. PostgreSQL user.                                                                                                                                          | unset         |
| `DB_PASSWORD`          | Required. PostgreSQL password.                                                                                                                                      | unset         |
| `DB_NAME`              | Required. PostgreSQL database name.                                                                                                                                 | unset         |
| `LAT`                  | Required. Latitude of your receiver. `READSB_LAT` is accepted too.                                                                                                  | unset         |
| `LON`                  | Required. Longitude of your receiver. `READSB_LON` is accepted too.                                                                                                 | unset         |
| `DOMESTIC_COUNTRY_ISO` | Required. ISO 2-letter code of the country your receiver is in, used for the "Domestic Airport" statistics.                                                         | unset         |
| `RADIUS`               | Distance in km from your receiver within which aircraft are recorded. Set it beyond your receiver's range to record every aircraft.                                 | `1000`        |
| `ABOVE_RADIUS`         | Radius in km of the "Above Me" timeline. Only `20` is currently supported.                                                                                          | `20`          |
| `LOG_LEVEL`            | One of `TRACE`, `DEBUG`, `INFO`, `WARN`, `ERROR`. `DEBUG` also runs the API server in debug mode, with more verbose logging.                                         | `INFO`        |
| `PLANE_DB_URL`         | URL of a custom plane-alert-db csv. See [Custom plane-alert-db csv](#custom-plane-alert-db-csv).                                                                    | unset         |

If a required variable is missing, the container logs which ones and does not start Skystats.

## Ports

| Port | Description        |
| ---- | ------------------ |
| `80` | Web interface, API |

## Data

Skystats keeps all of its data in PostgreSQL, so the only volume to persist is the database container's `/var/lib/postgresql/data`.

## plane-alert-db updates

plane-alert-db is stored in the database. When it starts, Skystats asks GitHub for the current version of the plane-alert-db csv and downloads it only if it changed. If GitHub can't be reached, the stored copy is used. To pick up a new plane-alert-db version, restart the container.

## Custom plane-alert-db csv

If you frequently see aircraft you are not interested in, you can provide your own version of [plane-alert-db](https://github.com/sdr-enthusiasts/plane-alert-db). Set `PLANE_DB_URL` to its URL:

```yaml
environment:
  - PLANE_DB_URL=https://example.com/my-plane-alert-db.csv
```

The csv must have the same columns as [plane-alert-db-images.csv](https://github.com/sdr-enthusiasts/plane-alert-db/blob/main/plane-alert-db-images.csv). A custom csv is only loaded into an empty database and is not updated afterwards.

## Reset the database password

Open a psql console:

```bash
docker exec -it skystats-db psql --dbname=skystats_db --username=skystats
```

Set the new password, then update `DB_PASSWORD` and `POSTGRES_PASSWORD` to match:

```sql
ALTER USER "skystats" PASSWORD 'new-password';
```

## Building from source

The repository's Nix flake provides Go, Node.js and the lint tools: run `nix develop`, or `direnv allow`.

1. Bring your own PostgreSQL database, in a container or otherwise.
2. Copy [`.env.example`](.env.example) to `.env` and fill in the [environment variables](#environment-variables).
3. Build and run the daemon:

   ```bash
   go build -o core/skystats-daemon ./core
   cd core && ./skystats-daemon
   ```

   Outside Docker it runs in the background. Stop it with `kill "$(cat skystats.pid)"`.

4. Run the web front end:

   ```bash
   cd web
   npm install
   npm run dev -- --host
   ```

To build the image: `docker build -t skystats .`

## Screenshots

### Home

![Home](docs/screenshots/1_Home.png)

![Above Me](docs/screenshots/2_AboveMeModal.png)

### Route statistics

![Route statistics](docs/screenshots/3_RouteStats.png)

### Interesting aircraft

![Interesting aircraft seen](docs/screenshots/4_InterestingStats.png)

![Interesting aircraft details](docs/screenshots/5_InterestingModal.png)

### Motion statistics

![Motion statistics](docs/screenshots/6_MotionStats.png)

## Getting help

The best place for help or feedback is the [#skystats](https://discord.gg/znkBr2eyev) channel on the [SDR Enthusiasts Discord](https://discord.gg/86Tyxjcd94). You can also [open an issue](https://github.com/sdr-enthusiasts/docker-skystats/issues).
