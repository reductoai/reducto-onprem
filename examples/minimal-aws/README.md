# minimal-aws

Smallest possible Reducto-on-AWS deployment. Used by CI's `terraform plan` job to catch breaking changes to the AWS root module.

```sh
terraform init
terraform plan
```

Supply the required Helm registry and Slack variables through
`TF_VAR_*` environment variables or a local `terraform.tfvars`. CI uses
`TF_VAR_*`; it does not depend on an ignored `ci.tfvars` file.

The Cloudflare token is optional unless cert-manager is explicitly enabled.

Set a unique `cluster_name` for every disposable run. Keep it at 18 characters
or fewer because several generated IAM role prefixes have strict length limits.
Use `tags` for organization-required metadata, for example:

```hcl
region       = "us-east-1"
cluster_name = "reducto-smoke"
tags = {
  "environment"         = "dev"
  "data-classification" = "internal"
}
```

These keys and values are examples, not module requirements. Supply the tags
required by the target account.

This example disables RDS deletion protection, but the root intentionally
retains its S3 `prevent_destroy` guard and production final-snapshot behavior.
Plan an explicit, reviewed cleanup procedure for a disposable run.
