.DEFAULT_GOAL := help
SHELL := /usr/bin/env bash

# Reducto OCI registry creds — set via env or pass on the command line:
#   make helm-login REDUCTO_HELM_REPO_USERNAME=... REDUCTO_HELM_REPO_PASSWORD=...
REDUCTO_HELM_REPO_USERNAME ?=
REDUCTO_HELM_REPO_PASSWORD ?=
REDUCTO_CHART ?= oci://registry.reducto.ai/reducto-api/reducto
REDUCTO_CHART_VERSION ?= $(shell cat helm/reducto-values/CHART_VERSION)

## help: list targets
.PHONY: help
help:
	@awk 'BEGIN {FS = ":.*?## "} /^## / {printf "  \033[36m%-20s\033[0m %s\n", substr($$1, 4), $$2} /^[a-zA-Z_-]+:.*?## / {printf "  \033[36m%-20s\033[0m %s\n", $$1, $$2}' $(MAKEFILE_LIST)

# ──────── linting / formatting ────────

## lint: run full lint suite (helm + terraform + render)
.PHONY: lint
lint:
	./scripts/lint.sh

## fmt: format terraform + run pre-commit
.PHONY: fmt
fmt:
	terraform fmt -recursive terraform
	pre-commit run --all-files || true

## validate: terraform validate on every root (no cloud access needed)
.PHONY: validate
validate:
	terraform -chdir=terraform/gcp init -backend=false -input=false >/dev/null
	terraform -chdir=terraform/gcp validate
	terraform -chdir=terraform/aws init -backend=false -input=false >/dev/null
	terraform -chdir=terraform/aws validate
	terraform -chdir=terraform/azure-infrastructure init -backend=false -input=false >/dev/null
	terraform -chdir=terraform/azure-infrastructure validate
	terraform -chdir=terraform/azure-platform init -backend=false -input=false >/dev/null
	terraform -chdir=terraform/azure-platform validate

# ──────── docs ────────

## docs-serve: preview the mkdocs site locally
.PHONY: docs-serve
docs-serve:
	mkdocs serve

## docs-build: build the mkdocs site (strict)
.PHONY: docs-build
docs-build:
	mkdocs build --strict

## docs-terraform: regenerate Terraform reference pages
.PHONY: docs-terraform
docs-terraform:
	terraform-docs markdown table --output-file ../../docs/reference/terraform-aws.md --output-mode inject terraform/aws
	terraform-docs markdown table --output-file ../../docs/reference/terraform-gcp.md --output-mode inject terraform/gcp
	terraform-docs markdown table --output-file ../../docs/reference/terraform-azure-infrastructure.md --output-mode inject terraform/azure-infrastructure
	terraform-docs markdown table --output-file ../../docs/reference/terraform-azure-platform.md --output-mode inject terraform/azure-platform

# ──────── helm ────────

## helm-login: log in to the Reducto OCI registry
.PHONY: helm-login
helm-login:
	@if [ -z "$(REDUCTO_HELM_REPO_USERNAME)" ] || [ -z "$(REDUCTO_HELM_REPO_PASSWORD)" ]; then \
		echo "set REDUCTO_HELM_REPO_USERNAME + REDUCTO_HELM_REPO_PASSWORD (env or make args)"; exit 1; \
	fi
	echo "$(REDUCTO_HELM_REPO_PASSWORD)" | helm registry login registry.reducto.ai \
		--username "$(REDUCTO_HELM_REPO_USERNAME)" --password-stdin

## helm-pull: pull the pinned Reducto chart
.PHONY: helm-pull
helm-pull:
	helm pull $(REDUCTO_CHART) --version $(REDUCTO_CHART_VERSION)

## helm-show-values: print the chart's full values schema
.PHONY: helm-show-values
helm-show-values:
	helm show values $(REDUCTO_CHART) --version $(REDUCTO_CHART_VERSION)

# ──────── gcp ────────

## gcp-init: terraform init on the GCP root
.PHONY: gcp-init
gcp-init:
	terraform -chdir=terraform/gcp init

## gcp-plan: terraform plan on the GCP root
.PHONY: gcp-plan
gcp-plan:
	terraform -chdir=terraform/gcp plan

## gcp-apply: terraform apply on the GCP root
.PHONY: gcp-apply
gcp-apply:
	terraform -chdir=terraform/gcp apply

## gcp-destroy: terraform destroy on the GCP root
.PHONY: gcp-destroy
gcp-destroy:
	terraform -chdir=terraform/gcp destroy

## gcp-outputs: print all GCP outputs as JSON
.PHONY: gcp-outputs
gcp-outputs:
	terraform -chdir=terraform/gcp output -json

# ──────── aws ────────

## aws-init: terraform init on the AWS root
.PHONY: aws-init
aws-init:
	terraform -chdir=terraform/aws init

## aws-plan: terraform plan on the AWS root
.PHONY: aws-plan
aws-plan:
	terraform -chdir=terraform/aws plan

## aws-apply: terraform apply on the AWS root
.PHONY: aws-apply
aws-apply:
	terraform -chdir=terraform/aws apply

## aws-destroy: terraform destroy on the AWS root
.PHONY: aws-destroy
aws-destroy:
	terraform -chdir=terraform/aws destroy

## aws-outputs: print all AWS outputs as JSON
.PHONY: aws-outputs
aws-outputs:
	terraform -chdir=terraform/aws output -json

# ──────── azure ────────

## azure-init: initialize both Azure Terraform stages
.PHONY: azure-init
azure-init:
	./scripts/azure-stack.sh init

## azure-plan: plan Azure infrastructure and the platform when infrastructure exists
.PHONY: azure-plan
azure-plan:
	./scripts/azure-stack.sh plan

## azure-apply: provision Azure infrastructure, platform, and run smoke checks
.PHONY: azure-apply
azure-apply:
	./scripts/azure-stack.sh apply

## azure-destroy: destroy the Azure platform and then infrastructure
.PHONY: azure-destroy
azure-destroy:
	./scripts/azure-stack.sh destroy

## azure-status: show Azure state counts and Kubernetes resource health
.PHONY: azure-status
azure-status:
	./scripts/azure-stack.sh status
