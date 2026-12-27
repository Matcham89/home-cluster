# Cloudflare Zero Trust & DNS Terraform

Manages edge authentication, Cloudflare Tunnel routing, WARP private networking, and DNS CNAMEs for `kubegit.com` — replacing in-cluster Authentik.

## What This Manages

- **Reusable Access Policy (`kubegit-admin-google`)**: Strictly allows `cjmatcham@gmail.com` authenticating via the Google IdP.
- **Self-Hosted Access Applications**: `grafana.kubegit.com`, `flux.kubegit.com`, `longhorn.kubegit.com`, `agentgateway.kubegit.com` (all auto-redirecting to Google sign-in via the reusable policy).
- **WARP Private Networking**:
  - `WARP Device Enrollment` Access Application (`type = "warp"`, Google Auth).
  - Tunnel `warp_routing.enabled = true` + private CIDR route `192.168.1.0/24` → `home.kubegit.com` tunnel.
  - Default WARP split-tunnel excludes are split around `192.168.1.0/24` so LAN traffic enters WARP.
- **Cloudflare Tunnel Ingress (`home.kubegit.com`)** & **Proxied DNS CNAMEs** for the active `*.kubegit.com` apps.

## Usage

```bash
cd terraform/cloudflare

# Provide a Cloudflare API token with Access, Tunnel, and Zone DNS Edit permissions
export CLOUDFLARE_API_TOKEN="<token-from-1password>"

terraform init
terraform plan   # imports.tf adopts all existing live resources cleanly
terraform apply
```

## Connecting via WARP

1. Install the **Cloudflare One / WARP** client on your laptop/phone.
2. Open Preferences → Account → **Login to Cloudflare Zero Trust**, enter team name **`kubegit`**, and sign in with Google (`cjmatcham@gmail.com`).
3. Once connected, private LAN IPs in `192.168.1.0/24` (Talos API `192.168.1.180:6443`, MetalLB VIPs `192.168.1.201-209`) route directly over the tunnel.
