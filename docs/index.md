# Home Cluster (`kubegit`)

Welcome to the **Home Cluster** documentation site — compiled automatically from Markdown and Terraform sources in [`Matcham89/home-cluster`](https://github.com/Matcham89/home-cluster).

## Platform Overview

```mermaid
%%{init: {'themeVariables': { 'fontSize': '16px' }, 'flowchart': { 'nodeSpacing': 40, 'rankSpacing': 55, 'padding': 16 }}}%%
flowchart TB
  User["Engineer / Browser"]

  subgraph CF["Cloudflare Zero Trust Edge"]
    direction LR
    Access["Cloudflare Access\n(Google IdP · cjmatcham@gmail.com)"]
    WARP["Cloudflare WARP\n(Private Route: 192.168.1.0/24)"]
    Tunnel["Cloudflare Tunnel\n(home.kubegit.com)"]
    Access --> Tunnel
    WARP --> Tunnel
  end

  subgraph Cluster["Talos Kubernetes Cluster (kubegit · 3 Nodes)"]
    direction TB
    GW["AgentGateway Ingress\n(MetalLB 192.168.1.201)"]
    subgraph Apps["Exposed Web UIs"]
      direction LR
      Grafana["Grafana\n(auth.proxy)"]
      FluxUI["Flux Web UI\n(Anonymous)"]
      Longhorn["Longhorn UI"]
      AGW["AgentGateway UI"]
    end
    GW --> Apps
  end

  subgraph Secrets["Secrets & IaC Plane"]
    direction LR
    OP["1Password\n(Talos-Admin + Home Cluster Flux)"] -.->|Out-of-band push| Vault["HashiCorp Vault\n(Longhorn PVC)"]
    Vault --> ESO["External Secrets Operator\n(ClusterSecretStore/vault)"]
    R2["Cloudflare R2\n(home-cluster-tfstate)"] <--> TF["Terraform\n(GitHub Actions CI/CD)"]
  end

  User -->|HTTPS| Access
  User -->|Private LAN| WARP
  Tunnel --> GW
```

## Quick Links

- **[Cloudflare Zero Trust, WARP & Secrets](cloudflare-zero-trust-and-secrets.md)** — 1Password vs. Vault separation of concerns, Google Auth Access policies, WARP routing, DNS, and R2 Terraform state.
- **[Bootstrap & Disaster Recovery](bootstrap.md)** — End-to-end Talos + Flux (`v2.10.2`) + Vault bootstrap using `scripts/deploy.sh`.
- **[Terraform (Cloudflare)](terraform-cloudflare.md)** — Auto-generated `terraform-docs` inputs, outputs, providers, and resources plus CI/CD workflow.
- **[Flux GitOps Guide](flux-gitops.md)** — Three-layer Flux layout, Kustomize namespace components, and conventions.
- **[Monitoring & Logging](monitoring.md)** — Prometheus, Grafana, Loki, Tempo, Grafana Alloy, and OpenTelemetry Collector.
