###############################################################################
# Default region - us-west-2 (Oregon)
###############################################################################
provider "aws" {
  region  = var.region
  profile = var.profile_name
  default_tags {
    tags = var.default_tags
  }
}

###############################################################################
# Global region - us-east-1 (N.Virginia)
###############################################################################
provider "aws" {
  region  = "us-east-1"
  alias   = "virginia"
  profile = var.profile_name
  default_tags {
    tags = var.default_tags
  }
}

###############################################################################
# Kubernetes provider
###############################################################################
data "aws_eks_cluster_auth" "eks" {
  name = module.eks.cluster_name
}
provider "kubernetes" {
  host                   = module.eks.cluster_endpoint
  cluster_ca_certificate = base64decode(module.eks.cluster_certificate_authority_data)
  token                  = data.aws_eks_cluster_auth.eks.token
}

###############################################################################
# Helm provider
###############################################################################
provider "helm" {
  kubernetes = {
    host                   = module.eks.cluster_endpoint
    cluster_ca_certificate = base64decode(module.eks.cluster_certificate_authority_data)
    token                  = data.aws_eks_cluster_auth.eks.token
  }
}

###############################################################################
# Kubectl provider
###############################################################################
provider "kubectl" {
  apply_retry_count      = 5
  host                   = module.eks.cluster_endpoint
  cluster_ca_certificate = base64decode(module.eks.cluster_certificate_authority_data)
  token                  = data.aws_eks_cluster_auth.eks.token
  load_config_file       = false
}

###############################################################################
# Store Terraform state file into S3 bucke
###############################################################################
terraform {
  backend "s3" {
    profile      = "ognjentest"
    bucket       = "ognjentest-terraform-state-files"
    key          = "dev/terraform-state"
    region       = "us-west-2"
    use_lockfile = true
  }
}

###############################################################################
# AWS caller identity
###############################################################################
data "aws_caller_identity" "current" {}

###############################################################################
# AWS availability zones
###############################################################################
data "aws_availability_zones" "available" {
  state = "available"
}

###############################################################################
# ECR auth token
###############################################################################
data "aws_ecrpublic_authorization_token" "token" {
  provider = aws.virginia
}