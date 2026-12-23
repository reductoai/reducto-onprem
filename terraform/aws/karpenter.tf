module "karpenter" {
  source  = "terraform-aws-modules/eks/aws//modules/karpenter"
  version = "21.12.0"

  # The cluster name comes from the EKS module, not from var.cluster_name with
  # depends_on = [module.eks]: this orders the access entry after the cluster,
  # and nothing more. A module-level depends_on defers every data source of
  # the Karpenter module whenever module.eks has any change (an add-on update,
  # enable_agent_sandbox), so the plan replaced the three node-role policy
  # attachments. With them detached, new aws-node pods could not pull their
  # image, the vpc-cni add-on update timed out, and the re-attach never ran.
  cluster_name = module.eks.cluster_name

  node_iam_role_additional_policies = {
    AmazonSSMManagedInstanceCore = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
  }
}

resource "helm_release" "karpenter_crd" {
  namespace  = "kube-system"
  name       = "karpenter-crd"
  repository = "oci://public.ecr.aws/karpenter"
  chart      = "karpenter-crd"
  version    = "1.8.3"
  wait       = false
  timeout    = var.helm_release_timeout

  # The EKS API endpoint becomes reachable before the cluster-creator access
  # policy and managed node group have finished. Waiting for the complete EKS
  # module prevents a fresh-install authorization race.
  depends_on = [module.eks]
}

resource "helm_release" "karpenter" {
  namespace  = "kube-system"
  name       = "karpenter"
  repository = "oci://public.ecr.aws/karpenter"
  chart      = "karpenter"
  version    = "1.8.3"
  wait       = false
  timeout    = var.helm_release_timeout

  values = concat(
    [<<-EOT
    controller:
      resources:
        requests:
          cpu: 500m
          memory: 2Gi
        limits:
          memory: 2Gi
    nodeSelector:
      worker-type: system
    tolerations:
      - key: CriticalAddonsOnly
        operator: Exists
    settings:
      clusterName: ${var.cluster_name}
      clusterEndpoint: ${module.eks.cluster_endpoint}
      interruptionQueue: ${module.karpenter.queue_name}
      vmMemoryOverheadPercent: 0.001
      featureGates:
        spotToSpotConsolidation: true
    EOT
    ],
    # ServiceMonitor requires the Prometheus Operator CRD, which is absent
    # when monitoring is disabled.
    var.enable_prometheus ? [yamlencode({
      serviceMonitor = {
        enabled = true
      }
    })] : []
  )

  depends_on = [
    helm_release.karpenter_crd,
    helm_release.prometheus_crds,
    module.karpenter,
    # The chart creates a Service, which the load balancer controller's webhook must be up to admit.
    helm_release.aws_load_balancer_controller,
  ]
}

resource "kubectl_manifest" "karpenter_node_class" {
  wait           = true
  delete_cascade = "Foreground"
  yaml_body      = <<-YAML
    apiVersion: karpenter.k8s.aws/v1
    kind: EC2NodeClass
    metadata:
      name: default
    spec:
      amiSelectorTerms:
        - alias: al2023@v20260120
      blockDeviceMappings:
        - deviceName: /dev/xvda
          ebs:
            volumeSize: 200Gi
            volumeType: gp3
            throughput: 250
      role: ${module.karpenter.node_iam_role_name}
      detailedMonitoring: true
      subnetSelectorTerms:
        - tags:
            karpenter.sh/discovery: ${var.cluster_name}
      securityGroupSelectorTerms:
        - tags:
            karpenter.sh/discovery: ${var.cluster_name}
      tags: ${jsonencode(merge(var.tags, { "karpenter.sh/discovery" = var.cluster_name }))}
  YAML

  # Keep the complete VPC, including NAT egress, available while Karpenter
  # finalizers terminate dynamic instances during destroy.
  depends_on = [helm_release.karpenter, module.vpc]
}

resource "kubectl_manifest" "karpenter_node_pool" {
  wait           = true
  delete_cascade = "Foreground"
  yaml_body      = <<-YAML
    apiVersion: karpenter.sh/v1
    kind: NodePool
    metadata:
      name: default
    spec:
      template:
        spec:
          expireAfter: Never
          terminationGracePeriod: 1h
          nodeClassRef:
            name: default
            group: karpenter.k8s.aws
            kind: EC2NodeClass
          requirements:
            - key: "kubernetes.io/arch"
              operator: In
              values: ["amd64"]
            - key: "kubernetes.io/os"
              operator: In
              values: ["linux"]
            - key: "karpenter.k8s.aws/instance-category"
              operator: In
              values: ["c"]
            - key: "karpenter.k8s.aws/instance-hypervisor"
              operator: In
              values: ["nitro"]
            - key: "karpenter.k8s.aws/instance-cpu"
              operator: In
              values: ["8", "16"]
            - key: "karpenter.k8s.aws/instance-capability-flex"
              operator: In
              values: ["false"]
      disruption:
        budgets:
          - nodes: 100%
        consolidateAfter: 3m
        consolidationPolicy: WhenEmptyOrUnderutilized
  YAML

  # Delete the NodePool before its NodeClass and retain VPC/NAT egress until
  # Karpenter has finished terminating every dynamic instance.
  depends_on = [
    kubectl_manifest.karpenter_node_class,
    module.vpc,
  ]
}

