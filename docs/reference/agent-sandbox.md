# Agent sandbox

The Reducto agent service runs each agent session in a sandbox pod: a
[kubernetes-sigs/agent-sandbox](https://github.com/kubernetes-sigs/agent-sandbox)
pod under a gVisor or Kata RuntimeClass, on a dedicated node pool, with no
network egress at all. The Reducto chart renders the sandbox workloads; the
cluster must provide everything around them. The shared Terraform module
[`terraform/shared/agent-sandbox`](https://github.com/reductoai/reducto-onprem/tree/main/terraform/shared/agent-sandbox)
installs the Kubernetes part of that, the same on every cloud.

## Who owns what

| Piece | Owner |
| --- | --- |
| Sandbox node pool (labels, taint, gVisor or Kata runtime) | Cloud root |
| RuntimeClass, where the platform does not ship one | Cloud root |
| NetworkPolicy enforcement, including pod to own node | Cloud root (CNI choice and checks) |
| Optional CNI or VPC egress backstops (Cilium deny, VPC firewall) | Cloud root |
| Workload identity for the worker's object storage | Cloud root |
| agent-sandbox controller v1.0.9 (`--extensions`) and CRDs | Shared module |
| `agent-sandbox-system` namespace, controller RBAC narrowing, PDB | Shared module |
| Controller pod-create ValidatingAdmissionPolicy | Shared module |
| Sandbox namespace (restricted Pod Security Standard) | Shared module |
| `deny-all` NetworkPolicy in the sandbox namespace | Shared module |
| Sandbox admission policies (below) | Shared module |
| Optional RBAC for the `helm install` identity | Shared module |
| Ingress policy (sandboxd 8080/9090 from agent-service pods only) | Chart |
| Agent-service Role/RoleBinding, token Secrets | Chart |
| SandboxTemplate and SandboxWarmPool | Chart |

The module's `k8s_agent_sandbox_values` output is the cluster-specific part of
`agentService.sandboxProviders.k8sAgentSandbox`: `namespace`,
`runtimeClassName`, `nodeSelector`, `tolerations`, `allowRunc: false`, and
`networkPolicy.createDenyAll: false` (Terraform owns the deny-all). The root
merges it with `enabled`, `warmPools`, `image`, and `auth`.

## Zero egress

The sandbox pods run untrusted code, so they get no egress: no internet, no
DNS, no cloud metadata endpoint, no kubelet, no API server. The agent service
connects in to sandboxd and moves every input and output file itself. The
agent service needs no object storage access either: the worker sends every
input file in the session request and gets the outputs back in the response.

The layers, from the module:

1. `deny-all` selects every pod in the sandbox namespace for Ingress and
   Egress and has no rules. The chart adds the only allow, an ingress rule.
   NetworkPolicies are additive, so any egress rule anywhere in the namespace
   would reopen egress.
   `agent-sandbox-deny-all-locked` keeps the policy itself in place: an update
   must leave it as it is (every pod, Ingress and Egress, no rule), and a
   delete is refused unless the whole namespace is being deleted. The
   controller's ServiceAccount has no write access to NetworkPolicies. To
   remove `deny-all` on purpose, delete the
   `agent-sandbox-deny-all-locked` ValidatingAdmissionPolicyBinding first.
   If someone does that, the next `terraform apply` restores the binding and a
   changed admission policy. What it restores of `deny-all` itself depends on
   the kubectl provider. With the version the roots lock (2.4) it puts back
   `policyTypes` and removes an added ingress or egress rule, but it does not
   see a narrowed `podSelector`: the policy then covers only some pods, and
   the restored binding does not undo it. Provider 3.0 reports none of these
   changes to `deny-all`. So after the binding was ever removed, check the
   policy by hand:
   `kubectl -n reducto-agent-sandbox get networkpolicy deny-all -o jsonpath='{.spec}'`
   must print `{"podSelector":{},"policyTypes":["Ingress","Egress"]}`.
2. `agent-sandbox-namespace-no-egress` refuses any NetworkPolicy with an egress
   rule in the sandbox namespace, and every object of the extra policy kinds
   the root lists in `denied_egress_policy_resources` (for example a GKE FQDN
   network policy or a Cilium policy).
3. `agent-sandbox-template-unmanaged` refuses a SandboxTemplate in `Managed`
   network-policy mode, in which the controller would create its own policy
   with an egress rule.
4. `agent-sandbox-pod-isolation` refuses a sandbox pod (in the namespace, or
   anywhere with the controller's sandbox label) unless it uses the sandbox
   RuntimeClass, mounts no ServiceAccount token, selects every label of the
   sandbox node pool, and uses no host network, PID, or IPC namespace.
5. `restrict-controller-pod-create` lets the controller's ServiceAccount create
   or modify pods only in the sandbox namespace, behind RBAC that already
   grants pod write only there.

All policies are native ValidatingAdmissionPolicies (Kubernetes 1.30 or
later), fail closed, and need no Kyverno. The agent service also checks the
namespace when it starts and refuses to run unless a policy denies all egress
of every pod and no policy has an egress rule.

The deny-all is only as strong as the CNI that enforces it. Each cloud root is
responsible for a CNI that enforces NetworkPolicy on the path from a pod to its
own node, and may add a backstop outside Kubernetes.

## Calling the module

Roots pass the `kubectl` provider (`alekc/kubectl`) and order the module after
the sandbox pool with `cluster_ready`, not with `depends_on` on the module
block. The module's README lists every input and output.
