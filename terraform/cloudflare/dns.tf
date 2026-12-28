# Proxied CNAME records pointing each public app hostname at the home-cluster tunnel.
resource "cloudflare_dns_record" "apps" {
  for_each = local.apps

  zone_id = var.zone_id
  name    = each.value.hostname
  type    = "CNAME"
  content = "${var.tunnel_id}.cfargotunnel.com"
  proxied = true
  ttl     = 1
}

# Proxied CNAME records for public HMAC-authenticated webhook hostnames (no Access login gate).
resource "cloudflare_dns_record" "public_webhooks" {
  for_each = local.public_webhooks

  zone_id = var.zone_id
  name    = each.value.hostname
  type    = "CNAME"
  content = "${var.tunnel_id}.cfargotunnel.com"
  proxied = true
  ttl     = 1
}
