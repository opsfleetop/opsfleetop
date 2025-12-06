###############################################
# EKS Cluster
###############################################
locals {
  cluster_name    = "${var.environment}-${var.cluster_name}"
  cluster_version = "1.34"
  instance_types  = var.instance_types
}

module "eks" {
  name = local.cluster_name

  source                                   = "terraform-aws-modules/eks/aws"
  version                                  = "21.0.0"
  vpc_id                                   = module.vpc.vpc_id
  subnet_ids                               = module.vpc.private_subnets
  enable_cluster_creator_admin_permissions = true
  create_cloudwatch_log_group              = false

  addons = {
    vpc-cni = {
      addon_version               = data.aws_eks_addon_version.vpc_cni_latest.version
      resolve_conflicts_on_create = "OVERWRITE"
      resolve_conflicts_on_update = "OVERWRITE"
    }
    
    kube-proxy = {
      addon_version = data.aws_eks_addon_version.kube_proxy_latest.version
      resolve_conflicts_on_create = "OVERWRITE"
      resolve_conflicts_on_update = "OVERWRITE"
    }

    coredns = {
      addon_version = data.aws_eks_addon_version.coredns_latest.version
      resolve_conflicts_on_create = "OVERWRITE"
      resolve_conflicts_on_update = "OVERWRITE"
    }

    eks-pod-identity-agent = {
      addon_version = data.aws_eks_addon_version.eks_pod_identity_agent_latest.version
      resolve_conflicts_on_create = "OVERWRITE"
      resolve_conflicts_on_update = "OVERWRITE"
    }
  }
  eks_managed_node_groups = {
    karpenter = {
      ami_type       = "AL2023_x86_64_STANDARD"
      instance_types = ["t3.micro"]

      min_size     = 1
      max_size     = 1
      desired_size = 1
      labels = {
        "karpenter.sh/controller" = "true"
      }
      node_iam_role_additional_policies = {
        policy1 = "arn:aws:iam::aws:policy/service-role/AmazonEBSCSIDriverPolicy",
        policy2 = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy",
        policy3 = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
      }
      enable_bootstrap_user_data = true
      cloudinit_pre_nodeadm = [
        {
          content_type = "application/node.eks.aws"
          content      = <<-EOT
            ---
            apiVersion: node.eks.aws/v1alpha1
            kind: NodeConfig
            spec:
              kubelet:
                config:
                  shutdownGracePeriod: 30s
          EOT
        }
      ]
    }
  }
  node_security_group_tags = merge(var.default_tags, {
    "karpenter.sh/discovery" = var.cluster_name
  })

  security_group_additional_rules = {
    ingress = {
      description = "HTTPS from VPC subnets"
      from_port   = 443
      to_port     = 443
      protocol    = "tcp"
      cidr_blocks = concat(
        module.vpc.private_subnets_cidr_blocks,
        module.vpc.public_subnets_cidr_blocks,
      )
    },
    egress = {
      description = "Allow all egress"
      from_port   = 0
      to_port     = 0
      protocol    = "-1"
      cidr_blocks = ["0.0.0.0/0"]
    }
  }

  node_security_group_additional_rules = {
    ingress_all_from_cluster_sg = {
      description                   = "Allow all traffic from the EKS cluster security group to the nodes"
      type                          = "ingress"
      protocol                      = "-1"
      from_port                     = 0
      to_port                       = 0
      source_cluster_security_group = true
    }
  }
}

###############################################
# Addons version
###############################################
data "aws_eks_addon_version" "vpc_cni_latest" {
  addon_name         = "vpc-cni"
  kubernetes_version = local.cluster_version
  most_recent        = true
}

data "aws_eks_addon_version" "kube_proxy_latest" {
  addon_name         = "kube-proxy"
  kubernetes_version = local.cluster_version
  most_recent        = true
}

data "aws_eks_addon_version" "eks_pod_identity_agent_latest" {
  addon_name         = "eks-pod-identity-agent"
  kubernetes_version = local.cluster_version
  most_recent        = true
}

data "aws_eks_addon_version" "coredns_latest" {
  addon_name         = "coredns"
  kubernetes_version = local.cluster_version
  most_recent        = true
}