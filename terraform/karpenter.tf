###############################################################################
# Karpenter
###############################################################################
module "karpenter" {
  source  = "terraform-aws-modules/eks/aws//modules/karpenter"
  version = "21.3.2"

  cluster_name     = local.cluster_name
  namespace        = "kube-system"
  queue_name       = "${var.environment_short}-eos-karpenter"


  create_pod_identity_association = true

  # SQS queue configuration for spot interruption handling
  enable_spot_termination = "true"

  # Attach additional IAM policies to the Karpenter node IAM role
  node_iam_role_additional_policies = {
    AmazonSSMManagedInstanceCore = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
  }
}