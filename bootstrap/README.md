# Flux Bootstrap (Talos Home Cluster)

This runbook covers bootstrapping the Talos `home-cluster` with Flux CD, HashiCorp Vault, and the [1Password CLI (`op`)](https://developer.1password.com/docs/cli/) for the single initial bootstrap secret.

## Quick Start

1. Connect your local `kubectl` context from `home-cluster-talos-config`:

   ```bash
   cd ~/home-cluster-talos-config && ./cluster.sh connect
   ```

2. Run the bootstrap script from this repo:

   ```bash
   ./scripts/deploy.sh
   ```

`./scripts/deploy.sh` installs the Flux Operator, applies `flux/clusters/dev/flux-instance.yaml`, and automatically fetches the Vault ESO token from 1Password (`op://Talos-Admin/kubegit-vault-eso-token/token`) to provision `kube-ops/vault-token` in memory without touching disk.

- Override the 1Password vault or item reference with `OP_VAULT=...` / `--op-vault` or `OP_VAULT_TOKEN_REF=...` / `--op-vault-token-ref`.
- Pass `VAULT_TOKEN='<token>'` (or `--vault-token`) to bypass 1Password.
- Run `./scripts/deploy.sh --verify-only` at any time to check `ClusterSecretStore/vault`, `ExternalSecret`s, and Flux Kustomizations.

## Secret Backend Contract

HashiCorp Vault is the only in-cluster external secret backend (Bitwarden and the in-cluster 1Password Connect operator have been retired to `deprecated/`). The 1Password CLI (`op`) is only used out-of-band on your workstation during bootstrap — matching `home-cluster-talos-config/cluster.sh`.

- **Flux Git sync**: `home-cluster` is public over HTTPS, so Flux requires no Git credentials.
- **Vault**: Runs in standalone persistent mode on Longhorn (`flux/apps/base/vault/app/helmrelease.yaml`).
- **External Secrets Operator**: Uses `ClusterSecretStore/vault` (`flux/apps/base/kube-ops/external-secrets/store/clustersecretstore.yaml`) pointing at `http://vault.vault.svc:8200` (KV v2 mount `secret`).
- **Bootstrap secret**: `kube-ops/vault-token` (key `token`) is the only initial cluster secret required. Store the scoped read-only ESO token in 1Password (`Talos-Admin` vault, item `kubegit-vault-eso-token`, field `token`).
- **Application secrets**: Stored in the **`Home Cluster Flux`** 1Password vault using 1-to-1 item titles matching each Vault KV v2 path (e.g. `databases/postgres-superuser`, `storage/seaweedfs-s3`, `cloudflare/tunnel-token`, `cloudflare/api-token`), and populated into HashiCorp Vault under `secret/<path>`.
- **Cloudflare Access, Tunnel, WARP & DNS**: Managed in [`terraform/cloudflare/`](../terraform/cloudflare/README.md) with off-cluster R2 state (`home-cluster-tfstate`). See [`docs/cloudflare-zero-trust-and-secrets.md`](../docs/cloudflare-zero-trust-and-secrets.md) for the complete architecture, token permissions, and Vault unseal runbook.
- Keep Vault unseal keys, root tokens, and backups in 1Password — never in Git.

The store cannot become `Ready` until Vault is unsealed and `kube-ops/vault-token` exists.

### One-time 1Password item setup (after first Vault init)

```bash
op item create --category="API Credential" \
  --vault="Talos-Admin" \
  --title="kubegit-vault-eso-token" \
  "token[password]=<scoped-eso-token>"
```

## Manual Bootstrap Steps

### 1. Install Flux Operator (Minimal Bootstrap)

```bash
helm upgrade --install flux-operator oci://ghcr.io/controlplaneio-fluxcd/charts/flux-operator \
  --namespace flux-system \
  --create-namespace
```

### 2. Apply FluxInstance

```bash
kubectl apply -f flux/clusters/dev/flux-instance.yaml
```

Once Flux reconciles `cluster-apps`, it brings up Longhorn, Vault, External Secrets Operator, Kyverno, and the Flux Operator `ResourceSet` (`flux/apps/base/flux-system/flux-operator/`), which takes over management of the Flux Operator Helm release, Web UI, OAuth2/OIDC auth, and Gateway routing.

### 3. Provision `kube-ops/vault-token` via 1Password CLI

```bash
kubectl create secret generic vault-token \
  --namespace=kube-ops \
  --from-literal="token=$(op read 'op://Talos-Admin/kubegit-vault-eso-token/token')" \
  --dry-run=client -o yaml | kubectl apply -f -
```

### 4. Verify Health

```bash
kubectl get clustersecretstore vault
kubectl get externalsecrets -A
flux get kustomizations -A
```

---

## Disaster Recovery

### Full Cluster Rebuild

1. Restore cluster access via `home-cluster-talos-config/cluster.sh connect`.
2. Run `./scripts/deploy.sh` (installs Flux, applies `FluxInstance`, and pulls `kubegit-vault-eso-token` from 1Password into `kube-ops/vault-token`).
3. Unseal or restore Vault using your unseal keys from 1Password.

### Vault Pod Restarted / Sealed

Unseal Vault using your stored unseal keys, then confirm `ClusterSecretStore/vault` reports `Ready`.

### FluxInstance Deleted

```bash
kubectl apply -f flux/clusters/dev/flux-instance.yaml
```

### ResourceSet Deleted

Auto-recreates from Kustomization `flux-system-flux-operator` in Git.
