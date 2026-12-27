# Reusable Access policy: strictly allow var.allowed_email signing in via Google IdP.
resource "cloudflare_zero_trust_access_policy" "admin_google" {
  account_id = var.account_id
  name       = "kubegit-admin-google"
  decision   = "allow"

  include = [
    {
      email = {
        email = var.allowed_email
      }
    }
  ]

  require = [
    {
      login_method = {
        id = var.google_idp_id
      }
    }
  ]
}

# Self-hosted Cloudflare Access applications for each exposed cluster UI.
resource "cloudflare_zero_trust_access_application" "apps" {
  for_each = local.apps

  account_id                = var.account_id
  name                      = each.value.name
  domain                    = each.value.hostname
  type                      = "self_hosted"
  session_duration          = "24h"
  allowed_idps              = [var.google_idp_id]
  auto_redirect_to_identity = true
  app_launcher_visible      = true

  policies = [
    {
      id         = cloudflare_zero_trust_access_policy.admin_google.id
      precedence = 1
    }
  ]
}

# WARP device enrollment application (controls who can enroll devices into Zero Trust).
resource "cloudflare_zero_trust_access_application" "warp_enrollment" {
  account_id                = var.account_id
  name                      = "WARP Device Enrollment"
  type                      = "warp"
  session_duration          = "24h"
  allowed_idps              = [var.google_idp_id]
  auto_redirect_to_identity = true

  policies = [
    {
      id         = cloudflare_zero_trust_access_policy.admin_google.id
      precedence = 1
    }
  ]
}
