#!/usr/bin/env bash
#
# sync-realm.sh - bring the RUNNING realm in line with what a realm import
# cannot reach.
#
# `--import-realm` skips a realm that already exists, so nothing added to the
# realm template ever reaches a dev database that is already populated, or the
# production realm. This one-shot applies those settings to whatever realm is
# live, new or old, and is safe to run any number of times:
#
#   1. `kc-admin-api` becomes a default client scope of the backend's service
#      account client. Since Keycloak 26.8.2 the admin REST API refuses a token
#      whose audience lacks it (401), and the upgrade only attaches it to
#      admin-cli and security-admin-console. Without it, crm-backend cannot
#      create, rename or delete a community, nor change a member's role.
#
#   2. The optional social login providers (google, microsoft, facebook) are
#      created, updated or disabled from environment variables, so client ids
#      and secrets never live in a repository:
#
#        AUTH_IDP_<NAME>_CLIENT_ID + AUTH_IDP_<NAME>_CLIENT_SECRET
#          both set    -> provider created or updated, enabled
#          neither set -> provider disabled if it exists (never deleted: the
#                         accounts users already linked to it survive)
#          only one    -> error, the provider is left as it is
#        AUTH_IDP_MICROSOFT_TENANT_ID  (optional) common | organizations |
#                                      consumers | <tenant id or domain>
#
#   3. The realm's display name, when it has none: Keycloak then falls back to
#      the technical name, so every login page was titled "Sign in to
#      optimce-realm" and the emails named "optimce-realm". A name an
#      administrator already set is kept.
#        KEYCLOAK_REALM_DISPLAY_NAME   (optional, default: OptimCE)
#
#   4. Keycloak's own email, and with it "forgot password". Keycloak sends its
#      emails itself, over SMTP only: the transport of notification-dispatch
#      (EMAIL_TRANSPORT, SMTP_*, BREVO_API_KEY) does not reach it.
#
#        KEYCLOAK_SMTP_HOST      empty -> email settings and the "forgot
#                                password" switch are left as they are
#                                set   -> both are written, the switch ON
#        KEYCLOAK_SMTP_PORT      (default 587)
#        KEYCLOAK_SMTP_USERNAME + KEYCLOAK_SMTP_PASSWORD   both required,
#                                unless KEYCLOAK_SMTP_AUTH=false
#        KEYCLOAK_SMTP_STARTTLS  (default true)
#        KEYCLOAK_SMTP_SSL       (default false; implicit TLS, port 465)
#        EMAIL_FROM_ADDRESS (required), EMAIL_FROM_NAME, EMAIL_REPLY_TO
#                                the sender, shared with notification-dispatch
#
#      The switch follows SMTP on purpose: without a mail server the link shows
#      and every reset fails when the email is sent.
#
#   5. The realm's email theme, when it has none: `optimce`, the same theme as
#      the login pages. One set in the console is kept.
#
# It runs inside the Keycloak image itself (bash + kcadm.sh) and authenticates
# as a MASTER realm administrator, not as the backend's service account: that
# account is the very client that lacks the scope until step 1 has run.
#
# Environment:
#   AUTH_REALM                     realm to reconcile (required)
#   AUTH_INTERNAL_URL              Keycloak base URL on the internal network
#                                  (default http://keycloak:8080/keycloak)
#   KEYCLOAK_SYNC_ADMIN_USERNAME   master admin user (default: admin)
#   KEYCLOAK_SYNC_ADMIN_PASSWORD   its password (default:
#                                  KEYCLOAK_BOOTSTRAP_ADMIN_PASSWORD)
#   KEYCLOAK_BACKEND_CLIENT_ID     backend client (default: optimce-backend)
#   KEYCLOAK_SYNC_WAIT_SECONDS     how long to wait for Keycloak (default 180)
#
# Exit status: 0 when the realm matches the environment, 1 otherwise. Secrets
# are never put on a command line: kcadm reads the admin password from
# KC_CLI_PASSWORD, and provider secrets travel in a 0600 temp file.

set -euo pipefail

