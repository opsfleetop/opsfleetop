###############################################
# EKS
###############################################
output "eks_cluster_name" {
  description = "Name of the EKS cluster."
  value = module.eks.cluster_name
}

output "eks_cluster_version" {
  description = "Kubernetes version of the EKS cluster."
  value = module.eks.cluster_version
}

output "eks_oidc_provider_arn" {
  description = "ARN of the EKS OIDC provider used for IAM Roles for Service Accounts."
  value = module.eks.oidc_provider_arn
}

output "eks_cluster_endpoint" {
  description = "API endpoint URL for the EKS cluster."
  value = module.eks.cluster_endpoint
}

output "eks_cluster_certificate_authority_data" {
  description = "Base64-encoded certificate authority data for the EKS cluster."
  value     = module.eks.cluster_certificate_authority_data
  sensitive = true
}

###############################################################################
# VPC
###############################################################################
output "vpc_id" {
  description = "ID of the created VPC."
  value = module.vpc.vpc_id
}

output "private_subnet_ids" {
  description = "List of private subnet IDs created for the VPC."
  value = module.vpc.private_subnets
}

output "public_subnet_ids" {
  description = "List of public subnet IDs created for the VPC."
  value = module.vpc.public_subnets
}

###############################################################################
# Karpenter
###############################################################################
output "karpenter_iam_role_arn" {
  description = "IAM Role ARN used by Karpenter for controller operations."
  value = module.karpenter.iam_role_arn
}

output "karpenter_node_iam_role_name" {
  description = "IAM Role name assigned to EC2 nodes launched by Karpenter."
  value = module.karpenter.node_iam_role_name
}

output "karpenter_instance_profile_name" {
  description = "Instance profile name associated with Karpenter-managed EC2 nodes."
  value = module.karpenter.instance_profile_name
}

output "karpenter_interruption_queue_name" {
  description = "Name of the SQS interruption queue used by Karpenter."
  value = module.karpenter.queue_name
}
