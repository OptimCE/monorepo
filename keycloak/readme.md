# Keycloak (dev)

- `Dockerfile` - Keycloak 26.8.2 with the login theme (`optimce-keycloak-theme/`) and the `orgs`
  protocol mapper (`kc-groupid-mapper/`) built in. The `keycloak-realm-sync` service in
  `docker-compose.dev.yml` pins the same image digest: bump both together.
- `realm/dev-config.template.json` - realm source, example data only. `keycloak-config` renders it to the
  gitignored `realm/dev-config.json`; Keycloak imports it only when the realm does not exist yet.
- `realm-sync/sync-realm.sh` - applies to the running realm what an import cannot reach: the `kc-admin-api`
  default scope on `optimce-backend` (since 26.8.2 the admin REST API refuses a token without it), and the
  optional Google / Microsoft / Facebook providers from `AUTH_IDP_*` (see `../.env.dev.local.example`),
  and Keycloak's own SMTP server with the "forgot password" switch, from `KEYCLOAK_SMTP_*`.
  It also sets the realm's email theme to `optimce` when it has none.
  `docker-stack.sh start` runs it; `docker-stack.sh sync-realm` re-runs it alone.

Broker callback to register with a social provider (dev):
`http://localhost:8087/keycloak/realms/optimce-realm/broker/<google|microsoft|facebook>/endpoint`
