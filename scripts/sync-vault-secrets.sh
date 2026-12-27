#!/usr/bin/env bash
#
# Seed and sync Home Cluster application secrets between 1Password ("Home Cluster Flux")
# and in-cluster HashiCorp Vault (vault/vault-0, KV v2 mount "secret").
#
# Convention:
#   1Password item title in "Home Cluster Flux" == Vault KV v2 path under secret/
#   e.g. item "databases/authentik" -> Vault "secret/databases/authentik"
#
# Usage:
#   ./scripts/sync-vault-secrets.sh [options]
#
# Options:
#   --generate     Generate any missing internal secrets into 1Password and migrate
#                  reusable external tokens from the legacy 1Password vault before syncing
#   --sync-only    Only push existing items from 1Password into Vault (default)
#   -h, --help     Show this help message
#
# Environment overrides:
#   OP_SECRETS_VAULT="Home Cluster Flux"
#   OP_ADMIN_VAULT="Talos-Admin"
#   OP_LEGACY_VAULT="kubernetes secrets store"
#   OP_VAULT_INIT_DOC="kubegit-vault-init.json"
#
set -euo pipefail

OP_SECRETS_VAULT="${OP_SECRETS_VAULT:-Home Cluster Flux}"
OP_ADMIN_VAULT="${OP_ADMIN_VAULT:-Talos-Admin}"
OP_LEGACY_VAULT="${OP_LEGACY_VAULT:-kubernetes secrets store}"
OP_VAULT_INIT_DOC="${OP_VAULT_INIT_DOC:-kubegit-vault-init.json}"

DO_GENERATE=false

log()  { printf '[vault-sync] %s\n' "$*"; }
warn() { printf '[vault-sync] WARNING: %s\n' "$*" >&2; }
err()  { printf '[vault-sync] ERROR: %s\n' "$*" >&2; exit 1; }

usage() {
  sed -n '3,24p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --generate)  DO_GENERATE=true; shift ;;
    --sync-only) DO_GENERATE=false; shift ;;
    -h|--help)   usage; exit 0 ;;
    *)           err "Unknown option: $1 (run with --help)" ;;
  esac
done

for cmd in op kubectl python3 openssl; do
  command -v "$cmd" >/dev/null 2>&1 || err "Required command not found: $cmd"
done

rand_alnum() {
  local len="${1:-32}"
  python3 -c "import secrets,string; a=string.ascii_letters+string.digits; print(''.join(secrets.choice(a) for _ in range($len)))"
}

rand_urlsafe_32b() {
  python3 -c "import base64,secrets; print(base64.urlsafe_b64encode(secrets.token_bytes(32)).decode())"
}

ensure_vault_exists() {
  if ! op vault get "${OP_SECRETS_VAULT}" >/dev/null 2>&1; then
    log "Creating 1Password vault '${OP_SECRETS_VAULT}'..."
    op vault create "${OP_SECRETS_VAULT}" \
      --description "Home Cluster Flux / HashiCorp Vault application secrets" >/dev/null
  fi
}

item_exists() {
  op item get "$1" --vault "${OP_SECRETS_VAULT}" >/dev/null 2>&1
}

create_item_if_missing() {
  local title="$1"
  shift
  if item_exists "${title}"; then
    log "1Password item '${title}' already exists; keeping existing value."
    return
  fi
  log "Creating 1Password item '${title}' in '${OP_SECRETS_VAULT}'..."
  op item create --category="API Credential" \
    --vault="${OP_SECRETS_VAULT}" \
    --title="${title}" \
    "$@" >/dev/null
}

migrate_legacy_secret() {
  local legacy_title="$1"
  local new_title="$2"
  local target_field="$3"

  if item_exists "${new_title}"; then
    log "1Password item '${new_title}' already exists; skipping migration."
    return
  fi

  local val
  val="$(op item get "${legacy_title}" --vault "${OP_LEGACY_VAULT}" --format=json 2>/dev/null | python3 -c '
import json, sys
try:
    d = json.load(sys.stdin)
except Exception:
    sys.exit(1)
for pref in ("credential", "password", "token", "api-token", "secret", "notesPlain"):
    for f in d.get("fields", []):
        if f.get("value") and (f.get("id") == pref or (f.get("label") or "").lower() == pref):
            print(f["value"], end="")
            sys.exit(0)
for f in d.get("fields", []):
    if f.get("value") and f.get("type") in ("CONCEALED", "STRING") and f.get("id") not in ("username", "filename", "type", "hostname"):
        print(f["value"], end="")
        sys.exit(0)
sys.exit(1)
' || true)"

  if [[ -n "${val}" ]]; then
    log "Migrating '${legacy_title}' -> '${new_title}' (${target_field})..."
    op item create --category="API Credential" \
      --vault="${OP_SECRETS_VAULT}" \
      --title="${new_title}" \
      "${target_field}[password]=${val}" >/dev/null
  else
    warn "Could not read '${legacy_title}' from '${OP_LEGACY_VAULT}'; creating placeholder '${new_title}'."
    create_item_if_missing "${new_title}" "${target_field}[password]=REPLACE_ME"
  fi
}

