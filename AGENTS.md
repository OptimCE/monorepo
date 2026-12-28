# DevOps Notes

## Context
This repo is the development monorepo, it uses git submodules to centralize all the content of the project and orchestrate a development environment to ease the testing development loop.

The app developed here is a classic nodeJS backend + Angular frontend with authentication managed by keycloak.

## Stack Management

Use `docker-stack.sh` to manage the CRM stack:
- `./docker-stack.sh start` - Start all services (automatically builds keycloakify theme), then sync the Keycloak realm
- `./docker-stack.sh stop` - Stop all services
- `./docker-stack.sh restart` - Restart all services
- `./docker-stack.sh start --pull` - Pull images before starting (not the default)
- `./docker-stack.sh start --no-build` - Start without rebuilding images (keeps the current theme build)
- `./docker-stack.sh start --skip-init` - Skip the init profile (config generation)
- `./docker-stack.sh start -s swagger-doc-gen` - Start only one service
- `./docker-stack.sh stop -s krakend` - Stop only one service
- `./docker-stack.sh restart -s keycloak` - Restart only one service
- `./docker-stack.sh sync-realm` - Re-apply the realm settings an import cannot reach (kc-admin-api scope, social login providers, SMTP + forgot password)

## Key Files

- `docker-compose.dev.yml` - Dev environment orchestration file
- `.env.dev` - Dev environment variables (committed: no real secrets)
- `.env.dev.local` - Local, gitignored overrides read by `keycloak-realm-sync` (social login client ids and secrets); template `.env.dev.local.example`
- `docker-stack.sh` - Wrapper script for docker-compose
- `keycloak/realm/dev-config.template.json` - Keycloak realm source (dev); `keycloak-config` renders the gitignored `keycloak/realm/dev-config.json`, imported only when the realm does not exist yet
- `keycloak/realm-sync/sync-realm.sh` - One-shot run after every start: attaches `kc-admin-api` to `optimce-backend` (Keycloak 26.8.2 refuses admin API tokens without it) creates/updates/disables the Google, Microsoft and Facebook providers from `AUTH_IDP_*`, sets the realm display name "OptimCE" when empty, and writes Keycloak's own SMTP server plus the "forgot password" switch from `KEYCLOAK_SMTP_*` (Mailpit in dev, Brevo's relay in production), and sets the email theme `optimce` when empty
- `krakend/config/krakend.json` - KrakenD API gateway configuration
- `nginx/conf.d/default.conf` - Reverse proxy configuration
- `nginx/conf.d.proxy-common-header.conf` - Common configuration for service behind nginx
- `crm-frontend-config/config.json` - Frontend runtime config

### Docker image

- `crm-backend` - Backend api of the app
- `crm-outbox-relay` - Same image as `crm-backend`, its own process: publishes the CRM's outbox to NATS (`core.evt.*`), which the administrative-document annexe consumes
- `crm-frontend` - Angular interface to interact with the api
- `krakend/swagger2krakend` - Python parser translating yaml openapi file to krakend config file
- `keycloak` - Keycloak 26.8.2 + the theme and `keycloak/kc-groupid-mapper` (the `orgs` claim) baked in by `keycloak/Dockerfile`
- `signature` / `signature-worker` - Electronic signature annexe (API + pyHanko seal worker); `signature-test-pki` is its dev-only test CA, TSA and seal (Certomancer). A step-up check reads the token's `auth_time`, which only a browser login sets (a password-grant token has none)

### Keycloakify Theme

Custom Keycloak login theme built with Keycloakify, styled with CRM branding (green `#43a047`, DM Sans font). It renders the realm's enabled social login providers itself (`kcContext.social.providers`).

**Location:** `keycloak/optimce-keycloak-theme/` (git submodule)

**Build:** The theme is automatically built during `./docker-stack.sh start` via `keycloak/Dockerfile`.

**Key files:**
- `keycloak/optimce-keycloak-theme/src/login/main.css` - Custom CRM styling
- `keycloak/optimce-keycloak-theme/src/login/KcPage.tsx` - Page router (only `login.ftl` is custom; every other page is Keycloakify's default with our `Template`)
- `keycloak/optimce-keycloak-theme/index.html` - HTML template with font imports
- `keycloak/optimce-keycloak-theme/src/email/` - Keycloak's emails (FreeMarker), same layout as `notification-dispatch/templates/email/_layout.html`; read them in Mailpit (http://localhost:8007)

**Testing the theme:**
```bash
# After starting the stack, open the login page:
open "http://localhost:8087/keycloak/realms/optimce-realm/protocol/openid-connect/auth?client_id=optimce-frontend&redirect_uri=http%3A%2F%2Flocalhost%3A8087%2F&response_type=code&scope=openid"

# Or go to the frontend login:
open http://localhost:8087
```

**Making CSS changes:**
1. Edit `keycloak/optimce-keycloak-theme/src/login/main.css` (fast loop: `npm run storybook` in the theme)
2. Rebuild Keycloak: `docker compose --env-file .env.dev -f docker-compose.dev.yml --profile dev up -d --build keycloak`
3. The theme JAR is built by `keycloak/Dockerfile` and baked into the image (`/opt/keycloak/providers/`)
