#!/usr/bin/env bash
#
# Deploy / bootstrap the Home Cluster (Talos + Flux CD + HashiCorp Vault + ESO).
#
# Fetches the initial Vault ESO bootstrap token from 1Password via the `op` CLI
# (matching home-cluster-talos-config's Talos-Admin vault convention), or accepts
# VAULT_TOKEN / --vault-token directly. No secrets are ever written to disk.
#
# Usage:
#   ./scripts/deploy.sh [options]
#
# Options:
#   --vault-token <token>      Vault ESO token (overrides 1Password / VAULT_TOKEN env)
#   --op-vault <name>          1Password vault name (default: Talos-Admin)
#   --op-vault-token-ref <ref> 1Password secret reference (default: op://<vault>/kubegit-vault-eso-token/token)
#   --no-op                    Do not attempt to fetch the Vault token via 1Password CLI
#   --skip-flux-operator       Skip installing/upgrading the Flux Operator Helm chart
#   --verify-only              Only run reconciliation and health checks
#   --dry-run                  Print actions without modifying the cluster
#   -y, --yes                  Skip interactive confirmation of kubectl context
#   -h, --help                 Show this help message
#
# Environment overrides:
#   OP_VAULT=Talos-Admin
#   OP_VAULT_TOKEN_REF=op://Talos-Admin/kubegit-vault-eso-token/token
#   VAULT_TOKEN=...
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

FLUX_OPERATOR_CHART="oci://ghcr.io/controlplaneio-fluxcd/charts/flux-operator"
FLUX_OPERATOR_VERSION="${FLUX_OPERATOR_VERSION:-}"
FLUX_INSTANCE_MANIFEST="${REPO_ROOT}/flux/clusters/dev/flux-instance.yaml"

VAULT_NAMESPACE="vault"
ESO_NAMESPACE="kube-ops"
ESO_SECRET_NAME="vault-token"
CLUSTER_SECRET_STORE="vault"

OP_VAULT="${OP_VAULT:-Talos-Admin}"
OP_VAULT_TOKEN_REF="${OP_VAULT_TOKEN_REF:-}"
USE_OP=true

SKIP_FLUX_OPERATOR=false
VERIFY_ONLY=false
DRY_RUN=false
AUTO_YES=false
VAULT_TOKEN_ARG="${VAULT_TOKEN:-}"

log()  { printf '[deploy] %s\n' "$*"; }
warn() { printf '[deploy] WARNING: %s\n' "$*" >&2; }
err()  { printf '[deploy] ERROR: %s\n' "$*" >&2; exit 1; }

usage() {
  sed -n '3,27p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --vault-token)
      [[ $# -ge 2 ]] || err "--vault-token requires a value"
      VAULT_TOKEN_ARG="$2"
      shift 2
      ;;
    --op-vault)
      [[ $# -ge 2 ]] || err "--op-vault requires a value"
      OP_VAULT="$2"
      shift 2
      ;;
    --op-vault-token-ref)
      [[ $# -ge 2 ]] || err "--op-vault-token-ref requires a value"
      OP_VAULT_TOKEN_REF="$2"
      shift 2
      ;;
    --no-op)
      USE_OP=false
      shift
      ;;
    --skip-flux-operator)
      SKIP_FLUX_OPERATOR=true
      shift
      ;;
    --verify-only)
      VERIFY_ONLY=true
      shift
      ;;
    --dry-run)
      DRY_RUN=true
      shift
      ;;
    -y|--yes)
      AUTO_YES=true
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      err "Unknown option: $1 (run with --help for usage)"
      ;;
  esac
done

if [[ -z "${OP_VAULT_TOKEN_REF}" ]]; then
  OP_VAULT_TOKEN_REF="op://${OP_VAULT}/kubegit-vault-eso-token/token"
fi

run() {
  if [[ "${DRY_RUN}" == "true" ]]; then
    log "[dry-run] $*"
  else
    "$@"
  fi
}

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || err "Required command not found in PATH: $1"
}