generate_missing_secrets() {
  ensure_vault_exists

  # Internal database credentials
  create_item_if_missing "databases/postgres-superuser" \
    "username[text]=postgres" \
    "password[password]=$(rand_alnum 32)"
  create_item_if_missing "databases/authentik" \
    "username[text]=authentik" \
    "password[password]=$(rand_alnum 32)"
  create_item_if_missing "databases/agentdesktop" \
    "username[text]=agentdesktop" \
    "password[password]=$(rand_alnum 32)"

  # Internal SeaweedFS / Loki S3 credentials
  create_item_if_missing "storage/seaweedfs-s3" \
    "access_key[text]=$(rand_alnum 20)" \
    "secret_key[password]=$(rand_alnum 40)"

  # Internal Authentik OIDC client credentials
  create_item_if_missing "monitoring/grafana-oauth" \
    "client_id[text]=$(rand_alnum 32)" \
    "client_secret[password]=$(rand_alnum 64)"
  create_item_if_missing "flux-system/flux-web-client" \
    "client-id[text]=$(rand_alnum 32)" \
    "client-secret[password]=$(rand_alnum 64)"
  create_item_if_missing "agentdesktop/oauth2-proxy" \
    "client-id[text]=$(rand_alnum 32)" \
    "client-secret[password]=$(rand_alnum 64)" \
    "cookie-secret[password]=$(rand_urlsafe_32b)"

  # External tokens migrated from legacy vault where available
  migrate_legacy_secret "CLOUDFLARE_TUNNEL_TOKEN"    "cloudflare/tunnel-token" "token"
  migrate_legacy_secret "HOLMESGPT_ANTHROPIC_API_KEY" "agentgateway/anthropic"  "Authorization"
  migrate_legacy_secret "KAGENT_OPENAI_API_KEY"       "agentgateway/openai"     "Authorization"
  migrate_legacy_secret "OPENROUTER_API_KEY"          "agentgateway/openrouter" "Authorization"

  # External tokens that must be filled in manually in 1Password
  create_item_if_missing "cloudflare/api-token" "api-token[password]=REPLACE_ME"
  create_item_if_missing "agentgateway/google"  "Authorization[password]=REPLACE_ME"
}

sync_op_to_vault() {
  log "Reading Vault root token from 1Password (${OP_ADMIN_VAULT}/${OP_VAULT_INIT_DOC})..."
  local root_token
  root_token="$(op document get "${OP_VAULT_INIT_DOC}" --vault "${OP_ADMIN_VAULT}" | python3 -c 'import json,sys; print(json.load(sys.stdin)["root_token"])')"
  [[ -n "${root_token}" ]] || err "Failed to read root_token from ${OP_ADMIN_VAULT}/${OP_VAULT_INIT_DOC}"

  local items_json
  items_json="$(op item list --vault "${OP_SECRETS_VAULT}" --format=json)"

  local titles
  titles="$(python3 -c 'import json,sys; [print(i["title"]) for i in sorted(json.loads(sys.argv[1]), key=lambda x: x["title"])]' "${items_json}")"

  local skipped=()
  local synced=0

  while IFS= read -r title; do
    [[ -n "${title}" ]] || continue
    [[ "${title}" == */* ]] || { warn "Skipping non-path item '${title}'"; continue; }

    local payload
    payload="$(op item get "${title}" --vault "${OP_SECRETS_VAULT}" --format=json | python3 -c '
import json, sys
d = json.load(sys.stdin)
skip_ids = {"notesPlain", "type", "filename", "validFrom", "expires", "hostname"}
out = {}
for f in d.get("fields", []):
    val = f.get("value")
    if not val:
        continue
    fid = f.get("id", "")
    label = f.get("label", "")
    if fid in skip_ids or label in ("notesPlain", "type", "filename", "valid from", "expires", "hostname"):
        continue
    if val == "REPLACE_ME":
        print("__PLACEHOLDER__")
        sys.exit(0)
    out[label or fid] = val
if not out:
    sys.exit(0)
print(json.dumps(out))
')"

    if [[ "${payload}" == "__PLACEHOLDER__" ]]; then
      skipped+=("${title}")
      warn "Skipping '${title}' (still set to REPLACE_ME in 1Password '${OP_SECRETS_VAULT}')."
      continue
    fi
    if [[ -z "${payload}" ]]; then
      warn "Skipping '${title}' (no fields populated)."
      continue
    fi

    log "Writing secret/${title} -> HashiCorp Vault..."
    printf '%s' "${payload}" | kubectl -n vault exec -i vault-0 -- \
      env VAULT_TOKEN="${root_token}" vault kv put -mount=secret "${title}" - >/dev/null
    synced=$((synced + 1))
  done <<< "${titles}"

  log "Synced ${synced} secret(s) from 1Password ('${OP_SECRETS_VAULT}') to HashiCorp Vault."
  if [[ ${#skipped[@]} -gt 0 ]]; then
    warn "Populate these placeholder item(s) in 1Password '${OP_SECRETS_VAULT}' and re-run ./scripts/sync-vault-secrets.sh:"
    for s in "${skipped[@]}"; do
      printf '  - %s\n' "${s}" >&2
    done
  fi
}

force_eso_sync() {
  log "Triggering ExternalSecrets refresh across cluster..."
  local ts
  ts="$(date +%s)"
  kubectl get externalsecrets -A -o jsonpath='{range .items[*]}{.metadata.namespace}{" "}{.metadata.name}{"\n"}{end}' | \
    while read -r ns name; do
      [[ -n "${ns}" && -n "${name}" ]] || continue
      kubectl -n "${ns}" annotate externalsecret "${name}" force-sync="${ts}" --overwrite >/dev/null 2>&1 || true
    done
  sleep 4
  kubectl get externalsecrets -A
}

main() {
  if [[ "${DO_GENERATE}" == "true" ]]; then
    generate_missing_secrets
  fi
  sync_op_to_vault
  force_eso_sync
  log "Done."
}

main "$@"
