# Changelog

## [0.1.1](https://github.com/reductoai/reducto-onprem/compare/v0.1.0...v0.1.1) (2026-12-23)


### Documentation

* make top-level README cloud-agnostic and link per-cloud install guides

## 0.1.0 (2026-12-22)


### Features

* **aws:** add opt-in agent-service sandbox on EKS with gVisor
* **aws:** consolidate Redis-ready installer foundation
* **aws:** migrate legacy state with migrations.tf and scripts/migrate/aws.sh
* **aws:** optional ingress-nginx/cert-manager/prometheus + image repo override
* **azure:** add opt-in agent-service sandbox on AKS Pod Sandboxing
* **azure:** add two-stage Redis-ready consolidated installer
* **azure:** migrate legacy state with migrations.tf and scripts/migrate/azure.sh
* default to ClickHouse-only observability (no HyperDX/Mongo)
* **gcp:** add opt-in agent-service sandbox on GKE Sandbox
* **gcp:** migrate legacy state with migrations.tf and scripts/migrate/gcp.sh
* **gcp:** harden cluster setup and add Memorystore
* **helm:** pin chart 1.12.25, drop the io worker, and gate Redis CA on a minimum chart version
* pin chart version + expand values.yaml + add values-schema drift lint
* **shared:** add cloud-neutral agent-sandbox module for the agent service
* single customer-facing values.yaml + disable_auth toggle + BYO cluster docs + Makefile


### Bug Fixes

* **aws:** bump EKS node AMIs to 1.35.8-20260917
* **azure:** let migrated clusters keep an untainted system pool
* **gcp:** abandon SQL user on teardown instead of dropping
* **gcp:** let a fresh install plan before the GKE cluster exists
* **gcp:** make ingress-nginx ServiceMonitor conditional on enable_prometheus
* **gcp:** stop double-encoding the service account key env var
* **helm:** set the ClickHouse storage class in each cloud overlay
* **helm:** stop pinning http.port so the chart's own default applies
* **shared:** a re-apply repairs a changed deny-all or admission policy
* **shared:** prevent eviction of queued work


### Documentation

* add a legacy parity map for the three legacy installers
* add DNS operations page + fix lint.sh tflint invocation
* add Reducto architecture diagrams
* clarify compute-optimized node sizing
* **gcp:** document IAM requirements for user_project_override
* **gcp:** fix the legacy password address and add the redis_ca move
* **gpu-ocr:** document -cg-gpu tag and port 8888 for GPU OCR
* use new Reducto architecture naming


### Refactoring

* Align multi-cloud defaults and ingress migration paths
