#
# On-prem agent-service sandbox on EKS (var.enable_agent_sandbox, off by
# default). The agent service runs each agent session in a gVisor sandbox pod
# with no egress at all; see docs/reference/agent-sandbox.md for the split between the
# cloud root, terraform/shared/agent-sandbox, and the Reducto chart.
#
# This root provides the EKS half:
#   - the gvisor RuntimeClass (this file);
#   - the dedicated sandbox nodes, booting var.sandbox_ami_id (runsc baked in),
#     from a Karpenter NodePool + EC2NodeClass (karpenter.tf) or an EKS managed
#     node group (eks.tf), per var.sandbox_node_provisioner, with the
#     sandbox-node-firewall unit (var.enable_sandbox_node_firewall);
#   - a dedicated node role for the Karpenter sandbox nodes (karpenter.tf);
#   - the KMS grant for an AMI shared from another account: on the Karpenter
#     controller role (karpenter.tf), or for EC2 Auto Scaling with a managed
#     node group (this file);
#   - VPC CNI NetworkPolicy enforcement (eks.tf), which enforces the deny-all;
#   - the sandbox namespace kept out of the Reducto IRSA role trust (iam.tf);
#   - the cluster-derived chart values (addons.tf).

locals {
  sandbox_karpenter = var.enable_agent_sandbox && var.sandbox_node_provisioner == "karpenter"
  sandbox_mng       = var.enable_agent_sandbox && var.sandbox_node_provisioner == "managed_node_group"

  sandbox_runtime_class = "gvisor"
  sandbox_node_label    = { "node-type" = "reducto-sandbox" }
  sandbox_node_taint    = { key = "reducto.ai/sandbox", value = "true", effect = "NoSchedule" }

  # nodeadm NodeConfig merged into the AMI's containerd config on every sandbox
  # node, whichever provisioner created it. A no-op if the AMI already ships
  # the runsc runtime config.
  sandbox_runsc_nodeconfig = <<-EOT
    apiVersion: node.eks.aws/v1alpha1
    kind: NodeConfig
    spec:
      containerd:
        config: |
          [plugins.'io.containerd.cri.v1.runtime'.containerd.runtimes.runsc]
            runtime_type = 'io.containerd.runsc.v1'
          [plugins.'io.containerd.cri.v1.runtime'.containerd.runtimes.runsc.options]
            BinaryName = '${var.sandbox_runsc_path}'
  EOT

  # Node firewall (`sandbox-node-firewall` systemd unit).
  # NetworkPolicy on EKS does not filter a pod's traffic to its own node's
  # addresses, so the deny-all alone leaves the node's host-network ports
  # (kubelet, sshd, kube-proxy, aws-node) reachable. Drop new connections from
  # pod veths (eni*) to the node; replies to kubelet probes are ESTABLISHED and
  # pass. RequiredBy kubelet: after a reboot, kubelet does not start unless the
  # rule is in place.
  sandbox_node_firewall_script = <<-EOT
    #!/bin/bash
    # EKS NetworkPolicy lets a pod reach its own node: drop new connections from
    # pod veths (eni*) to node addresses. Probe replies are ESTABLISHED and pass.
    set -euo pipefail

    cat > /usr/local/bin/sandbox-node-firewall <<'FWSCRIPT'
    #!/bin/bash
    set -euo pipefail
    RULE=(INPUT -i eni+ -m conntrack ! --ctstate ESTABLISHED,RELATED -m comment --comment "reducto-sandbox no pod to own node" -j DROP)
    for ipt in iptables ip6tables; do
      "$${ipt}" -w -t mangle -C "$${RULE[@]}" 2>/dev/null || "$${ipt}" -w -t mangle -I "$${RULE[@]}"
    done
    FWSCRIPT
    chmod 0755 /usr/local/bin/sandbox-node-firewall

    # RequiredBy kubelet: on a reboot, kubelet does not start if the rule fails.
    cat > /etc/systemd/system/sandbox-node-firewall.service <<'UNIT'
    [Unit]
    Description=Drop pod connections to the node's own addresses (reducto-sandbox)
    Before=kubelet.service

    [Service]
    Type=oneshot
    RemainAfterExit=yes
    ExecStart=/usr/local/bin/sandbox-node-firewall

    [Install]
    WantedBy=multi-user.target
    RequiredBy=kubelet.service
    UNIT

    systemctl daemon-reload
    systemctl enable --now sandbox-node-firewall.service
    logger -t sandbox-node-firewall "installed"
  EOT

  # User data parts of every sandbox node: the managed node group takes them as
  # cloudinit_pre_nodeadm (eks.tf), the Karpenter EC2NodeClass as the MIME
  # document below (karpenter.tf), which Karpenter merges with its own
  # NodeConfig (cluster endpoint, CA, ...). cloud-init runs the shell part
  # before nodeadm starts kubelet.
  sandbox_user_data_parts = concat(
    var.enable_sandbox_node_firewall ? [{
      content_type = "text/x-shellscript; charset=\"us-ascii\""
      content      = local.sandbox_node_firewall_script
    }] : [],
    [{
      content_type = "application/node.eks.aws"
      content      = local.sandbox_runsc_nodeconfig
    }],
  )

  sandbox_karpenter_user_data = join("", concat(
    ["MIME-Version: 1.0\nContent-Type: multipart/mixed; boundary=\"BOUNDARY\"\n\n"],
    [for part in local.sandbox_user_data_parts : "--BOUNDARY\nContent-Type: ${part.content_type}\n\n${part.content}\n"],
    ["--BOUNDARY--\n"],
  ))
}

