# minimal-gcp

Smallest possible Reducto-on-GCP deployment. Used by CI's `terraform plan` job to catch breaking changes to the GCP root module.

Not intended as a production fixture — see `../production-gcp/` for that.

```sh
terraform init
terraform plan
```

Supply `project_id` and the Helm registry credentials through `TF_VAR_*`
environment variables or a local `terraform.tfvars`. CI uses `TF_VAR_*`; it
does not depend on an ignored `ci.tfvars` file.
