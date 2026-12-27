# AGENTS.md

This repository is Flux CD v2 GitOps for the Talos `home-cluster`. Git is the source of truth: Flux reconciles the cluster from `main`, so changes land by editing manifests here, not by applying directly.

## Layout

- `flux/apps/base/` — shared manifests (HelmReleases, policies, workloads).
- `flux/apps/dev/` — environment registrations (`ks.yaml`, kustomizations) for the Talos home cluster.
- `flux/clusters/dev/` — Flux entrypoint and bootstrap (`cluster-apps`, `FluxInstance`, `flux-system`).
- `flux/apps/base/network-policies/` — reusable `shared/` default-deny, DNS, API-server egress, and scrape policies plus per-namespace rules.
- `flux/infra/` — Kustomize Components for namespace templates used by `dev` registrations.
- `scripts/deploy.sh` — Bash bootstrap/deployment script for Flux Operator, `FluxInstance`, and Vault ESO token setup.
- `terraform/cloudflare/` — Cloudflare Zero Trust (Access, Tunnel, WARP, DNS, cert-manager token) Terraform config with off-cluster R2 state (`home-cluster-tfstate`).
- `docs/cloudflare-zero-trust-and-secrets.md` — Reference for Cloudflare Access, WARP, Vault, 1Password, and Terraform setup.
- `deprecated/` — retired workloads and manifests kept for historical reference (never reconciled by Flux).

## How to verify

```bash
kubectl kustomize flux/apps/dev
flate test -p flux/clusters/dev --base=
kyverno test flux/apps/base/kyverno/policies/tests
```

## Rules

- Secrets come from `ExternalSecret` backed by HashiCorp Vault (`ClusterSecretStore/vault`); never commit secrets.
- Pin every image by tag or digest (never `:latest`).
- When removing a Flux `Kustomization`, move retired manifests to `deprecated/` and update dependents' `dependsOn` references in the same change.
- Keep Talos production storage (`longhorn`), Cloudflare Tunnel, OpenTelemetry, and Flux Operator ResourceSet enabled; do not copy k3d/kind local overrides into this repo.
