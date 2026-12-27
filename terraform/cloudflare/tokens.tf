# Look up the Zone "DNS Write" permission group ID for cert-manager DNS-01 challenges.
data "cloudflare_account_api_token_permission_groups_list" "dns_write" {
  account_id = var.account_id
  name       = "DNS Write"
  scope      = "com.cloudflare.api.account.zone"
}

# Scoped account-owned API token for cert-manager Let's Encrypt DNS-01 on kubegit.com.
# Capture its value from `terraform output -raw cert_manager_dns_api_token` and
# store in 1Password ("Home Cluster Flux" -> cloudflare/api-token) + Vault.
resource "cloudflare_account_token" "cert_manager_dns" {
  account_id = var.account_id
  name       = "home-cluster-cert-manager-dns"

  policies = [
    {
      effect = "allow"
      permission_groups = [
        {
          id = data.cloudflare_account_api_token_permission_groups_list.dns_write.result[0].id
        }
      ]
      resources = jsonencode({
        "com.cloudflare.api.account.zone.${var.zone_id}" = "*"
      })
    }
  ]
}

# Expose the existing home.kubegit.com tunnel token as a sensitive output as well.
data "cloudflare_zero_trust_tunnel_cloudflared_token" "home_cluster" {
  account_id = var.account_id
  tunnel_id  = var.tunnel_id
}
