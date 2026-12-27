terraform {
  required_version = ">= 1.7"

  required_providers {
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.0"
    }
  }

  # Store Terraform state securely in-cluster (kube-ops) rather than local
  # plaintext terraform.tfstate files, using the active Talos kubeconfig context.
  backend "kubernetes" {
    secret_suffix = "cloudflare-tfstate"
    namespace     = "kube-ops"
    config_path   = "~/.kube/config"
  }
}

# Set CLOUDFLARE_API_TOKEN in your environment (never commit API tokens).
provider "cloudflare" {}
