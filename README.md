# home-cluster

Flux CD v2 GitOps repository for a 3-node bare-metal [Talos Linux](https://www.talos.dev/) Kubernetes home cluster (`kubegit`).

Git is the source of truth: Flux reconciles the cluster from `main`, and no secrets are stored in this repository.

## Quick Start

1. Connect your workstation to the Talos cluster via [`home-cluster-talos-config`](https://github.com/Matcham89/home-cluster-talos-config):
   ```bash
   ./cluster.sh connect
   ```
2. Bootstrap Flux Operator, `FluxInstance`, and the Vault ESO token (fetched via 1Password CLI):
   ```bash
   ./scripts/deploy.sh
   ```

See [bootstrap/README.md](bootstrap/README.md) for full bootstrap and disaster-recovery instructions.

## Repository Layout

```
flux/
├── clusters/dev/          # Flux entrypoint (FluxInstance + root cluster-apps Kustomization)
├── apps/
│   ├── base/              # Shared Kubernetes manifests (HelmReleases, policies, workloads)
│   └── dev/               # Environment Flux Kustomizations (ks.yaml)
└── infra/                 # Reusable Kustomize namespace components (restricted / privileged)
scripts/                   # Operational & bootstrap scripts (deploy.sh)
bootstrap/                 # Cluster bootstrap and Vault runbook
terraform/                 # Out-of-cluster Terraform configuration
docs/                      # Architecture and troubleshooting notes
deprecated/                # Retired workloads kept for reference (never reconciled by Flux)
```

## Architecture

### Granular Flux Kustomizations
Each service, operator, and sub-component has its own Flux `Kustomization` (`ks.yaml`) with explicit `dependsOn` ordering, health checks, and pruning.

### Namespace Templates (`flux/infra/`)
Namespaces are templated via Kustomize Components:
- `namespace` — Restricted Pod Security Standard (app namespaces such as `databases`, `vault`)
- `namespace-privileged` — Privileged Pod Security Standard (system/storage/observability namespaces such as `longhorn-system`, `monitoring`, `storage`, `kube-ops`, `agentgateway-system`)

### Secrets Separation of Concerns
- **1Password (`Talos-Admin` + `Home Cluster Flux`)**: Engineer-facing source of truth (never connected to the cluster).
- **HashiCorp Vault (`vault/vault-0`)**: In-cluster runtime store backed by Longhorn; External Secrets Operator (`ClusterSecretStore/vault`) reads from `secret/<domain>/<name>` using a scoped read-only token (`kube-ops/vault-token`).

## Deployed Stack

- **GitOps & Policy**: Flux CD (`v2.10.2`), Flux Operator (Web UI), Kyverno (image tag & privileged-pod enforcement)
- **Secrets & TLS**: HashiCorp Vault (standalone persistent), External Secrets Operator, Cert-Manager
- **Networking & Ingress**: MetalLB (`192.168.1.201-209`), AgentGateway (Gateway API), Cloudflare Tunnel (`cloudflared`)
- **Storage & Databases**: Longhorn, SeaweedFS (S3), CloudNativePG (2-instance Postgres)
- **Observability**: kube-prometheus-stack (Prometheus, Alertmanager, Grafana), Loki, Tempo, Grafana Alloy, OpenTelemetry Collector
- **Edge Auth & Private Access**: Cloudflare Access (Google IdP), Cloudflare WARP (`192.168.1.0/24`), Cloudflare Tunnel (`cloudflared`)
- **Terraform (`terraform/cloudflare/`)**: Manages Cloudflare Access, Tunnel, WARP route, DNS CNAMEs, and cert-manager DNS-01 token with off-cluster Cloudflare R2 state (`home-cluster-tfstate`)
- **Utilities**: Metrics Server, External Services (EndpointSlices)
- **Agents**: `puck-agent` runs on Agent Substrate and can be triggered from GitHub Issues labeled `puck`

See [docs/cloudflare-zero-trust-and-secrets.md](docs/cloudflare-zero-trust-and-secrets.md) for the full Cloudflare Zero Trust, WARP, Vault, and 1Password architecture reference.