KCADM=/opt/keycloak/bin/kcadm.sh
KC_URL="${AUTH_INTERNAL_URL:-http://keycloak:8080/keycloak}"
REALM="${AUTH_REALM:-}"
ADMIN_USER="${KEYCLOAK_SYNC_ADMIN_USERNAME:-admin}"
ADMIN_PASSWORD="${KEYCLOAK_SYNC_ADMIN_PASSWORD:-${KEYCLOAK_BOOTSTRAP_ADMIN_PASSWORD:-}}"
BACKEND_CLIENT_ID="${KEYCLOAK_BACKEND_CLIENT_ID:-optimce-backend}"
WAIT_SECONDS="${KEYCLOAK_SYNC_WAIT_SECONDS:-180}"

WORK="$(mktemp -d)"
chmod 700 "$WORK"
CFG="$WORK/kcadm.config"
trap 'rm -rf "$WORK"' EXIT

STATUS=0
SUMMARY=()

log() { printf 'realm-sync: %s\n' "$*"; }
err() { printf 'realm-sync: ERROR: %s\n' "$*" >&2; STATUS=1; }
die() { printf 'realm-sync: ERROR: %s\n' "$*" >&2; exit 1; }

kc() { "$KCADM" "$@" --config "$CFG"; }

# Values from an env file edited on Windows can carry a trailing CR, and a
# stray space is invisible in an editor: either would silently become part of
# a client secret.
trim() {
    local s="${1//$'\r'/}"
    s="${s#"${s%%[![:space:]]*}"}"
    s="${s%"${s##*[![:space:]]}"}"
    printf '%s' "$s"
}

json_string() {
    local s="$1"
    s="${s//\\/\\\\}"
    s="${s//\"/\\\"}"
    s="${s//$'\t'/\\t}"
    s="${s//$'\n'/\\n}"
    printf '"%s"' "$s"
}

[ -n "$REALM" ] || die "AUTH_REALM is not set."
[ -n "$ADMIN_PASSWORD" ] || die "no admin password: set KEYCLOAK_SYNC_ADMIN_PASSWORD (or KEYCLOAK_BOOTSTRAP_ADMIN_PASSWORD)."

# ---------------------------------------------------------------------------
# Log in, waiting for Keycloak to come up. A refused login is fatal at once:
# retrying a wrong password only delays the message.
# ---------------------------------------------------------------------------
login() {
    local deadline=$((SECONDS + WAIT_SECONDS)) out
    log "waiting for Keycloak at ${KC_URL} (up to ${WAIT_SECONDS}s)..."
    while true; do
        if out="$(KC_CLI_PASSWORD="$ADMIN_PASSWORD" kc config credentials \
                --server "$KC_URL" --realm master --user "$ADMIN_USER" 2>&1)"; then
            log "logged in to master as '${ADMIN_USER}'."
            return 0
        fi
        case "$out" in
            *invalid_grant*|*"Invalid user credentials"*|*unauthorized_client*|*"HTTP 401"*)
                die "Keycloak refused '${ADMIN_USER}' on the master realm. Set KEYCLOAK_SYNC_ADMIN_USERNAME / KEYCLOAK_SYNC_ADMIN_PASSWORD to a working master administrator. (${out})"
                ;;
        esac
        if [ "$SECONDS" -ge "$deadline" ]; then
            die "Keycloak did not answer within ${WAIT_SECONDS}s. Last error: ${out}"
        fi
        sleep 3
    done
}

