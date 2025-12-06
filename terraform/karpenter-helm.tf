###############################################
# Karpenter helm release
###############################################
resource "helm_release" "karpenter" {
  name             = "karpenter"
  namespace        = "karpenter"
  create_namespace = true

  repository = "oci://public.ecr.aws/karpenter"
  chart      = "karpenter"
  version    = "1.8.2"

  values = [
    yamlencode({
      installCRDs = true
      replicas    = 1
      nodeSelector = {
        "karpenter.sh/controller" = "true"
      }
      serviceAccount = {
        annotations = {
          "eks.amazonaws.com/role-arn" = module.karpenter.iam_role_arn
        }
      }
      settings = {
        clusterEndpoint   = module.eks.cluster_endpoint
        clusterName       = module.eks.cluster_name
        interruptionQueue = module.karpenter.queue_name
      }
      controller = {
        resources = {
          requests = {
            cpu    = "500m"
            memory = "1Gi"
          }
          limits = {
            cpu    = "1"
            memory = "1Gi"
          }
        }
      }
    })
  ]

  depends_on = [
    module.eks,
    module.karpenter
  ]
}

###############################################
# Karpenter locals
###############################################
locals {
  karpenter_userdata = <<-EOT
#!/bin/bash
/etc/eks/bootstrap.sh ${var.cluster_name} --apiserver-endpoint ${module.eks.cluster_endpoint} --b64-cluster-ca ${module.eks.cluster_certificate_authority_data}

echo "net.core.somaxconn = 32768" >> /etc/sysctl.conf
echo "net.core.rmem_default = 262144" >> /etc/sysctl.conf
echo "net.core.rmem_max = 16777216" >> /etc/sysctl.conf
echo "net.core.wmem_default = 262144" >> /etc/sysctl.conf
echo "net.core.wmem_max = 16777216" >> /etc/sysctl.conf
sysctl -p

yum update -y
yum install -y amazon-cloudwatch-agent
EOT

  karpenter_block_device_mappings = [
    {
      deviceName = "/dev/xvda"
      ebs = {
        volumeSize          = "50Gi"
        volumeType          = "gp3"
        iops                = 3000
        throughput          = 125
        encrypted           = true
        deleteOnTermination = true
      }
    }
  ]

  karpenter_metadata_options = {
    httpEndpoint            = "enabled"
    httpProtocolIPv6        = "disabled"
    httpPutResponseHopLimit = 2
    httpTokens              = "required"
  }

  karpenter_common_tags = {
    Project     = "opsfleet"
    Environment = var.environment
    ManagedBy   = "karpenter"
  }

  karpenter_nodepool_base_requirements = [
    {
      key      = "karpenter.sh/capacity-type"
      operator = "In"
      values   = ["spot"]
    },
    {
      key      = "kubernetes.io/os"
      operator = "In"
      values   = ["linux"]
    },
    {
      key      = "karpenter.k8s.aws/instance-category"
      operator = "In"
      values   = ["c", "m", "r", "t"]
    },
    {
      key      = "karpenter.k8s.aws/instance-size"
      operator = "NotIn"
      values   = ["nano", "micro", "small"]
    }
  ]

  karpenter_nodepool_disruption = {
    consolidationPolicy = "WhenEmpty"
    consolidateAfter    = "30s"
    expireAfter         = "2160h" # 90 days
  }

  karpenter_nodepool_limits = {
    cpu    = "1000"
    memory = "1000Gi"
  }
}

resource "kubectl_manifest" "karpenter_nodeclass_x86" {
  yaml_body = yamlencode({
    apiVersion = "karpenter.k8s.aws/v1"
    kind       = "EC2NodeClass"
    metadata = {
      name = "x86-nodeclass"
      annotations = {
        "kubernetes.io/description" = "EC2NodeClass for x86_64 instances with optimized configuration"
      }
    }
    spec = {
      role            = module.karpenter.node_iam_role_name
      instanceProfile = module.karpenter.instance_profile_name

      subnetSelectorTerms = [
        {
          tags = {
            "karpenter.sh/discovery" = var.cluster_name
          }
        }
      ]

      securityGroupSelectorTerms = [
        {
          tags = {
            "karpenter.sh/discovery" = var.cluster_name
          }
        }
      ]

      amiSelectorTerms = [
        {
          alias = "al2023@latest"
        }
      ]

      userData            = local.karpenter_userdata
      blockDeviceMappings = local.karpenter_block_device_mappings
      metadataOptions     = local.karpenter_metadata_options

      tags = merge(local.karpenter_common_tags, {
        NodeClass = "x86"
      })
    }
  })

  depends_on = [helm_release.karpenter]
}

