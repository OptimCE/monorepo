# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Fixed

- **"Forgot password" sends its email.** Keycloak had no SMTP server, so the
  link showed and every reset failed. `keycloak-realm-sync` now writes one into
  the realm from the new `KEYCLOAK_SMTP_*` (Mailpit in dev) and turns the
  switch on with it; an empty `KEYCLOAK_SMTP_HOST` leaves the realm as it is.
  With SMTP set, linking a social account to an existing one goes through an
  emailed link instead of that account's password.
- Keycloak's emails look like the app's: email theme `optimce` (theme v0.2.0),
  set by `keycloak-realm-sync` on a realm that has none. Both families carry the
  logo and OptimCE's green.
- The links in the dev emails work: notification-dispatch's `APP_URL` now has
  the port (`http://localhost:8087`).

### Changed

- `allocation-key-generation` no longer writes in the CRM's keys: crm-backend saves
  the generated ones, and `postgres-init` withdraws the privilege.
- `postgres/verify/`: `positive-writes.sh` has administrative-document write an audit
  entry twice with one `idempotency_key` and get one row, and upsert its episode on the
  four-column key of `regulatory_link_status` (`episode_no`, one row per stay);
  `isolation.sh` adds `episode_no` to the columns it may not rewrite. The grants do
  not change (`30-crm-grants.sql`: comments only). Needs crm-backend's
  `2026-12-24_regulatory_episode_no.sql` and `2026-12-24_audit_log_idempotency_key.sql`
  (optimce-migrator `optimce-crm` 27 and 28).
- Keycloak 26.5.5 → **26.8.2** (`keycloak/Dockerfile`, digest-pinned): the
  first image whose JDK fixes CVE-2026-114938 ("Java4Shell"). The dev realm
  migrates in place at boot (rehearsed on a copy, then on dev: users,
  credentials, groups, memberships, clients and signing keys unchanged).
  Dropped the dead `KEYCLOAK_ADMIN*`, `KEYCLOAK_IMPORT` and `KC_HOSTNAME_PORT`;
  the issuer KrakenD pins is unchanged.
- Login theme v0.1.0 (Keycloakify 11.16.4, natively named `optimce`; the
  Dockerfile's rename/re-zip stage is gone) and group mapper 1.0.1 (26.8.2 SPI,
  unit tests).

### Added

- **Whether an allocation key is standard.** Creating, editing, viewing, simulating
  and generating a key all say whether it is invalid, standard, non-standard or not
  evaluated for the community's regulator, with every reason. crm-backend holds the
  rules; their figures and the assumptions to confirm are in the new
  `reference/key-rules.json`, mounted in the workers of `simulation-key` and
  `allocation-key-generation` too. Only the CWaPE has rules: a community of another
  regulator reads "not evaluated".

- **A meter and its records can be dated in the past**, for a community that existed
  before OptimCE: the start date of a record already begun can be corrected, and meters
  the grid operator already authorises join an operation with nothing to notify. Deploy
  order: `administrative-document` before or with `crm-backend`, then `crm-frontend`; no
  SQL.

- **A sharing operation's territory follows its type**: one commune and an
  optional building address for a sharing within a building; one commune for a
  CER unless a legal ground allows more (AGW of 17 March 2023, art. 24); any number
  for a CEC; neighbourhoods per commune for CER and CEC. Deploy order: the
  optimce-migrator CRM migration 23 BEFORE the crm-backend image. The data export
  contract moves to 1.1 (three optional fields in `crm/sharing-operations.json`),
  copied into crm-backend and the 7 Python annexes; `scripts/check-export-parity.sh`
  passes.

- **`keycloak-realm-sync`** (profile `realm-sync`, run by `docker-stack start`
  and by the new `docker-stack sync-realm`): applies to the running realm what
  `--import-realm` cannot. It attaches the `kc-admin-api` default scope to
  `optimce-backend` - required since 26.8.2, whose admin API refuses the
  backend's token without it (community creation failed with 401) - and
  creates, updates or disables the optional Google, Microsoft and Facebook
  login providers from `AUTH_IDP_*`. It also gives the realm the display name
  "OptimCE" when it has none: every login page was titled "Sign in to
  optimce-realm" (the realm templates now set it too).
- `.env.dev.local` (gitignored, template `.env.dev.local.example`): where a
  developer puts social login credentials; never in the committed `.env.dev`.
- Social login section in the four READMEs (provider setup, redirect URIs,
  account linking, step-up behaviour per provider).
- nginx: a rate limit on password reset emails, the same as production's. Ten
  `POST`s of Keycloak's "forgot password" form at once per client address, then
  one a minute, answered 429 beyond. Nothing else under `/keycloak/` is limited.
  In dev every client has the same address, so this is the whole stack's
  allowance; restarting the reverse proxy resets it.
