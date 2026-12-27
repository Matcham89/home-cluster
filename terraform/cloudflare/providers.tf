terraform {
  required_version = ">= 1.10"

  required_providers {
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.0"
    }
  }

  # Store Terraform state off-cluster in a versioned Google Cloud Storage bucket
  # with native object-generation locking so state survives a full Talos rebuild.
  # GitHub Actions authenticates keyless via GCP Workload Identity Federation (OIDC);
  # locally, authenticate with `gcloud auth application-default login` (or GOOGLE_OAUTH_ACCESS_TOKEN).
  backend "gcs" {
    bucket = "kubegit-home-cluster-tfstate"
    prefix = "cloudflare"
  }
}

# Set CLOUDFLARE_API_TOKEN in your environment (never commit API tokens).
provider "cloudflare" {}