###############################################
# Karpenter manifests
###############################################
resource "kubectl_manifest" "karpenter_nodeclass_arm64" {
  yaml_body = yamlencode({
    apiVersion = "karpenter.k8s.aws/v1"
    kind       = "EC2NodeClass"
    metadata = {
      name = "arm64-nodeclass"
      annotations = {
        "kubernetes.io/description" = "EC2NodeClass for ARM64/Graviton instances with optimized configuration"
      }
    }
    spec = {
      role            = module.karpenter.node_iam_role_name
      instanceProfile = module.karpenter.instance_profile_name

      subnetSelectorTerms = [
        {
          tags = {
            "karpenter.sh/discovery" = var.cluster_name
          }
        }
      ]

      securityGroupSelectorTerms = [
        {
          tags = {
            "karpenter.sh/discovery" = var.cluster_name
          }
        }
      ]

      amiSelectorTerms = [
        {
          alias = "al2023@latest"
        }
      ]

      userData            = local.karpenter_userdata
      blockDeviceMappings = local.karpenter_block_device_mappings
      metadataOptions     = local.karpenter_metadata_options

      tags = merge(local.karpenter_common_tags, {
        NodeClass = "arm64"
      })
    }
  })

  depends_on = [helm_release.karpenter]
}

resource "kubectl_manifest" "karpenter_nodepool_spot_x86" {
  yaml_body = yamlencode({
    apiVersion = "karpenter.sh/v1"
    kind       = "NodePool"
    metadata = {
      name = "spot-x86"
      annotations = {
        "kubernetes.io/description" = "Spot instances for x86_64 workloads with cost optimization"
      }
    }
    spec = {
      template = {
        metadata = {
          labels = {
            node-type         = "spot-x86"
            cost-optimization = "true"
            architecture      = "amd64"
          }
          annotations = {
            "cluster-autoscaler.kubernetes.io/safe-to-evict" = "true"
          }
        }
        spec = {
          requirements = concat(
            local.karpenter_nodepool_base_requirements,
            [
              {
                key      = "kubernetes.io/arch"
                operator = "In"
                values   = ["amd64"]
              },
              {
                key      = "karpenter.k8s.aws/instance-generation"
                operator = "Gt"
                values   = ["3"]
              }
            ]
          )

          nodeClassRef = {
            group = "karpenter.k8s.aws"
            kind  = "EC2NodeClass"
            name  = "x86-nodeclass"
          }

          taints = [
            {
              key    = "karpenter.sh/spot"
              value  = "true"
              effect = "NoSchedule"
            }
          ]
        }
      }

      disruption = local.karpenter_nodepool_disruption
      limits     = local.karpenter_nodepool_limits
    }
  })

  depends_on = [
    kubectl_manifest.karpenter_nodeclass_x86,
    helm_release.karpenter
  ]
}

resource "kubectl_manifest" "karpenter_nodepool_spot_arm64" {
  yaml_body = yamlencode({
    apiVersion = "karpenter.sh/v1"
    kind       = "NodePool"
    metadata = {
      name = "spot-arm64"
      annotations = {
        "kubernetes.io/description" = "Spot Graviton instances for ARM64 workloads with superior price/performance"
      }
    }
    spec = {
      template = {
        metadata = {
          labels = {
            node-type         = "spot-arm64"
            cost-optimization = "true"
            architecture      = "arm64"
            graviton          = "true"
          }
          annotations = {
            "cluster-autoscaler.kubernetes.io/safe-to-evict" = "true"
          }
        }
        spec = {
          requirements = concat(
            local.karpenter_nodepool_base_requirements,
            [
              {
                key      = "kubernetes.io/arch"
                operator = "In"
                values   = ["arm64"]
              },
              {
                key      = "karpenter.k8s.aws/instance-generation"
                operator = "Gt"
                values   = ["5"] # Graviton instances start from gen 6
              }
            ]
          )

          nodeClassRef = {
            group = "karpenter.k8s.aws"
            kind  = "EC2NodeClass"
            name  = "arm64-nodeclass"
          }

          taints = [
            {
              key    = "karpenter.sh/spot"
              value  = "true"
              effect = "NoSchedule"
            },
            {
              key    = "kubernetes.io/arch"
              value  = "arm64"
              effect = "NoSchedule"
            }
          ]
        }
      }

      disruption = local.karpenter_nodepool_disruption
      limits     = local.karpenter_nodepool_limits
    }
  })

  depends_on = [
    kubectl_manifest.karpenter_nodeclass_arm64,
    helm_release.karpenter
  ]
}