#
# Agent-service sandbox nodes (var.enable_agent_sandbox with
# sandbox_node_provisioner = "karpenter"; see agent-sandbox.tf). The managed
# node group variant lives in eks.tf.
#

data "aws_caller_identity" "current" {
  count = var.enable_agent_sandbox ? 1 : 0
}

data "aws_partition" "current" {
  count = var.enable_agent_sandbox ? 1 : 0
}

data "aws_ami" "sandbox" {
  count = var.enable_agent_sandbox ? 1 : 0

  include_deprecated = true

  filter {
    name   = "image-id"
    values = [var.sandbox_ami_id]
  }
}

locals {
  sandbox_ami_owner   = try(data.aws_ami.sandbox[0].owner_id, "")
  sandbox_ami_foreign = var.enable_agent_sandbox && local.sandbox_ami_owner != "" && local.sandbox_ami_owner != try(data.aws_caller_identity.current[0].account_id, "")
}

# A sandbox AMI shared from another account (Reducto's node-AMI pipeline) sits on
# the owner's CMK. Launching it with an encrypted root volume re-encrypts the
# snapshot, which needs this IAM grant on top of the owner's key policy; without
# it every sandbox node is terminated at launch with
# Client.InvalidKMSKey.InvalidState. A
# separate inline policy: the module's managed controller policy is at the
# 6144-character IAM limit.
resource "aws_iam_role_policy" "karpenter_sandbox_ami_kms" {
  count = local.sandbox_karpenter && local.sandbox_ami_foreign ? 1 : 0

  name = "SandboxAmiOwnerKmsViaEc2"
  role = module.karpenter.iam_role_name
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid    = "SandboxAmiOwnerKmsViaEc2"
      Effect = "Allow"
      Action = [
        "kms:CreateGrant",
        "kms:Decrypt",
        "kms:DescribeKey",
        "kms:GenerateDataKeyWithoutPlaintext",
        "kms:ReEncryptFrom",
        "kms:ReEncryptTo",
      ]
      Resource = "arn:${data.aws_partition.current[0].partition}:kms:${var.region}:${local.sandbox_ami_owner}:key/*"
      Condition = {
        StringEquals = { "kms:ViaService" = "ec2.${var.region}.amazonaws.com" }
        # Only the node-AMI key, not every key of the owner account.
        "ForAnyValue:StringEquals" = { "kms:ResourceAliases" = ["alias/node-ami"] }
      }
    }]
  })
}

# Sandbox nodes get their own role. The general Karpenter node role carries SSM
# and the CNI policy, and a gVisor escape would read its credentials from IMDS.
# This one can only join the cluster and pull the EKS add-on images; aws-node
# gets its permissions from its own IRSA role (eks.tf).
resource "aws_iam_role" "sandbox_node" {
  count = local.sandbox_karpenter ? 1 : 0

  name                  = "reducto-sandbox-node-${var.cluster_name}"
  force_detach_policies = true
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })

  tags = var.tags
}

resource "aws_iam_role_policy_attachment" "sandbox_node" {
  for_each = local.sandbox_karpenter ? toset(["AmazonEKSWorkerNodePolicy", "AmazonEC2ContainerRegistryPullOnly"]) : toset([])

  role       = aws_iam_role.sandbox_node[0].name
  policy_arn = "arn:${data.aws_partition.current[0].partition}:iam::aws:policy/${each.value}"
}

resource "aws_eks_access_entry" "sandbox_node" {
  count = local.sandbox_karpenter ? 1 : 0

  cluster_name  = module.eks.cluster_name
  principal_arn = aws_iam_role.sandbox_node[0].arn
  type          = "EC2_LINUX"

  tags = var.tags
}

# The Karpenter module lets its controller pass only the general node role.
resource "aws_iam_role_policy" "karpenter_sandbox_pass_role" {
  count = local.sandbox_karpenter ? 1 : 0

  name = "SandboxNodePassRole"
  role = module.karpenter.iam_role_name
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "SandboxNodePassRole"
      Effect    = "Allow"
      Action    = "iam:PassRole"
      Resource  = aws_iam_role.sandbox_node[0].arn
      Condition = { StringEquals = { "iam:PassedToService" = "ec2.amazonaws.com" } }
    }]
  })
}

