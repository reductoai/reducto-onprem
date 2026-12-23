# minimal-azure

A cost-reduced Azure **infrastructure-stage plan fixture**. It disables
PostgreSQL HA and lowers the application pool minimum. This example wraps the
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

```sh
terraform init
terraform plan
```
