####################################################
# General
####################################################
variable "region" {
  type = string

  description = "AWS region in which to deploy resources."

  validation {
    condition     = can(regex("^([a-z]{2}-[a-z]+-\\d)$", var.region))
    error_message = "region must be a valid AWS region identifier, e.g. eu-west-1 or us-east-1."
  }
}

variable "profile_name" {
  type = string

  description = "Name of the AWS profile to use."

  validation {
    condition     = length(trimspace(var.profile_name)) > 0
    error_message = "profile_name must be a non-empty string."
  }
}

variable "environment" {
  type = string

  description = "Deployment environment name."

  validation {
    condition     = contains(["development", "stage", "staging", "test", "prod", "production"], lower(var.environment))
    error_message = "environment must be one of: dev, stage, staging, test, prod, production."
  }
}

variable "environment_short" {
  type = string

  description = "Short code for the environment (e.g., dev, stg, prd)."

  validation {
    condition     = contains(["dev", "stg", "prd", "test"], lower(var.environment_short))
    error_message = "environment_short must be one of: dev, stg, prd, test."
  }
}

variable "default_tags" {
  type = map(string)

  description = "Default tags to apply to all resources."

  validation {
    condition     = length(var.default_tags) > 0
    error_message = "default_tags must contain at least one key-value pair."
  }
}

variable "organization" {
  type        = string
  description = "Name of the organization or tenant identifier."

  validation {
    condition     = length(trimspace(var.organization)) > 0
    error_message = "organization must be a non-empty string."
  }
}

####################################################
# VPC
####################################################
variable "vpc_cidr" {
  type = string

  description = "CIDR block for the VPC."

  validation {
    condition     = can(cidrnetmask(var.vpc_cidr))
    error_message = "vpc_cidr must be a valid IPv4 CIDR block, e.g. 10.0.0.0/16."
  }
}

variable "public_subnets" {
  type = list(string)

  description = "List of CIDR blocks for public subnets."

  validation {
    condition     = length(var.public_subnets) > 0 && alltrue([for s in var.public_subnets : can(cidrnetmask(s))])
    error_message = "public_subnets must be a non-empty list of valid IPv4 CIDR blocks."
  }
}

variable "private_subnets" {
  type = list(string)

  description = "List of CIDR blocks for private subnets."

  validation {
    condition     = length(var.private_subnets) > 0 && alltrue([for s in var.private_subnets : can(cidrnetmask(s))])
    error_message = "private_subnets must be a non-empty list of valid IPv4 CIDR blocks."
  }
}

variable "availability_zones" {
  type = list(string)

  description = "List of availability zones to use."

  validation {
    condition     = length(var.availability_zones) > 0
    error_message = "availability_zones must be a non-empty list of AZ names (e.g. eu-west-1a)."
  }
}

####################################################
# EKS
####################################################
variable "cluster_name" {
  type = string

  description = "Name of the EKS cluster."

  validation {
    condition     = length(trimspace(var.cluster_name)) > 0 && length(var.cluster_name) <= 100
    error_message = "cluster_name must be a non-empty string up to 100 characters."
  }
}

variable "min_capacity" {
  type = number

  description = "Minimum number of nodes in the EKS node group."

  validation {
    condition     = var.min_capacity >= 0
    error_message = "min_capacity must be greater than or equal to 0."
  }
}

variable "max_capacity" {
  type = number

  description = "Maximum number of nodes in the EKS node group."

  validation {
    condition     = var.max_capacity > 0
    error_message = "max_capacity must be greater than 0."
  }
}

variable "instance_types" {
  type = list(string)

  description = "List of instance types to use for the EKS node group."

  validation {
    condition     = length(var.instance_types) > 0
    error_message = "instance_types must be a non-empty list of EC2 instance type strings."
  }
}

variable "desired_capacity" {
  type = number

  description = "Desired number of nodes in the EKS node group."

  validation {
    condition     = var.desired_capacity >= 0
    error_message = "desired_capacity must be greater than or equal to 0."
  }
}

variable "disk_size" {
  type = number

  description = "Disk size in GiB for worker nodes."

  validation {
    condition     = var.disk_size >= 20
    error_message = "disk_size must be at least 20 GiB."
  }
}

variable "private_cluster" {
  type = bool

  description = "Whether to create a private EKS cluster (no public endpoint)."
}