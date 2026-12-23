# Validation and CI

The repository uses several validation layers. A green syntax-only job is not
the same as a successful cloud plan or install.

## Always-on checks

- Terraform formatting, initialization without a backend, `validate`, and
  TFLint for every supported cloud root. Azure infrastructure and platform are
  validated as independent roots.
- YAML parsing for Reducto and addon values overlays.
- Strict MkDocs builds and commit-message linting.
- Static security scanning. The scanner is currently soft-fail because of a
  remote-module resolution limitation; findings must still be reviewed.

Run the local equivalent with:

```sh
make lint
make validate
```

`make lint` includes authenticated chart rendering when the local environment
can pull the Reducto OCI chart.

## Authenticated Helm rendering

When Reducto OCI registry credentials are available in CI or locally, the
`helm-render` check pulls the version in `helm/reducto-values/CHART_VERSION`,
checks every local key against the chart's default values, and renders every
cloud overlay. YAML parsing alone cannot detect renamed or removed chart values.

## Cloud plans

Cloud plan checks authenticate to real cloud APIs using the minimal examples
and `TF_VAR_*` environment variables (no committed `ci.tfvars` file is
required).

Azure plan automation respects the two state boundaries
(`terraform/azure-infrastructure` and `terraform/azure-platform`). On an empty
state, CI plans the infrastructure example; the platform cannot be planned until
applied infrastructure outputs and a live AKS API exist, so it is statically
validated in the normal matrix and exercised by the authenticated two-stage
rehearsal.

## Azure two-stage local validation

Configure the files and environment variables from the
[Azure install guide](../install/azure.md), then run:

```sh
make azure-init
make azure-plan
make azure-apply
make azure-status
```

`azure-apply` uses saved plans for both roots, passes sensitive infrastructure
outputs through a temporary restricted file, and smoke-checks AKS nodes,
namespaces, and deployments with a temporary kubeconfig. Provider plan text is
kept in the restricted temporary directory and only action counts are printed,
because resolved Helm values can contain secrets. The cleanup gate for a
disposable environment is deliberately separate:

```sh
AZURE_ALLOW_DATA_DESTROY=true make azure-destroy
```

The destroy test passes only when platform resources are removed before AKS and
the infrastructure state is empty afterward. Never use the destroy gate against
a persistent environment merely to satisfy validation.

Fresh-install validation and migration validation are distinct. A fresh test
starts with two empty states. An Azure migration starts with a legacy combined
state, partitions it offline into two backends, refreshes the infrastructure
handoff outputs, imports the existing namespace, and requires no unexplained
replacement in either plan. See the
[migration runbook](../migrate-from-legacy.md#azure-split-state-migration).

## Release gate

The repository release versions the Terraform installer independently from the
Reducto chart. An installer tag such as `v1.0.0` may pin chart `1.12.2`; changing
either version does not imply that the other has the same number.

Before creating an installer release:

1. Confirm the pinned Reducto chart is the intended current version in the
   authenticated OCI registry.
2. Require authenticated Helm rendering for the release commit.
3. Run empty-state plans for each cloud using non-production CI
   projects/accounts.
4. Apply each minimal example to a disposable environment and complete the
   documented infrastructure and application smoke checks.
5. Review the migration guide if resource addresses or defaults changed.
6. Rehearse state moves against disposable copies of real legacy state and save
   both refresh-only and normal plans.
7. Smoke-test a representative migration from each supported legacy root and
   record a post-apply no-change plan.

Static validation, an empty-state plan, a fresh apply, and a state migration are
separate gates. Passing one does not substitute for another.

The repository pin is now chart `1.12.25`; its optional new Reducto architecture
workloads remain disabled by default. The live multi-cloud certification
recorded below remains the historical `1.12.2` rehearsal until a fresh `1.12.25`
certification is recorded. Chart `1.13` and its expected default new Reducto
architecture and additional microservices are a later compatibility and upgrade
gate after that chart is published.
