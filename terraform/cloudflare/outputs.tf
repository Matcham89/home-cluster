output "cert_manager_dns_api_token" {
  description = "Scoped Cloudflare DNS-01 API token for cert-manager (secret/cloudflare/api-token)"
  value       = cloudflare_account_token.cert_manager_dns.value
  sensitive   = true
}

output "tunnel_token" {
  description = "Cloudflare Tunnel token for home.kubegit.com (secret/cloudflare/tunnel-token)"
  value       = data.cloudflare_zero_trust_tunnel_cloudflared_token.home_cluster.token
  sensitive   = true
}

output "access_app_auds" {
  description = "Cloudflare Access Application AUD tags"
  value = {
    for k, app in cloudflare_zero_trust_access_application.apps : k => app.aud
  }
}
