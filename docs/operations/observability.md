# Observability

Reducto ships with Prometheus, Datadog, and OpenTelemetry integrations. The
Terraform roots enable Prometheus by default on AWS, GCP, and Azure. Set
`enable_prometheus = false` only when the customer deliberately supplies an
equivalent monitoring stack or accepts losing the built-in metrics and alerts.

## Datadog

Set `datadog_api_key` in `terraform.tfvars`:

```hcl
datadog_api_key = "your-dd-api-key"
datadog_site    = "us3.datadoghq.com"   # default
```

The installer creates the `monitoring` namespace, writes the API key into a secret, installs the Datadog agent Helm chart, and enables the Datadog OTel collector on ports 4317 (gRPC) / 4318 (HTTP). The Reducto release is wired to export OTel traces to `http://datadog.monitoring.svc.cluster.local:4318` automatically.

## OpenTelemetry

Set `enable_otel_collector = true` and configure `otel_host`. Optional bearer
authentication and Datadog export are available through `otel_auth_token` and
`otel_datadog_api_key`. The installer deploys the collector in the `monitoring`
namespace and wires its secrets without placing them in Helm values files.

## Logs

Logs flow through the cluster's default logging (Cloud Logging on GKE and
CloudWatch on AWS). Reducto pods emit structured JSON on stdout, which can also
be collected by Datadog or an existing cluster log pipeline.

## Metrics

- **Worker autoscaling** uses KEDA's Reducto queue scaler.
- **Database queue depth** is exported by Telegraf on AWS and GCP when
  Prometheus is enabled, with alerts for stuck normal and priority queues.
- **HTTP latency and errors** are available through ingress metrics and OTel.
- **Reducto application metrics** are scraped through the chart's optional
  `ServiceMonitor` when the Prometheus stack is enabled.
