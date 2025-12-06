# OpsFleet AWS EKS + Karpenter Reference Implementation

This repo contains a compact reference implementation of an AWS EKS platform built with Terraform and Karpenter. The goal is to provide a clean baseline you can extend for real projects while keeping the documentation focused on *how to use this repo* (not a full AWS/EKS textbook).

## What this repository provides

- **Network + cluster foundations** managed with Terraform.
- **Karpenter-based autoscaling** for fast node provisioning.
- **Multi-architecture support** (amd64 + arm64) when enabled in your workloads.
- **Example manifests** to validate that Karpenter is working.

> This README intentionally stays concise. Detailed design rationale belongs in `ARCHITECTURE.md`.

## Repository layout

- `terraform/` — Infrastructure code (VPC, EKS, IAM, Karpenter, and supporting resources).

## Prerequisites

- Terraform
- AWS CLI
- kubectl
- Helm

```bash
terraform -version
aws --version
kubectl version --client
helm version
```

## Quick start

1) **Authenticate to AWS**

```bash
aws configure --profile <profile>
aws sts get-caller-identity --profile <profile>
```

2) **Initialize and apply Terraform**

```bash
cd terraform
terraform init
terraform plan
terraform apply
```

3) **Configure kubectl**

```bash
aws eks update-kubeconfig \
  --region <region> \
  --name <cluster-name> \
  --profile <profile>

kubectl get nodes
kubectl get pods -A
```

## Karpenter node provisioning model (high level)

This implementation is designed around **workload-driven provisioning**:

- Pods express requirements (arch, capacity type, resources).
- Karpenter selects eligible instance types.
- Nodes are created in private subnets and deprovisioned when no longer needed (based on your NodePool settings).

If your repo defines separate NodePools, a common pattern is:

- **General purpose** for baseline services.
- **Spot** for cost-optimized, interruption-tolerant workloads.
- **Monitoring/critical** with more conservative constraints.

## Useful checks:

```bash
kubectl get nodepools
kubectl get ec2nodeclasses
kubectl get nodes -o wide
kubectl get events --sort-by=.lastTimestamp | tail -50
kubectl logs -n karpenter deployment/karpenter --tail=200
```

## Scheduling examples

Target an architecture:

```yaml
spec:
  nodeSelector:
    kubernetes.io/arch: arm64
```

Target a Spot NodePool (example label/key — adjust to your repo):

```yaml
spec:
  nodeSelector:
    karpenter.sh/capacity-type: spot
  tolerations:
    - key: "karpenter.sh/capacity-type"
      operator: "Equal"
      value: "spot"
      effect: "NoSchedule"
```

## Operational notes

- Prefer an S3 backend for shared state in team environments.
- Review NodePool limits and consolidation settings to protect critical workloads.
- Keep EKS control plane logging enabled for easier troubleshooting.

## Cleanup

```bash
cd terraform
terraform destroy
```

## Further reading

- `ARCHITECTURE.md` for design decisions and environment-specific choices.
- AWS EKS, Karpenter, and Terraform official documentation.