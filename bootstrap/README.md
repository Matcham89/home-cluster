# Flux Bootstrap (Talos Home Cluster)

This runbook covers bootstrapping the Talos `home-cluster` with Flux CD and HashiCorp Vault.

## Quick Start

Use the automated bootstrap script:

```bash
./scripts/deploy.sh
```

Once Vault is initialized and unsealed, provision the External Secrets Operator token and verify:

```bash
VAULT_TOKEN='<scoped-eso-token>' ./scripts/deploy.sh --skip-flux-operator
```

Run `./scripts/deploy.sh --verify-only` at any time to check `ClusterSecretStore/vault`, `ExternalSecret`s, and Flux Kustomizations.

## Secret Backend Contract

HashiCorp Vault is the only external secret backend in this repository (Bitwarden and 1Password have been retired to `deprecated/`).

- Vault runs in standalone persistent mode on Longhorn (`flux/apps/base/vault/app/helmrelease.yaml`).
- The External Secrets Operator `ClusterSecretStore` is named `vault` (`flux/apps/base/kube-ops/external-secrets/store/clustersecretstore.yaml`).
- It connects to `http://vault.vault.svc:8200` and reads KV v2 secrets from the `secret` mount.
- It authenticates using Kubernetes Secret `kube-ops/vault-token` (key `token`), provisioned out-of-band. Use a token scoped to the paths ESO needs, not a Vault root token.
- Unseal keys, root tokens, and Vault backups are kept outside this repository. Never commit token material or generated Secret YAML.

The store cannot become `Ready` until Vault is unsealed and `kube-ops/vault-token` exists.

## Manual Bootstrap Steps

### 1. Install Flux Operator (Minimal Bootstrap)

```bash
helm install flux-operator oci://ghcr.io/controlplaneio-fluxcd/charts/flux-operator \
  --version=0.38.1 \
  --namespace flux-system \
  --create-namespace
```

### 2. Apply FluxInstance

```bash
kubectl apply -f flux/clusters/dev/flux-instance.yaml
```

Once Flux reconciles `cluster-apps`, it brings up Longhorn, Vault, External Secrets Operator, Kyverno, and the Flux Operator `ResourceSet` (`flux/apps/base/flux-system/flux-operator/`), which takes over management of the Flux Operator Helm release, Web UI, OAuth2/OIDC auth, and Gateway routing.

### 3. Initialize, Unseal, and Connect Vault

1. Initialize and unseal `vault-0` using your out-of-band Vault procedure.
2. Enable KV v2 on `secret/` and issue a scoped read-only ESO token.
3. Create `kube-ops/vault-token` (without writing to disk):

```bash
kubectl create secret generic vault-token \
  --namespace=kube-ops \
  --from-literal="token=${VAULT_TOKEN}" \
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

Run `./scripts/deploy.sh`, restore or initialize/unseal Vault, then re-run with `VAULT_TOKEN=... ./scripts/deploy.sh --skip-flux-operator`.

### Vault Pod Restarted / Sealed

Unseal Vault using your stored unseal keys, then confirm `ClusterSecretStore/vault` reports `Ready`.

### FluxInstance Deleted

```bash
kubectl apply -f flux/clusters/dev/flux-instance.yaml
```

### ResourceSet Deleted

Auto-recreates from Kustomization `flux-system-flux-operator` in Git.
