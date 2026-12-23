# GPU and vLLM

GPU node pools, the NVIDIA device plugin, and the vLLM stack are available as
opt-in features on AWS and GCP. They default to disabled.

## AWS

- `enable_gpu_managed_node_group` creates the EKS GPU managed node group.
- `enable_nvidia_device_plugin` installs NVIDIA's device plugin.
- `enable_vllm_stack` installs vLLM; provide `vllm_stack_hf_token` when the
  selected model requires Hugging Face authentication.

## GCP

- `enable_gpu_node_pool` creates a GKE GPU node pool.
- `gpu_machine_type`, `gpu_accelerator_type`, `gpu_accelerator_count`, and
  `gpu_arch` select its shape and scheduling labels.
- `enable_nvidia_device_plugin` and `enable_vllm_stack` install the same
  Kubernetes-level components as AWS.

Enable the node pool before workloads that request `nvidia.com/gpu`. Review the
cloud quota and regional accelerator availability before applying. Azure GPU
and vLLM support remains a documented parity follow-up.

## GPU OCR image and port

The GPU OCR pods (`gpuOcr.enabled`) run the Chainguard GPU image, published
as `v<chart-version>-cg-gpu`. It runs as non-root and listens on port
`8888`. `helm/reducto-values/values.yaml` pins `gpuOcrImage.tag` to
`v<CHART_VERSION>-cg-gpu` and sets `gpuOcr.port: 8888`. Bump the tag with
`CHART_VERSION`.

The published `1.12.25` chart does not enforce image/port compatibility.
The consolidated installer supplies the explicit overrides;
do not rely on the chart defaults or rendering alone to catch a mismatched
image and port. If you use your own values file, pin the tag and port:

```yaml
gpuOcrImage:
  tag: "v1.12.25-cg-gpu"   # match helm/reducto-values/CHART_VERSION
gpuOcr:
  enabled: true
  port: 8888
```

### Custom registries and images

When mirroring the Chainguard GPU image to a private registry, keep port
`8888` and update `gpuOcrImage.repository` to the mirror. Renaming or mirroring
an image does not change its listening port. For custom GPU images, set
`gpuOcr.port` to the port the image actually serves and verify readiness after
deployment.
