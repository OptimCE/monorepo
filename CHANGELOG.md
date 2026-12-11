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