preflight() {
  log "Running preflight checks..."
  require_cmd kubectl
  if [[ "${VERIFY_ONLY}" == "false" && "${SKIP_FLUX_OPERATOR}" == "false" ]]; then
    require_cmd helm
  fi

  [[ -f "${FLUX_INSTANCE_MANIFEST}" ]] || err "Missing FluxInstance manifest: ${FLUX_INSTANCE_MANIFEST}"

  local current_ctx
  current_ctx="$(kubectl config current-context 2>/dev/null || true)"
  [[ -n "${current_ctx}" ]] || err "No active kubectl context. Run './cluster.sh connect' in home-cluster-talos-config first."

  kubectl cluster-info >/dev/null 2>&1 || err "Cannot reach Kubernetes API for context '${current_ctx}'."
  log "Connected to cluster context: ${current_ctx}"

  if [[ "${VERIFY_ONLY}" == "false" && "${DRY_RUN}" == "false" && "${AUTO_YES}" == "false" ]]; then
    read -r -p "[deploy] Proceed with deploying Home Cluster to context '${current_ctx}'? [y/N] " reply
    [[ "${reply}" =~ ^[Yy]$ ]] || err "Aborted by user."
  fi
}

install_flux_operator() {
  if [[ "${SKIP_FLUX_OPERATOR}" == "true" ]]; then
    log "Skipping Flux Operator Helm install (--skip-flux-operator)."
    return
  fi

  local version_args=()
  if [[ -n "${FLUX_OPERATOR_VERSION}" ]]; then
    version_args=(--version="${FLUX_OPERATOR_VERSION}")
    log "Installing/upgrading Flux Operator ${FLUX_OPERATOR_VERSION} into flux-system..."
  else
    log "Installing/upgrading latest Flux Operator into flux-system..."
  fi

  run helm upgrade --install flux-operator "${FLUX_OPERATOR_CHART}" \
    "${version_args[@]}" \
    --namespace flux-system \
    --create-namespace

  if [[ "${DRY_RUN}" == "false" ]]; then
    log "Waiting for flux-operator deployment to become available..."
    kubectl -n flux-system rollout status deployment/flux-operator --timeout=5m
  fi
}

apply_flux_instance() {
  log "Applying FluxInstance (${FLUX_INSTANCE_MANIFEST})..."
  run kubectl apply -f "${FLUX_INSTANCE_MANIFEST}"

  if [[ "${DRY_RUN}" == "false" ]]; then
    log "Waiting for FluxInstance/flux to report Ready..."
    kubectl -n flux-system wait fluxinstance/flux --for=condition=Ready --timeout=5m || \
      warn "FluxInstance did not report Ready within 5m; Flux may still be bootstrapping."
  fi
}

fetch_vault_token_from_op() {
  if [[ "${USE_OP}" != "true" ]]; then
    return 1
  fi
  if ! command -v op >/dev/null 2>&1; then
    log "1Password CLI (op) not found in PATH; skipping 1Password lookup."
    return 1
  fi

  log "Fetching Vault ESO token from 1Password (${OP_VAULT_TOKEN_REF})..."
  local token
  if token="$(op read "${OP_VAULT_TOKEN_REF}" 2>/dev/null)" && [[ -n "${token}" ]]; then
    VAULT_TOKEN_ARG="${token}"
    return 0
  fi

  warn "Could not read '${OP_VAULT_TOKEN_REF}' from 1Password (item may not exist yet or op is not signed in)."
  return 1
}