# ---------------------------------------------------------------------------
# Step 1 - the admin API audience scope on the backend client.
# ---------------------------------------------------------------------------
ensure_admin_api_scope() {
    local client_uuid scope_id line id name

    client_uuid="$(kc get clients -r "$REALM" -q clientId="$BACKEND_CLIENT_ID" \
        --fields id --format csv --noquotes)"
    if [ -z "$client_uuid" ]; then
        err "client '${BACKEND_CLIENT_ID}' does not exist in realm '${REALM}'."
        SUMMARY+=("kc-admin-api scope : FAILED (no client ${BACKEND_CLIENT_ID})")
        return 0
    fi

    scope_id=""
    while IFS=, read -r id name; do
        if [ "$name" = "kc-admin-api" ]; then scope_id="$id"; fi
    done < <(kc get client-scopes -r "$REALM" --fields id,name --format csv --noquotes)
    if [ -z "$scope_id" ]; then
        err "realm '${REALM}' has no 'kc-admin-api' client scope. It exists from Keycloak 26.8.2 on: is this server older?"
        SUMMARY+=("kc-admin-api scope : FAILED (scope missing)")
        return 0
    fi

    while IFS= read -r line; do
        if [ "$line" = "kc-admin-api" ]; then
            log "'${BACKEND_CLIENT_ID}' already has the kc-admin-api default scope."
            SUMMARY+=("kc-admin-api scope : present on ${BACKEND_CLIENT_ID}")
            return 0
        fi
    done < <(kc get "clients/${client_uuid}/default-client-scopes" -r "$REALM" \
        --fields name --format csv --noquotes)

    kc update "clients/${client_uuid}/default-client-scopes/${scope_id}" -r "$REALM"
    log "attached kc-admin-api to '${BACKEND_CLIENT_ID}' as a default scope."
    SUMMARY+=("kc-admin-api scope : attached to ${BACKEND_CLIENT_ID}")
}

# ---------------------------------------------------------------------------
# Step 3 - the realm's display name, only when it has none.
# ---------------------------------------------------------------------------
ensure_display_name() {
    local wanted current
    wanted="$(trim "${KEYCLOAK_REALM_DISPLAY_NAME:-}")"
    [ -n "$wanted" ] || wanted="OptimCE"
    current="$(kc get "realms/${REALM}" --fields displayName --format csv --noquotes)"
    current="$(trim "$current")"
    if [ -n "$current" ]; then
        SUMMARY+=("$(printf '%-18s : %s (kept)' "display name" "$current")")
        return 0
    fi
    kc update "realms/${REALM}" -s "displayName=${wanted}"
    log "realm display name set to '${wanted}'."
    SUMMARY+=("$(printf '%-18s : %s (set)' "display name" "$wanted")")
}

# ---------------------------------------------------------------------------
# Step 4 - Keycloak's SMTP server and the "forgot password" switch.
# ---------------------------------------------------------------------------
# flag <variable> <default>: prints true or false, fails on anything else.
flag() {
    local value
    value="$(trim "${!1:-}")"
    value="$(printf '%s' "${value:-$2}" | tr '[:upper:]' '[:lower:]')"
    case "$value" in
        true|false) printf '%s' "$value" ;;
        *) return 1 ;;
    esac
}

ensure_smtp() {
    local label="email (SMTP)" host port user password from name reply_to
    local auth starttls ssl body credentials="" problem=""

    host="$(trim "${KEYCLOAK_SMTP_HOST:-}")"
    if [ -z "$host" ]; then
        SUMMARY+=("$(printf '%-18s : not configured (realm left as it is)' "$label")")
        return 0
    fi

    port="$(trim "${KEYCLOAK_SMTP_PORT:-}")"
    [ -n "$port" ] || port=587
    user="$(trim "${KEYCLOAK_SMTP_USERNAME:-}")"
    password="$(trim "${KEYCLOAK_SMTP_PASSWORD:-}")"
    from="$(trim "${EMAIL_FROM_ADDRESS:-}")"
    name="$(trim "${EMAIL_FROM_NAME:-}")"
    reply_to="$(trim "${EMAIL_REPLY_TO:-}")"

    auth="$(flag KEYCLOAK_SMTP_AUTH true)" || problem="KEYCLOAK_SMTP_AUTH must be true or false"
    starttls="$(flag KEYCLOAK_SMTP_STARTTLS true)" || problem="KEYCLOAK_SMTP_STARTTLS must be true or false"
    ssl="$(flag KEYCLOAK_SMTP_SSL false)" || problem="KEYCLOAK_SMTP_SSL must be true or false"
    case "$port" in *[!0-9]*) problem="KEYCLOAK_SMTP_PORT is not a number" ;; esac
    [ -n "$from" ] || problem="EMAIL_FROM_ADDRESS is empty"
    if [ "$auth" = true ]; then
        [ -n "$password" ] || problem="KEYCLOAK_SMTP_PASSWORD is empty"
        [ -n "$user" ] || problem="KEYCLOAK_SMTP_USERNAME is empty"
        # The two Brevo keys sit side by side in its console, and its relay
        # refuses the API one: caught here, not at a user's first reset.
        case "$password" in
            xkeysib-*) problem="KEYCLOAK_SMTP_PASSWORD holds a Brevo API key (xkeysib-...): the relay needs an SMTP key" ;;
        esac
        credentials=", \"user\": $(json_string "$user"), \"password\": $(json_string "$password")"
    fi

    if [ -n "$problem" ]; then
        err "email: KEYCLOAK_SMTP_HOST is set but ${problem} - email settings left unchanged."
        SUMMARY+=("$(printf '%-18s : FAILED (%s)' "$label" "$problem")")
        return 0
    fi

    body="$WORK/smtp.json"
    (
        umask 077
        cat >"$body" <<EOF
{
  "resetPasswordAllowed": true,
  "smtpServer": {
    "host": $(json_string "$host"),
    "port": "${port}",
    "from": $(json_string "$from"),
    "fromDisplayName": $(json_string "$name"),
    "replyTo": $(json_string "$reply_to"),
    "starttls": "${starttls}",
    "ssl": "${ssl}",
    "auth": "${auth}"${credentials}
  }
}
EOF
    )
    # A partial body: Keycloak leaves every realm setting it does not name as
    # it is. smtpServer itself is replaced as a whole.
    kc update "realms/${REALM}" -f "$body"
    rm -f "$body"
    log "email goes through ${host}:${port} as ${from}; 'forgot password' is on."
    SUMMARY+=("$(printf '%-18s : %s:%s, forgot password on' "$label" "$host" "$port")")
}

