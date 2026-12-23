# production-azure

Representative production Azure **infrastructure-stage plan fixture** with
pinned AKS, zone-redundant PostgreSQL, and ZRS Storage. This example wraps the
infrastructure module and deliberately does not expose the restricted platform
handoff outputs, so it is not an apply target and cannot install the platform
stage by itself.

For a complete deployment, copy the relevant inputs into a protected tfvars
file for `terraform/azure-infrastructure`, configure the platform inputs and
chart credentials described in the [Azure install guide](../../docs/install/azure.md),
and run the supported two-stage wrapper:

```sh
AZURE_INFRA_VAR_FILE=/absolute/path/to/infrastructure.tfvars \
AZURE_PLATFORM_VAR_FILE=/absolute/path/to/platform.tfvars \
  scripts/azure-stack.sh apply
```

Restrict the AKS API CIDRs and verify regional quota before planning.

```sh
terraform init
terraform plan
```
