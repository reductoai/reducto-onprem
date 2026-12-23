terraform {
  # terraform_data (cluster_ready gate) needs 1.4; optional() object
  # attributes with defaults need 1.3.
  required_version = ">= 1.4"

  required_providers {
    # Same provider as every root and shared module in this repo
    # (kubectl_manifest + kubectl_file_documents). Roots pass it in.
    kubectl = {
      source  = "alekc/kubectl"
      version = ">= 2.0.0"
    }
  }
}
