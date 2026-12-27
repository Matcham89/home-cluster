terraform {
  required_version = ">= 1.10"

  required_providers {
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.0"
    }
  }

  # Store Terraform state off-cluster in Cloudflare R2 (S3-compatible) with native
  # S3 lockfile support so state survives a full Talos cluster rebuild.
  # Set AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY to your R2 API token credentials.
  backend "s3" {
    bucket = "home-cluster-tfstate"
    key    = "cloudflare/terraform.tfstate"
    region = "auto"

    endpoints = {
      s3 = "https://8c0ca3182087731739973d9c2a1028ab.r2.cloudflarestorage.com"
    }

    use_lockfile                = true
    skip_credentials_validation = true
    skip_metadata_api_check     = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_s3_checksum            = true
    use_path_style              = true
  }
}

# Set CLOUDFLARE_API_TOKEN in your environment (never commit API tokens).
provider "cloudflare" {}
