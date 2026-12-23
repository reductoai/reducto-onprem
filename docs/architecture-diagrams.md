# Reducto architecture diagrams

These diagrams show the **new Reducto architecture rollout profile**, with
Reducto workers and managed Redis. They omit the legacy worker from the active
path. This is a target topology, not the default installation: the pinned chart
keeps the new workers disabled until explicitly configured.

Solid arrows show application traffic or scaling actions. Dashed arrows show
inference calls or DNS resolution, as labeled. Group-level arrows represent
shared dependencies.

## Platform-agnostic

![New Reducto architecture: HTTP and workers, shared data services, autoscaling, and GPU inference](diagrams/reducto-platform-agnostic-v4.svg)

[Editable Eraser source](diagrams/reducto-platform-agnostic-v4.eraser)

## AWS

![AWS target architecture with EKS, ingress-nginx, RDS PostgreSQL, ElastiCache, and S3](diagrams/reducto-aws-v4.svg)

[Editable Eraser source](diagrams/reducto-aws-v4.eraser)

## GCP

![GCP target architecture with GKE, ingress-nginx, Cloud SQL, Memorystore, and GCS](diagrams/reducto-gcp-v4.svg)

[Editable Eraser source](diagrams/reducto-gcp-v4.eraser)

## Azure

![Azure target architecture with AKS, PostgreSQL, Managed Redis, Blob Storage, Computer Vision, and optional Private Link](diagrams/reducto-azure-v4.svg)

[Editable Eraser source](diagrams/reducto-azure-v4.eraser)

### Azure with Azure OpenAI

This variant uses Azure OpenAI as the workers' LLM provider instead of
Computer Vision.

![Azure target architecture with Azure OpenAI as the LLM provider](diagrams/reducto-azure-openai-v4.svg)

[Editable Eraser source](diagrams/reducto-azure-openai-v4.eraser)

## Editing the diagrams

The `.eraser` files are the [Eraser](https://www.eraser.io/) diagram-as-code
sources from the "Reducto Consolidated Streaq Architecture" Eraser file. The
SVG files are exported from Eraser. When you change a diagram, update it in
Eraser, then replace both the `.eraser` source and the exported SVG here.

## Diagram assumptions

- Managed Redis is enabled and supplied to the chart through `REDIS_URL`. An
  air-gapped deployment can substitute the chart's bundled Redis for the
  provider-managed Redis node.
- The namespace-to-resource edges intentionally group Reducto HTTP and Reducto
  workers together. They share PostgreSQL, object storage, and Redis.
- KEDA reads queue-depth and slot-utilization metrics from Reducto HTTP and
  scales Reducto workers. Karpenter, GKE's autoscaler, and AKS's autoscaler
  provide node capacity for scheduled pods.
- GPU-based model inference is represented as a separate Inference Service on
  GPU nodes. Reducto workloads call that service over the cluster network.
  Azure GPU/vLLM support is not implemented in the current installer yet.
- Azure queue keys use a shared hash tag so Enterprise Cluster multi-key Lua
  operations stay in one Redis slot.