# ---------------------------------------------------------------------------
# Step 5 - the realm's email theme, only when it has none.
# ---------------------------------------------------------------------------
ensure_email_theme() {
    local current
    current="$(trim "$(kc get "realms/${REALM}" --fields emailTheme --format csv --noquotes)")"
    if [ -n "$current" ]; then
        SUMMARY+=("$(printf '%-18s : %s (kept)' "email theme" "$current")")
        return 0
    fi
    kc update "realms/${REALM}" -s emailTheme=optimce
    log "realm email theme set to 'optimce'."
    SUMMARY+=("$(printf '%-18s : optimce (set)' "email theme")")
}

# ---------------------------------------------------------------------------
# Step 2 - one social login provider.
#
#   sync_idp <alias> <display name> <button order> <trust email> <extra config JSON members>
#
# The alias equals Keycloak's built-in provider id, so the broker callback is
#   <public Keycloak URL>/realms/<realm>/broker/<alias>/endpoint
# ---------------------------------------------------------------------------
sync_idp() {
    local alias="$1" display="$2" order="$3" trust_email="$4" extra="$5"
    local upper id_var secret_var client_id client_secret exists enabled body

    upper="$(printf '%s' "$alias" | tr '[:lower:]' '[:upper:]')"
    id_var="AUTH_IDP_${upper}_CLIENT_ID"
    secret_var="AUTH_IDP_${upper}_CLIENT_SECRET"
    client_id="$(trim "${!id_var:-}")"
    client_secret="$(trim "${!secret_var:-}")"

    exists=false
    if kc get "identity-provider/instances/${alias}" -r "$REALM" >/dev/null 2>&1; then
        exists=true
    fi

    if [ -z "$client_id" ] && [ -z "$client_secret" ]; then
        if [ "$exists" = false ]; then
            SUMMARY+=("$(printf '%-18s : not configured' "$alias")")
            return 0
        fi
        enabled="$(kc get "identity-provider/instances/${alias}" -r "$REALM" \
            --fields enabled --format csv --noquotes)"
        if [ "$enabled" = "true" ]; then
            kc update "identity-provider/instances/${alias}" -r "$REALM" -s enabled=false
            log "${alias}: no credentials in the environment - provider DISABLED (kept, with its linked accounts)."
            SUMMARY+=("$(printf '%-18s : disabled (credentials removed)' "$alias")")
        else
            SUMMARY+=("$(printf '%-18s : disabled' "$alias")")
        fi
        return 0
    fi

    if [ -z "$client_id" ] || [ -z "$client_secret" ]; then
        local missing="$id_var"
        [ -n "$client_id" ] && missing="$secret_var"
        err "${alias}: ${missing} is empty while its pair is set - provider left unchanged."
        SUMMARY+=("$(printf '%-18s : FAILED (%s missing)' "$alias" "$missing")")
        return 0
    fi

    local extra_members=""
    if [ -n "$extra" ]; then
        extra_members=$',\n    '"$extra"
    fi

    body="$WORK/${alias}.json"
    (
        umask 077
        cat >"$body" <<EOF
{
  "alias": "${alias}",
  "providerId": "${alias}",
  "displayName": $(json_string "$display"),
  "enabled": true,
  "hideOnLogin": false,
  "trustEmail": ${trust_email},
  "storeToken": false,
  "addReadTokenRoleOnCreate": false,
  "linkOnly": false,
  "firstBrokerLoginFlowAlias": "first broker login",
  "config": {
    "clientId": $(json_string "$client_id"),
    "clientSecret": $(json_string "$client_secret"),
    "syncMode": "IMPORT",
    "guiOrder": "${order}"${extra_members}
  }
}
EOF
    )

    if [ "$exists" = true ]; then
        # --merge keeps any setting an administrator added in the console that
        # this script does not manage; the real secret is always re-sent, which
        # Keycloak 26.8 requires whenever the client id or tenant changes.
        kc update "identity-provider/instances/${alias}" -r "$REALM" --merge -f "$body"
        log "${alias}: provider updated and enabled."
        SUMMARY+=("$(printf '%-18s : enabled (updated)' "$alias")")
    else
        kc create identity-provider/instances -r "$REALM" -f "$body"
        log "${alias}: provider created and enabled."
        SUMMARY+=("$(printf '%-18s : enabled (created)' "$alias")")
    fi
    rm -f "$body"
}