# A managed node group launches through the EC2 Auto Scaling service-linked
# role, which needs its own grant on the key of an AMI shared from another
# account. Without it the group fails after about half an hour with
# Client.InvalidKMSKey.InvalidState. The owner's key policy lets this account
# create exactly this grant.
#
# The AWS CLI creates it, not aws_kms_grant: the provider reads a grant back
# with kms:ListGrants, which the owner's key policy does not give this account,
# so the resource fails right after it creates the grant. A grant name makes
# create-grant idempotent (the same name and parameters return the same grant),
# which is also how the destroy step finds the grant to retire.
resource "terraform_data" "sandbox_ami_autoscaling_grant" {
  count = local.sandbox_mng && local.sandbox_ami_foreign ? 1 : 0

  input = {
    region   = var.region
    key_arn  = var.sandbox_ami_kms_key_arn
    name     = "reducto-sandbox-${var.cluster_name}"
    grantee  = "arn:${data.aws_partition.current[0].partition}:iam::${data.aws_caller_identity.current[0].account_id}:role/aws-service-role/autoscaling.amazonaws.com/AWSServiceRoleForAutoScaling"
    retiring = "arn:${data.aws_partition.current[0].partition}:iam::${data.aws_caller_identity.current[0].account_id}:root"
  }

  triggers_replace = [var.sandbox_ami_kms_key_arn, var.cluster_name]

  provisioner "local-exec" {
    environment = self.input
    command     = "aws kms create-grant --region \"$region\" --key-id \"$key_arn\" --name \"$name\" --grantee-principal \"$grantee\" --retiring-principal \"$retiring\" --operations Encrypt Decrypt ReEncryptFrom ReEncryptTo GenerateDataKey GenerateDataKeyWithoutPlaintext DescribeKey CreateGrant --query GrantId --output text"
  }

  provisioner "local-exec" {
    when        = destroy
    environment = self.input
    command     = "id=$(aws kms create-grant --region \"$region\" --key-id \"$key_arn\" --name \"$name\" --grantee-principal \"$grantee\" --retiring-principal \"$retiring\" --operations Encrypt Decrypt ReEncryptFrom ReEncryptTo GenerateDataKey GenerateDataKeyWithoutPlaintext DescribeKey CreateGrant --query GrantId --output text) && aws kms retire-grant --region \"$region\" --key-id \"$key_arn\" --grant-id \"$id\""
  }

  lifecycle {
    precondition {
      condition     = var.sandbox_ami_kms_key_arn != null
      error_message = "sandbox_node_provisioner = managed_node_group with a sandbox AMI owned by another account (${local.sandbox_ami_owner}) needs sandbox_ami_kms_key_arn: the ARN of the KMS key that encrypts the AMI, which Reducto gives you with the AMI ID. Terraform grants it to EC2 Auto Scaling (with the AWS CLI); without the grant the node group fails at launch with Client.InvalidKMSKey.InvalidState."
    }
  }
}