provision_vault_token() {
  if [[ "${DRY_RUN}" == "true" ]]; then
    if [[ -n "${VAULT_TOKEN_ARG}" ]]; then
      log "[dry-run] Would provision Secret ${ESO_NAMESPACE}/${ESO_SECRET_NAME} from supplied Vault token."
    elif [[ "${USE_OP}" == "true" ]]; then
      log "[dry-run] Would fetch Vault ESO token via 1Password (${OP_VAULT_TOKEN_REF}) and apply Secret ${ESO_NAMESPACE}/${ESO_SECRET_NAME}."
    else
      log "[dry-run] Would check Vault status and Secret ${ESO_NAMESPACE}/${ESO_SECRET_NAME}."
    fi
    return
  fi

  # Ensure kube-ops namespace exists before checking or creating the ESO token secret.
  if ! kubectl get namespace "${ESO_NAMESPACE}" >/dev/null 2>&1; then
    log "Creating namespace ${ESO_NAMESPACE}..."
    kubectl create namespace "${ESO_NAMESPACE}"
  fi

  if [[ -z "${VAULT_TOKEN_ARG}" ]]; then
    fetch_vault_token_from_op || true
  fi

  if [[ -n "${VAULT_TOKEN_ARG}" ]]; then
    log "Provisioning ${ESO_NAMESPACE}/${ESO_SECRET_NAME}..."
    kubectl create secret generic "${ESO_SECRET_NAME}" \
      --namespace="${ESO_NAMESPACE}" \
      --from-literal="token=${VAULT_TOKEN_ARG}" \
      --dry-run=client -o yaml | kubectl apply -f -
    return
  fi

  if kubectl -n "${ESO_NAMESPACE}" get secret "${ESO_SECRET_NAME}" >/dev/null 2>&1; then
    log "Secret ${ESO_NAMESPACE}/${ESO_SECRET_NAME} already exists in the cluster."
    return
  fi

  warn "Secret ${ESO_NAMESPACE}/${ESO_SECRET_NAME} does not exist and no Vault token was available from 1Password or VAULT_TOKEN."

  if kubectl -n "${VAULT_NAMESPACE}" get pod vault-0 >/dev/null 2>&1; then
    log "Checking Vault status on ${VAULT_NAMESPACE}/vault-0..."
    kubectl -n "${VAULT_NAMESPACE}" exec vault-0 -- vault status || true
  else
    log "Vault pod (${VAULT_NAMESPACE}/vault-0) is not running yet. Wait for Flux to reconcile Longhorn and Vault."
  fi

  cat <<EOF

[deploy] Next steps to finish first-time Vault + 1Password + ESO bootstrap:
  1. Wait for vault-0 to start:
       kubectl -n vault get pods -w
  2. Initialize and unseal Vault (store unseal keys and root token securely in 1Password):
       kubectl -n vault exec -it vault-0 -- vault operator init
       kubectl -n vault exec -it vault-0 -- vault operator unseal
  3. Enable KV v2 at 'secret/' and create a scoped read-only ESO policy + token:
       kubectl -n vault exec -it vault-0 -- sh -c '
         vault login
         vault secrets enable -path=secret kv-v2 || true
         vault policy write eso-read - <<POL
         path "secret/data/*" { capabilities = ["read"] }
         path "secret/metadata/*" { capabilities = ["list", "read"] }
         POL
         vault token create -policy=eso-read -orphan -period=720h
       '
  4. Save the scoped ESO token to 1Password (vault '${OP_VAULT}'):
       op item create --category="API Credential" \\
         --vault="${OP_VAULT}" \\
         --title="kubegit-vault-eso-token" \\
         "token[password]=<eso-token>"
  5. Re-run this script (it will fetch the token from 1Password automatically):
       ./scripts/deploy.sh --skip-flux-operator
EOF
}

verify_cluster() {
  if [[ "${DRY_RUN}" == "true" ]]; then
    log "[dry-run] Would verify ClusterSecretStore/${CLUSTER_SECRET_STORE}, ExternalSecrets, and Flux resources."
    return
  fi

  log "Verifying ClusterSecretStore/${CLUSTER_SECRET_STORE}..."
  if kubectl get clustersecretstore "${CLUSTER_SECRET_STORE}" >/dev/null 2>&1; then
    kubectl get clustersecretstore "${CLUSTER_SECRET_STORE}"
  else
    warn "ClusterSecretStore/${CLUSTER_SECRET_STORE} not created yet (Flux may still be reconciling kube-ops)."
  fi

  log "ExternalSecrets status:"
  kubectl get externalsecrets -A 2>/dev/null || warn "ExternalSecret CRD not installed yet."

  log "Flux Kustomizations status:"
  if command -v flux >/dev/null 2>&1; then
    flux get kustomizations -A || true
  else
    kubectl get kustomizations.kustomize.toolkit.fluxcd.io -A || true
  fi
}

main() {
  preflight

  if [[ "${VERIFY_ONLY}" == "true" ]]; then
    verify_cluster
    exit 0
  fi

  install_flux_operator
  apply_flux_instance
  provision_vault_token
  verify_cluster

  log "Bootstrap complete."
}

main "$@"