login

if ! kc get "realms/${REALM}" --fields realm --format csv --noquotes >/dev/null 2>&1; then
    die "realm '${REALM}' does not exist on ${KC_URL}."
fi

ensure_admin_api_scope
ensure_display_name
ensure_smtp
ensure_email_theme

MICROSOFT_TENANT="$(trim "${AUTH_IDP_MICROSOFT_TENANT_ID:-}")"
[ -n "$MICROSOFT_TENANT" ] || MICROSOFT_TENANT="common"

# Step-up logins (document signing: prompt=login + max_age=0; data export:
# max_age) reach a social account's provider. Unless a provider has a `prompt`
# of its own, Keycloak passes the client's `prompt` on to it - checked on
# 26.8.2 for all three.
#
# Google: does NOT accept prompt=login (only none, consent, select_account; an
# unknown value is refused with a 400), so a fixed `select_account` keeps
# Keycloak from forwarding it: every Google sign-in shows Google's account
# chooser, and a step-up is that chooser. `passMaxAge` is explicitly OFF:
# Google ignores max_age and returns the auth_time of its own, older session,
# and with passMaxAge on Keycloak then refuses the login ("User not
# re-authenticated by the target OpenID Provider") - every export or signing
# step-up of a Google user failed (seen on dev 2026-12-04). It is written as
# "false", not left out, because an update MERGES into the existing provider.
# Google verifies the address it returns, so it is trusted.
sync_idp google "Google" 1 true '"passMaxAge": "false", "prompt": "select_account"'
# Microsoft: accepts the forwarded prompt=login, so signing asks for the
# Microsoft password again. `common` admits personal and work accounts and
# verifies no address, so the email is NOT trusted: linking to an existing
# account always takes a proof: the link emailed to that address (step 4), or
# that account's password when the realm has no SMTP server.
sync_idp microsoft "Microsoft" 2 false "\"tenantId\": $(json_string "$MICROSOFT_TENANT")"
# Facebook: no verified-email guarantee either, and no step-up support (it
# knows neither prompt nor max_age).
sync_idp facebook "Facebook" 3 false ''

log "summary for realm '${REALM}':"
for line in "${SUMMARY[@]}"; do
    printf '  %s\n' "$line"
done

if [ "$STATUS" -ne 0 ]; then
    log "finished WITH ERRORS - see above."
fi
exit "$STATUS"
