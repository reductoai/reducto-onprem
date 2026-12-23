# DNS

## What the installer creates

Every cloud root provisions a Kubernetes `Ingress` named `reducto-reducto-http-ingress` in the `reducto` namespace. AWS and Azure use their configured nginx controllers. GCP uses GKE's managed `gce-internal` ingress by default; community `ingress-nginx` is opt-in. The controller is fronted by a cloud load balancer — that's the thing your DNS record ends up pointing at.

The load balancer is **internal by default** on every cloud. "Internal" means reachable from inside the VPC/VNet only, not the public internet. This is the safer default for on-prem / BYOC deployments.

| Cloud | LB resource | Default scope | How to flip to external |
| --- | --- | --- | --- |
| GCP | GKE-managed internal ingress by default; L4 Internal Load Balancer when `enable_ingress_nginx = true` | Internal (VPC-only) | For nginx, remove `networking.gke.io/load-balancer-type: "Internal"` from `helm/addon-values/ingress-nginx/gcp.yaml` |
| AWS | NLB | Internal (VPC-only) | Change `service.beta.kubernetes.io/aws-load-balancer-scheme` from `internal` to `internet-facing` in `helm/addon-values/ingress-nginx/aws.yaml` |

Apply after the edit (`terraform apply`) — the ingress-nginx Helm release reconciles and the cloud provisions a new LB. Expect 1–2 minutes of endpoint unavailability during the cutover.

## Finding the ingress address

### GCP

```sh
kubectl -n reducto get ingress reducto-reducto-http-ingress \
  -o jsonpath='{.status.loadBalancer.ingress[0].ip}'
```

With the default GKE-managed path, this returns the internal ingress IP. If
`enable_ingress_nginx = true`, query the `ingress-nginx-controller` Service in
the `ingress-nginx` namespace instead.

### AWS

```sh
kubectl -n ingress-nginx get svc ingress-nginx-controller \
  -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'
```

AWS returns an NLB **hostname** like `internal-abc123.elb.us-east-1.amazonaws.com` (or `abc123.elb.us-east-1.amazonaws.com` for external). You use this as the target of a DNS `CNAME`, not an `A` record.

## Creating the DNS record

| What you have | Record type |
| --- | --- |
| GCP: a `10.x` / `172.16.x` IP (internal) or a public IP (external) | `A` |
| AWS: an NLB hostname ending in `.elb.<region>.amazonaws.com` | `CNAME` |

Create one record in whichever zone you control for `var.reducto_host`. It doesn't need to be a public zone — if the LB is internal, a private zone served only inside the VPC is the correct choice.

The zone and DNS provider don't need to match the cloud you're deploying to. Customers often use the same DNS provider (Cloudflare, Route53, etc.) for all their infrastructure regardless of which cloud any given record resolves to.

## DNS and cert-manager

AWS and GCP can enable cert-manager with a Let's Encrypt ClusterIssuer using
Cloudflare DNS01, but the Terraform default is off. A few implications:

- **Your Cloudflare API token** needs permission to edit DNS records in the zone that contains `var.reducto_host`. The zone must be on Cloudflare. If your zone isn't on Cloudflare, set `enable_cert_manager = false` and bring your own TLS (see below).
- **DNS01 doesn't require the ingress to be reachable** during cert issuance — only that the API token can write `_acme-challenge` TXT records. So cert-manager works identically for internal and external LBs.
- **`var.reducto_host` doesn't have to be resolvable during `terraform apply`**. cert-manager provisions the cert as soon as the ClusterIssuer + Cloudflare secret exist; DNS to the ingress address can happen after.

## Private DNS / split-horizon

When the LB stays internal, external DNS tools usually can't resolve `var.reducto_host` unless you use a private zone:

- **GCP**: create a [Cloud DNS private zone](https://cloud.google.com/dns/docs/zones/private-zones) bound to the VPC the cluster runs in (`reducto-network` by default). Add the `A` record there.
- **AWS**: create a [Route 53 Private Hosted Zone](https://docs.aws.amazon.com/Route53/latest/DeveloperGuide/hosted-zone-private.html) associated with the cluster's VPC. Add the `CNAME` there.
- **Corporate DNS**: if your org runs internal DNS (dnsmasq, Infoblox, etc.), add the record there. The cluster doesn't care where DNS is served — it only cares that callers can resolve `var.reducto_host` to the ingress LB.

You can run split-horizon: public DNS pointing at a bastion / VPN endpoint + internal DNS pointing directly at the internal LB IP. cert-manager + Let's Encrypt works in either case because DNS01 validation happens against the public zone.

## TLS without cert-manager

If `enable_cert_manager = false`, the ingress is HTTP-only by default. Two ways to add TLS manually:

1. **Bring your own cert** — create a `tls` secret in the `reducto` namespace and reference it from the ingress via a values overlay:
   ```yaml
   ingress:
     tls:
       enabled: true
       secretName: reducto-tls
   ```
2. **Terminate TLS upstream** — a cloud-native LB (GCP's L7 HTTPS LB, AWS ALB) can terminate TLS and forward plain HTTP to the cluster. This means replacing the default L4 internal LB with an L7 setup, which is a larger deviation from the default install — talk to Reducto if you need that path.

## Verification

Once DNS is in place and the cert is issued:

```sh
curl -sSf https://reducto.yourdomain.com/health
# → "OK"
```

If the cert isn't issued yet, use `--insecure` or `-k` to skip verification for the first check. Full cert issuance via DNS01 typically takes 2–5 minutes after the ClusterIssuer is ready.

Common failure modes:

- **`NXDOMAIN` from `dig` inside the cluster** — you're using a private zone but the cluster's VPC isn't attached to it. Attach the zone to the VPC.
- **`connection refused`** — DNS resolves but to the wrong IP (e.g. a stale public DNS record). Check with `dig @8.8.8.8 <host>` vs `dig @10.0.0.2 <host>` (internal Google DNS from inside GCP).
- **TLS cert errors** — run `kubectl -n reducto describe certificate reducto-tls` to see cert-manager's state. If the `Ready` condition is `False`, the message explains why (usually DNS01 propagation or API token scope).
