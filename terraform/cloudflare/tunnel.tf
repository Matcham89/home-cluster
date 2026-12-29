# Remotely managed Cloudflare Tunnel ingress configuration + WARP private routing.
resource "cloudflare_zero_trust_tunnel_cloudflared_config" "home_cluster" {
  account_id = var.account_id
  tunnel_id  = var.tunnel_id
  source     = "cloudflare"

  config = {
    ingress = concat(
      [
        for key in ["grafana", "flux", "longhorn", "agentgateway", "kagent", "artifacts", "onyx", "vault"] : {
          hostname = local.apps[key].hostname
          service  = var.ingress_service_url
        }
      ],
      [
        for key in ["events"] : {
          hostname = local.public_webhooks[key].hostname
          service  = var.ingress_service_url
        }
      ],
      [
        {
          service = "http_status:404"
        }
      ]
    )
    warp_routing = {
      enabled = true
    }
  }
}

# Private network CIDR route so WARP-enrolled devices can reach Talos nodes & MetalLB VIPs.
resource "cloudflare_zero_trust_tunnel_cloudflared_route" "home_lan" {
  account_id = var.account_id
  tunnel_id  = var.tunnel_id
  network    = var.lan_cidr
  comment    = "Home Cluster LAN (Talos nodes and MetalLB VIPs)"
}
