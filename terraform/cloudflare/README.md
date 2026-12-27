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

## State Storage

Terraform state (including sensitive token outputs) is stored **off-cluster** in the private Cloudflare R2 bucket **`home-cluster-tfstate`** (`key = "cloudflare/terraform.tfstate"`, native S3 lockfile via `use_lockfile = true`), so state survives a full Talos cluster rebuild and is never written to local disk.

Create an R2 API token scoped to **`home-cluster-tfstate` (Object Read & Write)** in Cloudflare Dashboard → *R2 Object Storage → Manage R2 API Tokens*, and store its Access Key ID + Secret Access Key in 1Password (`Talos-Admin` → `kubegit-r2-tfstate`).

## Usage

```bash
cd terraform/cloudflare

# Load R2 S3 backend credentials and Cloudflare provider API token from 1Password
export AWS_ACCESS_KEY_ID="$(op read 'op://Talos-Admin/kubegit-r2-tfstate/access_key_id')"
export AWS_SECRET_ACCESS_KEY="$(op read 'op://Talos-Admin/kubegit-r2-tfstate/secret_access_key')"
export CLOUDFLARE_API_TOKEN="$(op read 'op://Talos-Admin/kubegit-cloudflare-terraform-token/token')"

terraform init -reconfigure
terraform plan   # imports.tf adopts all existing live resources cleanly
terraform apply
```

### Capturing API Keys from Terraform Outputs

After `terraform apply`, capture the generated `cert-manager` DNS-01 token and tunnel token directly from Terraform outputs into 1Password (`Home Cluster Flux`) and HashiCorp Vault:

```bash
# Save cert-manager DNS-01 token to 1Password + Vault
DNS_TOKEN="$(terraform output -raw cert_manager_dns_api_token)"
op item edit "cloudflare/api-token" --vault "Home Cluster Flux" "api-token[password]=${DNS_TOKEN}"

ROOT_TOKEN="$(op document get kubegit-vault-init.json --vault Talos-Admin | python3 -c 'import json,sys; print(json.load(sys.stdin)["root_token"])')"
kubectl -n vault exec vault-0 -- env VAULT_TOKEN="${ROOT_TOKEN}" \
  vault kv put -mount=secret cloudflare/api-token api-token="${DNS_TOKEN}"
unset DNS_TOKEN ROOT_TOKEN
```

## CI/CD Pipeline (GitHub Actions)

Managed by [`.github/workflows/terraform-cloudflare.yaml`](../../.github/workflows/terraform-cloudflare.yaml):
- **Pull Requests** touching `terraform/cloudflare/**`: runs `terraform fmt -check`, `init`, `validate`, and `plan`, posting the plan output directly as a PR comment and job summary.
- **Merges to `main`**: runs `terraform init`, `validate`, `plan -out=tfplan`, and `apply -auto-approve tfplan` against the off-cluster R2 state backend (serialized via concurrency group `terraform-cloudflare-apply` with `cancel-in-progress: false`).
- **Required GitHub Repository Secrets** (sourced from 1Password `Talos-Admin`):
  - `CLOUDFLARE_API_TOKEN` (`kubegit-cloudflare-terraform-token/token`)
  - `R2_ACCESS_KEY_ID` (`kubegit-r2-tfstate/access_key_id`)
  - `R2_SECRET_ACCESS_KEY` (`kubegit-r2-tfstate/secret_access_key`)

## Connecting via WARP

1. Install the **Cloudflare One / WARP** client on your laptop/phone.
2. Open Preferences → Account → **Login to Cloudflare Zero Trust**, enter team name **`kubegit`**, and sign in with Google (`cjmatcham@gmail.com`).
3. Once connected, private LAN IPs in `192.168.1.0/24` (Talos API `192.168.1.180:6443`, MetalLB VIPs `192.168.1.201-209`) route directly over the tunnel.