# gVisor RuntimeClass. Its scheduling block adds the sandbox node selector and
# toleration to every pod that uses it, and the overhead makes the scheduler
# account for the runsc sentry and gofer of each sandbox pod (without it,
# sandbox nodes overcommit memory and OOM under load).
resource "kubectl_manifest" "gvisor_runtime_class" {
  count = var.enable_agent_sandbox ? 1 : 0

  yaml_body = yamlencode({
    apiVersion = "node.k8s.io/v1"
    kind       = "RuntimeClass"
    metadata   = { name = local.sandbox_runtime_class }
    handler    = "runsc"
    overhead = {
      podFixed = {
        cpu    = "50m"
        memory = "100Mi"
      }
    }
    scheduling = {
      nodeSelector = local.sandbox_node_label
      tolerations  = [merge(local.sandbox_node_taint, { operator = "Equal" })]
    }
  })

  server_side_apply = true
  force_conflicts   = true

  # The RuntimeClass references the sandbox nodes' label and taint; the
  # managed node group variant lives in module.eks. The shared module is
  # ordered after this, and its controller Service needs the load balancer
  # controller's webhook up.
  depends_on = [
    kubectl_manifest.karpenter_sandbox_node_pool,
    module.eks,
    helm_release.aws_load_balancer_controller,
  ]
}

# Controller, CRDs, sandbox namespace with the zero-egress deny-all, and the
# admission policies. Ordered after the sandbox pool and the RuntimeClass with
# cluster_ready, not with depends_on on the module block (which would defer the
# module's manifest data sources to apply time and break their for_each).
module "agent_sandbox" {
  count  = var.enable_agent_sandbox ? 1 : 0
  source = "../shared/agent-sandbox"

  cluster_ready = kubectl_manifest.gvisor_runtime_class[0].id

  # A literal, not the resource attribute: the module renders it into its
  # admission manifests, which must be known at plan time.
  runtime_class_name    = local.sandbox_runtime_class
  sandbox_namespace     = var.agent_sandbox_namespace
  sandbox_node_selector = local.sandbox_node_label
  sandbox_tolerations   = [local.sandbox_node_taint]

  # The system managed node group (eks.tf), like Karpenter and CoreDNS.
  controller_node_selector = { "worker-type" = "system" }
  controller_tolerations = [
    { key = "CriticalAddonsOnly", operator = "Exists", effect = "NoSchedule" },
  ]
}

# Infrastructure-derived chart values, passed through reducto-release
# extra_values (addons.tf) before reducto_extra_values_files: the module's
# k8s_agent_sandbox_values (namespace, RuntimeClass, node selector,
# tolerations, createDenyAll = false), the provider switch, and the warm pool.
# The chart renders none of it until agentService.enabled is true. The
# application settings (agentService.enabled, provider keys, callers, streaq
# workers, worker env, the agent-service profile) go in the operator's values
# file (docs/install/aws.md).
locals {
  agent_sandbox_chart_values = var.enable_agent_sandbox ? yamlencode({
    agentService = {
      sandboxProviders = {
        k8sAgentSandbox = merge(module.agent_sandbox[0].k8s_agent_sandbox_values, {
          enabled = true
          warmPools = {
            pi = { size = var.agent_sandbox_warm_pool_size }
          }
        })
      }
    }
  }) : null
}
