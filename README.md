<p align="center">
  <img src="docs/logo.svg" alt="OptimCE logo" width="160">
</p>

# OptimCE

[![Website](https://img.shields.io/badge/Website-optimce.be-2e7d32.svg)](https://www.optimce.be/en/)
[![License](https://img.shields.io/badge/License-Apache%202.0-blue.svg)](LICENSE)
[![Translation status](https://hosted.weblate.org/widgets/optimce/-/svg-badge.svg)](https://hosted.weblate.org/engage/optimce/)
[![en](https://img.shields.io/badge/lang-en-43a047.svg)](README.md)
[![fr](https://img.shields.io/badge/lang-fr-lightgrey.svg)](docs/README.fr.md)
[![de](https://img.shields.io/badge/lang-de-lightgrey.svg)](docs/README.de.md)
[![nl](https://img.shields.io/badge/lang-nl-lightgrey.svg)](docs/README.nl.md)

OptimCE is an open-source platform for managing renewable energy communities,
built for the Belgian energy-sharing context. It brings together a member CRM,
energy-sharing allocation keys and simulations, invoicing, document generation,
and a community news board, behind a single authenticated web application.
To learn more about the project, visit
[www.optimce.be](https://www.optimce.be/en/).

This repository is the **development monorepo**: it aggregates all OptimCE
services as git submodules and provides the Docker Compose environment to run
the full platform locally. For an example of a production deployment, see
[OptimCE/production](https://github.com/OptimCE/production).

## Repository Structure

Service code lives in the individual repositories, included here as submodules:

| Path | Repository | Description |
|---|---|---|
| `crm-backend/` | [OptimCE/crm-backend](https://github.com/OptimCE/crm-backend) | CRM backend API (Node.js / TypeScript) |
| `crm-frontend/` | [OptimCE/crm-frontend](https://github.com/OptimCE/crm-frontend) | Web interface (Angular) |
| `allocation-key-generation/` | [OptimCE/allocation-key-generation](https://github.com/OptimCE/allocation-key-generation) | Energy-sharing allocation key generation service (Python) |
| `simulation-key/` | [OptimCE/allocation-key-simulation](https://github.com/OptimCE/allocation-key-simulation) | Allocation key simulation service (Python) |
| `administrative-document/` | [OptimCE/administrative-document](https://github.com/OptimCE/administrative-document) | Regulatory dossier tracking and CWaPE form generation service (Python) |
| `billing/` | [OptimCE/billing](https://github.com/OptimCE/billing) | Invoicing service (Python) |
| `document-generation/` | [OptimCE/document-generation](https://github.com/OptimCE/document-generation) | Document generation service (Python) |
| `news-board/` | [OptimCE/news-board](https://github.com/OptimCE/news-board) | Community news board service (Python) |
| `notification-dispatch/` | [OptimCE/notification-dispatch](https://github.com/OptimCE/notification-dispatch) | Outbound email delivery worker (Python) |
| `live-data/` | [OptimCE/live-data](https://github.com/OptimCE/live-data) | Smart-meter telemetry service over MQTT (Python) |
| `signature/` | [OptimCE/signature](https://github.com/OptimCE/signature) | Electronic signature service (Python) |
| `dso-lookup/` | [OptimCE/dso-lookup](https://github.com/OptimCE/dso-lookup) | Distribution system operator lookup for Belgian addresses (Python, internal) |
| `keycloak/kc-groupid-mapper/` | [OptimCE/kc-groupid-mapper](https://github.com/OptimCE/kc-groupid-mapper) | Keycloak mapper adding group information to tokens |
| `keycloak/optimce-keycloak-theme/` | [OptimCE/optimce-keycloak-theme](https://github.com/OptimCE/optimce-keycloak-theme) | Keycloak login theme (Keycloakify) |
| `krakend/swagger2krakend/` | [OptimCE/swagger2krakend](https://github.com/OptimCE/swagger2krakend) | OpenAPI → KrakenD configuration generator (Python) |

The remaining directories hold the orchestration and infrastructure
configuration that belongs to this repository:

| Path | Description |
|---|---|
| `krakend/` | API gateway configuration (generated `krakend.json` and OpenAPI sources) |
| `keycloak/` | Keycloak image build, realm configuration, and providers |
| `nginx/` | Reverse proxy configuration and certificates |
| `contracts/` | The data export's contract: message and file schemas, examples, and the Python kit every service carries a copy of |
| `postgres/` | Provisioning and verification for the unified database instance — roles, databases, grants ([README](postgres/README.md)) |
| `mosquitto/` | MQTT broker configuration for Live Data (`mosquitto.conf`) |
| `minio/` | The data export's storage: bucket lifecycle and the accounts' policies |
| `nats/` | NATS server configuration |
| `crm-frontend-config/` | Generated frontend runtime configuration |
| `reference/` | Shared reference data (`regulators.json`, `key-rules.json`) |
| `scripts/` | End-to-end checks against the running dev stack, e.g. `verify-live-ingest.sh` for Live Data and `verify-export-contract.sh` for the data export, and `check-export-parity.sh`, which compares the copies of the export kit |

## Architecture

The development stack (`docker-compose.dev.yml`) runs the following services:

**Applications**
- **crm-frontend**: Angular user interface
- **crm-backend**: CRM backend API
- **crm-outbox-relay**: publishes the CRM's outbox events to NATS
- **crm-export-worker**: assembles the data exports (GDPR) into ZIP archives
- **allocation-key-generation** (+ worker): allocation key computation
- **simulation-key** (+ worker): energy-sharing simulations
- **administrative-document** (+ worker): regulatory dossiers, CWaPE deadlines
  and form generation
- **billing** (+ worker): invoicing
- **live-data** (+ worker, + scheduler): smart-meter telemetry over MQTT —
  device enrolment, ingestion, hourly and daily rollups
- **signature** (+ worker, + test-pki): electronic signatures, with a disposable
  certificate and timestamp authority for development
- **dso-lookup**: distribution system operator of a Belgian address, called by
  crm-backend only
- **document-generation**: document generation worker
- **notification-dispatch**: outbound email delivery worker
- **optimce-news-board**: community news board

**Databases** (PostgreSQL)
- **postgres**: one instance, eight logical databases — `crm_db`,
  `allocation_key_local`, `simulation_key_local`, `news_board_local`,
  `billing_local`, `administrative_document_local`, `live_data_local`,
  `signature_local` — each owned by its own login role. See
  [postgres/README.md](postgres/README.md).
- **keycloak-db**: a separate instance; Keycloak manages its own schema.

**Platform**
- **keycloak**: authentication server
- **krakend**: API gateway
- **reverse-proxy**: Nginx reverse proxy, single entry point for the app
- **minio**: S3-compatible object storage
- **nats**: messaging between services and their workers
- **mosquitto** (+ mosquitto-init, mosquitto-roles): MQTT broker for Live Data
  telemetry, with the dynamic-security plugin; the two run-once containers
  create its security file before it starts and its roles once it is up
- **redis**: realtime events between the services and the app
- **best-address**: Belgian address lookup (BeST)
- **mailpit**, **greenmail**: development mail — outgoing mail catcher and test
  mailbox (IMAP + SMTP)
- **jaeger**: distributed tracing (OpenTelemetry)

**Configuration generation** (`init` profile, run-once containers)
- **swagger-doc-gen**, **generation-doc-gen**, **simulation-doc-gen**,
  **news-doc-gen**, **billing-doc-gen**, **administrative-document-doc-gen**,
  **live-data-doc-gen**, **signature-doc-gen**: collect each service's OpenAPI
  specification
- **krakend-config**, **keycloak-config**, **nginx-config**,
  **crm-frontend-config**: render the gateway, auth, proxy, and frontend
  configuration from templates

## Getting Started

### Prerequisites

- Docker
- Docker Compose
- Git

### Cloning

The services are git submodules, so clone recursively:

```bash
git clone --recurse-submodules https://github.com/OptimCE/monorepo.git
cd monorepo
```

If you already cloned without submodules:

```bash
git submodule update --init --recursive
```

### Environment Variables

Before starting the application, make sure to configure the `.env.dev` file
with the appropriate environment variables, particularly the passwords:

```bash
# Modify passwords in .env.dev
CRM_DB_PASSWORD=changeme_db_password
KEYCLOAK_DB_PASSWORD=changeme_keycloak_db_password
KEYCLOAK_BOOTSTRAP_ADMIN_PASSWORD=admin
```

`.env.dev` is committed: never put a real secret in it. Values that are yours
alone (the social login credentials below) go in `.env.dev.local`, which is
gitignored.

### Social Login (optional)

The login page can offer **Google**, **Microsoft** and **Facebook** next to the
email and password form. Every provider is off until you give it credentials,
and the page shows only the providers that are configured.

1. Create an OAuth application with the provider and register this redirect URI:

   ```text
   http://localhost:8087/keycloak/realms/optimce-realm/broker/<alias>/endpoint
   ```

   with `<alias>` = `google`, `microsoft` or `facebook`.
   - Google accepts `http://localhost` redirect URIs.
   - Microsoft: the default tenant `common` (personal and work accounts) needs an
     app registered for any directory plus personal accounts; a single-tenant
     app needs `AUTH_IDP_MICROSOFT_TENANT_ID`.
   - Facebook allows `http://localhost` only while the app is in Development mode.
2. Copy the template and fill in the client id and secret of each provider you
   want:

   ```bash
   cp .env.dev.local.example .env.dev.local
   ```

3. Apply it to the running realm (no restart needed):

   ```bash
   ./docker-stack.sh sync-realm
   ```

Emptying both values of a provider and running `sync-realm` again turns it off;
the provider is disabled, not deleted, so accounts already linked to it are
kept. Setting only one of the pair makes the sync fail and name the missing
variable.

A social sign-in whose email matches an existing account does not merge
silently: Keycloak asks the user to confirm, then to follow a link sent to that
address (or, without an SMTP server, to enter that account's password). Google addresses are trusted as verified; Microsoft and Facebook
addresses are not.

Signing a document and exporting data ask for a fresh login. For a social
account that login goes back through the provider:

- Microsoft asks for its password again when a document is signed (Keycloak
  passes `prompt=login` on); the export step-up takes one click while the user
  is still signed in there.
- Google shows its account chooser: one click while the user is still signed
  in there. Google refuses `prompt=login` and ignores `max_age`, so the sync
  sets `select_account` on the Google provider instead, and every Google
  sign-in shows that chooser.
- Facebook supports neither: while the user is still signed in there, a
  step-up takes one click.

### Database Initialization

All application databases live in **one** PostgreSQL instance (the `postgres`
service, host port 8080), one logical database per service, each owned by its own
login role. The `postgres-init` sidecar provisions roles, databases, schemas,
seeds and grants on **every** start — see
[postgres/README.md](postgres/README.md) for the full picture, including the
least-privilege grant matrix that governs what each service may do in `crm_db`.

Each service's existing schema file is reused verbatim:

| Database | Schema applied |
|---|---|
| `crm_db` | `crm-backend/tests/sql/init.sql` (DDL + dev seed data) |
| `allocation_key_local` | `allocation-key-generation/scripts/sql/schema.sql` |
| `simulation_key_local` | `simulation-key/scripts/sql/schema.sql` |
| `news_board_local` | `news-board/scripts/sql/schema.sql` |
| `billing_local` | `billing/scripts/sql/schema.sql` |
| `administrative_document_local` | `administrative-document/scripts/sql/schema.sql` + its seeds |
| `live_data_local` | `live-data/scripts/sql/schema.sql` |

`crm-backend/database_script/init.sql` is the pure-DDL sibling used for
production; it is not applied by the dev stack.

Live Data is off for Test Community in the dev seed: until it is switched on,
the Live Data page is hidden and its API answers 403. Switch it on as an ADMIN
from the Annex services page, or run `./scripts/verify-live-ingest.sh`, which
subscribes Test Community and leaves it subscribed.

Keycloak keeps its **own** instance (`keycloak-db`, port 8081) and initialises a
base realm from `keycloak/realm/dev-config.template.json` (rendered by
`keycloak-config`). An import never touches a realm that already exists, so the
settings an existing realm also needs are applied by the `keycloak-realm-sync`
one-shot after every start (see `keycloak/realm-sync/sync-realm.sh`).

⚠️ **Important**: The databases **are not persistent**. Data is lost whenever the
containers are recreated. This configuration is suitable for development and
testing.

If you want to modify a schema, edit the corresponding SQL file and recreate the
stack — a schema is applied only to an empty database, so an existing one is
never re-written in place.

### Configuration Generation

Some configurations are generated automatically via the `init` profile services
(see [Architecture](#architecture)), for example:

- `swagger-doc-gen`: generates `./krakend/config/swagger.yaml`
- `live-data-doc-gen`: generates `./krakend/config/live.json` and
  `./krakend/config/live-public.json` — two specifications from one service,
  because the gateway enables JWT validation per service entry and the public
  enrolment route needs an entry without it
- `krakend-config`: generates `./krakend/config/krakend.json`
- `crm-frontend-config`: generates `./crm-frontend-config/config.json`

To only run the configuration generation:

```bash
docker compose --env-file .env.dev -f docker-compose.dev.yml --profile init up --build
```

When the `init` profile containers have finished, you can stop them with:

```bash
docker compose --env-file .env.dev -f docker-compose.dev.yml --profile init down
```

Then, start the full stack normally.

## Running

### Recommended Wrapper

A wrapper is available to control the full stack with the Docker Compose `init`
and `dev` profiles: `./docker-stack.sh` (or `docker-stack.bat` on Windows).

If needed, make it executable:

```bash
chmod +x ./docker-stack.sh
```

Main commands:

```bash
./docker-stack.sh start
./docker-stack.sh stop
./docker-stack.sh restart
./docker-stack.sh sync-realm
./docker-stack.sh verify
```

`sync-realm` re-applies the Keycloak realm settings that a realm import cannot
reach: the `kc-admin-api` scope the backend needs for its admin calls, the
social login providers from `.env.dev.local`, and the realm's display name
(OptimCE) when it has none. `start` runs it by itself. It also gives Keycloak
the SMTP server its own emails ("forgot password") go through, from
`KEYCLOAK_SMTP_*`: in dev that is Mailpit, read them at http://localhost:8007.

`verify` proves the database isolation: that no service can reach another
service's database, and that every CRM write it *is* granted actually lands. The
second half matters because the annexes swallow their own audit and notification
failures — a missing grant returns HTTP 200 and silently loses the row. See
[postgres/README.md](postgres/README.md).

The flow automatically executes:

1. the `init` profile to generate configurations
2. stopping the `init` profile
3. starting the `dev` profile in detached mode
4. the Keycloak realm sync (`keycloak-realm-sync`)

With `--skip-init`, the script skips the `init` steps and starts the `dev`
profile directly.

Available options for `start` and `restart`:

```bash
./docker-stack.sh start --no-pull
./docker-stack.sh start --no-build
./docker-stack.sh start --build
./docker-stack.sh start --skip-init
```

Available options for `start`, `stop`, and `restart`:

```bash
./docker-stack.sh start -s swagger-doc-gen
./docker-stack.sh stop --service krakend
./docker-stack.sh restart -s keycloak
```

With `-s` / `--service`, the wrapper targets only the requested service instead
of the entire stack. For `stop`, this executes a `docker compose stop <service>`.

Wrapper behavior:

- Automatically detects `docker-compose` or `docker compose`
- Checks that the Docker service is running
- Runs the `init` profile (configuration generation), then stops it, unless
  `--skip-init` is used
- Runs the `dev` profile in detached mode
- Uses `.env.dev` and `docker-compose.dev.yml`

This script is the recommended method for standard start/stop/restart
operations.

### Starting Services Manually

To start all services, use the following command:

```bash
docker compose --env-file .env.dev -f docker-compose.dev.yml --profile dev up
```

To run in detached mode (background):

```bash
docker compose --env-file .env.dev -f docker-compose.dev.yml --profile dev up -d
```

To rebuild the images before starting:

```bash
docker compose --env-file .env.dev -f docker-compose.dev.yml --profile dev up --build
```

### Stopping Services Manually

To stop all services:

```bash
docker compose --env-file .env.dev -f docker-compose.dev.yml --profile dev down
```

To completely reset the databases, stop and remove the containers:

```bash
docker compose --env-file .env.dev -f docker-compose.dev.yml --profile dev down
docker compose --env-file .env.dev -f docker-compose.dev.yml --profile dev up
```

The initialization scripts will be re-executed automatically on the next
startup.

## Accessing Services

| Service | Host Port | Container Port | Protocol | Usage |
|---|---:|---:|---|---|
| `mosquitto` | `127.0.0.1:1883` | `1883` | `tcp` | MQTT broker (Live Data), plaintext — loopback only |
| `greenmail` | `3025` | `3025` | `tcp` | Dev test mailbox (SMTP) |
| `allocation-key-generation` | `8002` | `8000` | `tcp` | Allocation key API |
| `simulation-key` | `8003` | `8000` | `tcp` | Simulation API |
| `optimce-news-board` | `8004` | `8000` | `tcp` | News board API |
| `billing` | `8005` | `8000` | `tcp` | Billing API |
| `administrative-document` | `8006` | `8000` | `tcp` | Administrative document API |
| `mailpit` | `8007` | `8025` | `tcp` | Dev mail catcher (web UI) |
| `live-data` | `8008` | `8000` | `tcp` | Live Data API |
| `signature` | `8009` | `8000` | `tcp` | Signature API |
| `postgres` | `8080` | `5432` | `tcp` | PostgreSQL — eight logical databases (crm_db, billing_local, …) |
| `keycloak-db` | `8081` | `5432` | `tcp` | PostgreSQL Keycloak |
| `keycloak` | `8082` | `8080` | `tcp` | Keycloak Authentication |
| `jaeger` | `8084` | `6831` | `udp` | Jaeger Collector |
| `jaeger` | `8085` | `16686` | `tcp` | Jaeger UI |
| `krakend` | `8086` | `8080` | `tcp` | API Gateway |
| `reverse-proxy` | `8087` | `80` | `tcp` | HTTP reverse proxy |
| `reverse-proxy` | `8088` | `443` | `tcp` | HTTPS reverse proxy |
| `crm-backend` | `127.0.0.1:8089` | `80` | `tcp` | Backend API — loopback only |
| `crm-frontend` | `8090` | `80` | `tcp` | Frontend interface |
| `minio` | `8091` | `9000` | `tcp` | MinIO API |
| `minio` | `8092` | `9001` | `tcp` | MinIO Console |
| `redis` | `127.0.0.1:8093` | `6379` | `tcp` | Redis (realtime) — loopback only |
| `nats` | `8094` | `4222` | `tcp` | NATS client |
| `nats` | `8095` | `8222` | `tcp` | NATS monitoring |
| `best-address` | `127.0.0.1:8096` | `8080` | `tcp` | BeST address API — loopback only |
| `dso-lookup` | `127.0.0.1:8097` | `8000` | `tcp` | DSO lookup API — loopback only |

`mosquitto` is published on the host **loopback only** (`127.0.0.1:1883`): the
dev listener is plaintext, and a bare `1883:1883` would bind every interface and
put the broker on your LAN. It is there for host-side tools such as the connector
simulator; production devices use 8883 with TLS, which the dev broker does not
have. `live-data-worker` and `live-data-scheduler` publish no port.

## Translations

OptimCE ships in **French, English, Dutch, and German**. Each service keeps its
own message catalog in its own repository — the frontend UI strings, and the API
error messages returned by the backend and the Python services — all as nested
JSON.

These catalogs are translated on [Weblate](https://weblate.org/), a libre
web-based continuous localization platform, which hosts OptimCE free of charge
under its Libre plan for free software. The `optimce` project there carries one
component per repository, and Weblate commits approved translations straight
back to each service repository.

**[Translate OptimCE on Weblate →](https://hosted.weblate.org/engage/optimce/)**

The translated versions of this README (`docs/README.fr.md`, `docs/README.de.md`,
`docs/README.nl.md`) are maintained by hand and are not part of the Weblate
project.

## Contributing

Contributions are welcome! Please read the
[contributing guidelines](CONTRIBUTING.md) and our
[Code of Conduct](CODE_OF_CONDUCT.md) before opening an issue or pull request.

## Security

To report a security vulnerability, please follow the
[security policy](SECURITY.md) — do not open a public issue.

## License

This project is licensed under the [Apache License 2.0](LICENSE).
