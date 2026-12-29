variable "account_id" {
  description = "Cloudflare Account ID"
  type        = string
  default     = "8c0ca3182087731739973d9c2a1028ab"
}

variable "zone_id" {
  description = "Cloudflare Zone ID for kubegit.com"
  type        = string
  default     = "531583db249a38dc74a52a89b882693c"
}

variable "domain" {
  description = "Base domain for home-cluster applications"
  type        = string
  default     = "kubegit.com"
}

variable "tunnel_id" {
  description = "Cloudflare Tunnel ID (home.kubegit.com)"
  type        = string
  default     = "ae010514-5f8a-4df8-91c6-a39897076af7"
}

variable "google_idp_id" {
  description = "Cloudflare Zero Trust Google Identity Provider ID"
  type        = string
  default     = "4cdc2587-31fb-4fbb-b957-413dc83d26da"
}

variable "allowed_email" {
  description = "Email address allowed to authenticate via Google IdP"
  type        = string
  default     = "cjmatcham@gmail.com"
}

variable "ingress_service_url" {
  description = "In-cluster MetalLB IP for ingress-gateway"
  type        = string
  default     = "http://192.168.1.201"
}

variable "lan_cidr" {
  description = "Private LAN CIDR routed over WARP to the home cluster"
  type        = string
  default     = "192.168.1.0/24"
}

locals {
  apps = {
    grafana = {
      name      = "Grafana"
      subdomain = "grafana"
      hostname  = "grafana.${var.domain}"
    }
    flux = {
      name      = "Flux"
      subdomain = "flux"
      hostname  = "flux.${var.domain}"
    }
    longhorn = {
      name      = "Longhorn"
      subdomain = "longhorn"
      hostname  = "longhorn.${var.domain}"
    }
    agentgateway = {
      name      = "AgentGateway"
      subdomain = "agentgateway"
      hostname  = "agentgateway.${var.domain}"
    }
    kagent = {
      name      = "KAgent"
      subdomain = "kagent"
      hostname  = "kagent.${var.domain}"
    }
    artifacts = {
      name      = "Artifact Keeper"
      subdomain = "artifacts"
      hostname  = "artifacts.${var.domain}"
    }
    onyx = {
      name      = "Onyx"
      subdomain = "onyx"
      hostname  = "onyx.${var.domain}"
    }
    vault = {
      name      = "Vault"
      subdomain = "vault"
      hostname  = "vault.${var.domain}"
    }
  }

  # Public webhook endpoints (no Cloudflare Access login gate; authenticated via HMAC signatures).
  public_webhooks = {
    events = {
      hostname = "events.${var.domain}"
    }
  }
}
