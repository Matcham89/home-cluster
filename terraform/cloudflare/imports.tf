# Import blocks mapping the live Cloudflare resources into Terraform state.
# Run `terraform plan` / `terraform apply` once to adopt all resources cleanly.

import {
  to = cloudflare_zero_trust_access_policy.admin_google
  id = "8c0ca3182087731739973d9c2a1028ab/ee007ad3-58b5-487e-b455-431acb82c5e7"
}

import {
  to = cloudflare_zero_trust_access_application.apps["grafana"]
  id = "accounts/8c0ca3182087731739973d9c2a1028ab/c97ae1fa-72ad-4e80-b26b-276066bbc92d"
}

import {
  to = cloudflare_zero_trust_access_application.apps["flux"]
  id = "accounts/8c0ca3182087731739973d9c2a1028ab/664a9ea9-7911-4b02-a01a-b74cb4a31961"
}

import {
  to = cloudflare_zero_trust_access_application.apps["longhorn"]
  id = "accounts/8c0ca3182087731739973d9c2a1028ab/9ca4502d-7246-4962-ae92-b27b5c77482c"
}

import {
  to = cloudflare_zero_trust_access_application.apps["agentgateway"]
  id = "accounts/8c0ca3182087731739973d9c2a1028ab/3122a1c1-3b1e-4d59-bc88-a911d6738542"
}

import {
  to = cloudflare_zero_trust_access_application.warp_enrollment
  id = "accounts/8c0ca3182087731739973d9c2a1028ab/637a91e7-1fb0-409d-8f05-130ce902363a"
}

import {
  to = cloudflare_zero_trust_tunnel_cloudflared_config.home_cluster
  id = "8c0ca3182087731739973d9c2a1028ab/ae010514-5f8a-4df8-91c6-a39897076af7"
}

import {
  to = cloudflare_zero_trust_tunnel_cloudflared_route.home_lan
  id = "8c0ca3182087731739973d9c2a1028ab/fbfa6626-0c7d-4711-8ca8-cdb446beba7a"
}

import {
  to = cloudflare_dns_record.apps["grafana"]
  id = "531583db249a38dc74a52a89b882693c/711e08ba3100262f07a1c56243fb4b50"
}

import {
  to = cloudflare_dns_record.apps["flux"]
  id = "531583db249a38dc74a52a89b882693c/da6dc44d08bd9b2990d13ae4e292f835"
}

import {
  to = cloudflare_dns_record.apps["longhorn"]
  id = "531583db249a38dc74a52a89b882693c/d9c9159e945afc49139b0a105145d70c"
}

import {
  to = cloudflare_dns_record.apps["agentgateway"]
  id = "531583db249a38dc74a52a89b882693c/c9b3eebd846ddc5b64c931238253e8bb"
}
