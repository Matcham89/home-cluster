# Home Cluster (`kubegit`)

Welcome to the **Home Cluster** documentation site — compiled automatically from Markdown and Terraform sources in [`Matcham89/home-cluster`](https://github.com/Matcham89/home-cluster).

## Platform Overview

```mermaid
flowchart LR
  User["Engineer / Browser"] -->|Google Auth| CF["Cloudflare Access\n(kubegit-admin-google)"]
  User -->|WARP 192.168.1.0/24| Tunnel
  CF --> Tunnel["Cloudflare Tunnel\n(home.kubegit.com)"]
  Tunnel --> GW["AgentGateway\n(192.168.1.201)"]
  GW --> Grafana["Grafana\n(auth.proxy)"]
  GW --> FluxUI["Flux Web UI\n(Anonymous)"]
  GW --> Longhorn["Longhorn UI"]
  GW --> AGW["AgentGateway UI"]

  OP["1Password\n(Talos-Admin + Home Cluster Flux)"] -.->|Out-of-band push| Vault["HashiCorp Vault\n(Longhorn PVC)"]
  Vault --> ESO["External Secrets Operator\n(ClusterSecretStore/vault)"]
  R2["Cloudflare R2\n(home-cluster-tfstate)"] <--> TF["Terraform\n(GitHub Actions CI/CD)"]
```

## Quick Links

- **[Cloudflare Zero Trust, WARP & Secrets](cloudflare-zero-trust-and-secrets.md)** — 1Password vs. Vault separation of concerns, Google Auth Access policies, WARP routing, DNS, and R2 Terraform state.
- **[Bootstrap & Disaster Recovery](bootstrap.md)** — End-to-end Talos + Flux (`v2.10.2`) + Vault bootstrap using `scripts/deploy.sh`.
- **[Terraform (Cloudflare)](terraform-cloudflare.md)** — Auto-generated `terraform-docs` inputs, outputs, providers, and resources plus CI/CD workflow.
- **[Flux GitOps Guide](flux-gitops.md)** — Three-layer Flux layout, Kustomize namespace components, and conventions.
- **[Monitoring & Logging](monitoring.md)** — Prometheus, Grafana, Loki, Tempo, Grafana Alloy, and OpenTelemetry Collector.
