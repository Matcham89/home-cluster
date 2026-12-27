terraform {
  required_version = ">= 1.7"

  required_providers {
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.0"
    }
  }
}

# Set CLOUDFLARE_API_TOKEN in your environment (never commit API tokens).
provider "cloudflare" {}