# Nodes boot sandbox_ami_id, with runsc baked in: nothing is downloaded at node
# boot. The user data registers the runsc handler with containerd and installs
# the node firewall (agent-sandbox.tf). Encrypted root volume.
resource "kubectl_manifest" "karpenter_sandbox_node_class" {
  count          = local.sandbox_karpenter ? 1 : 0
  wait           = true
  delete_cascade = "Foreground"
  yaml_body      = <<-YAML
    apiVersion: karpenter.k8s.aws/v1
    kind: EC2NodeClass
    metadata:
      name: reducto-sandbox
    spec:
      amiFamily: AL2023
      amiSelectorTerms:
        - id: ${var.sandbox_ami_id}
      blockDeviceMappings:
        - deviceName: /dev/xvda
          ebs:
            volumeSize: 150Gi
            volumeType: gp3
            encrypted: true
      role: ${aws_iam_role.sandbox_node[0].name}
      detailedMonitoring: true
      subnetSelectorTerms:
        - tags:
            karpenter.sh/discovery: ${var.cluster_name}
      securityGroupSelectorTerms:
        - tags:
            karpenter.sh/discovery: ${var.cluster_name}
      tags: ${jsonencode(merge(var.tags, { "karpenter.sh/discovery" = var.cluster_name }))}
      # JSON-quoted: a heredoc does not re-indent interpolated lines, so a
      # multi-line MIME document embedded as a YAML block would shift every
      # line after the first (and break the NodeConfig).
      userData: ${jsonencode(local.sandbox_karpenter_user_data)}
  YAML

  # The KMS grant must exist before the first launch of a foreign AMI, and the
  # node role must be usable before the first node. Keep the VPC and NAT egress
  # while Karpenter terminates the nodes on destroy.
  depends_on = [
    helm_release.karpenter,
    aws_iam_role_policy.karpenter_sandbox_ami_kms,
    aws_iam_role_policy.karpenter_sandbox_pass_role,
    aws_iam_role_policy_attachment.sandbox_node,
    aws_eks_access_entry.sandbox_node,
    module.vpc,
  ]
}

# On-demand only (untrusted-code isolation nodes should not be interrupted
# mid-task), Nitro c/m/r with 2-31 vCPUs, generation 7 or later. Only pods that
# tolerate the taint land here; the gvisor RuntimeClass adds the toleration.
resource "kubectl_manifest" "karpenter_sandbox_node_pool" {
  count          = local.sandbox_karpenter ? 1 : 0
  wait           = true
  delete_cascade = "Foreground"
  yaml_body      = <<-YAML
    apiVersion: karpenter.sh/v1
    kind: NodePool
    metadata:
      name: reducto-sandbox
    spec:
      disruption:
        budgets:
          - nodes: 25%
        consolidateAfter: 10m
        consolidationPolicy: WhenEmptyOrUnderutilized
      template:
        metadata:
          labels: ${jsonencode(local.sandbox_node_label)}
        spec:
          expireAfter: Never
          # Without it a drifted node (a new sandbox_ami_id) is never replaced:
          # every warm-pool pod carries karpenter.sh/do-not-disrupt.
          terminationGracePeriod: ${var.sandbox_node_termination_grace_period}
          nodeClassRef:
            group: karpenter.k8s.aws
            kind: EC2NodeClass
            name: reducto-sandbox
          requirements:
            - key: "kubernetes.io/arch"
              operator: In
              values: ["amd64"]
            - key: "kubernetes.io/os"
              operator: In
              values: ["linux"]
            - key: "karpenter.k8s.aws/instance-category"
              operator: In
              values: ["c", "m", "r"]
            - key: "karpenter.k8s.aws/instance-hypervisor"
              operator: In
              values: ["nitro"]
            - key: "karpenter.k8s.aws/instance-capability-flex"
              operator: In
              values: ["false"]
            - key: "karpenter.k8s.aws/instance-generation"
              # Karpenter 1.8's NodePool CRD has Gt/Lt but no Gte.
              operator: Gt
              values: ["6"]
            - key: "karpenter.k8s.aws/instance-cpu"
              operator: Gt
              values: ["1"]
            - key: "karpenter.k8s.aws/instance-cpu"
              operator: Lt
              values: ["32"]
            - key: "karpenter.sh/capacity-type"
              operator: In
              values: ["on-demand"]
          taints: ${jsonencode([local.sandbox_node_taint])}
  YAML

  # Delete the NodePool before its NodeClass and keep VPC/NAT egress until
  # Karpenter has terminated every sandbox instance.
  depends_on = [
    kubectl_manifest.karpenter_sandbox_node_class,
    module.vpc,
  ]
}
