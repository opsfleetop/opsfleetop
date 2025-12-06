# Innovate Inc. – Cloud Architecture (AWS)

This document proposes a simple, secure, and cost-aware AWS setup for Innovate Inc.
The goal is to support the current low traffic and scale safely to a much larger user base.

The application:
- Backend: Python / Flask REST API
- Frontend: React SPA (served via S3 + CloudFront)
- Database: PostgreSQL
- Sensitive user data
- CI/CD with frequent releases

We recommend AWS for this production because EKS and supporting services are mature and well-supported.
The same high-level design can be mapped to GCP later if needed.

---

## 1. Cloud environment structure

### Recommended AWS accounts

For a small but fast-growing startup, we recommend **four AWS accounts** managed under **AWS Organizations**.
This means having one **root/management** account and multiple **member** accounts for workloads.

The accounts:

1. **Development account**
   - Lower-cost testing environment.
   - Faster iteration.
   - Uses more Spot capacity.

2. **Staging account**
   - Production-like testing.
   - Used for release validation and load tests.

3. **Production account**
   - Runs live workloads.
   - Strongest access rules and change controls.
   - Clean separation for audits and compliance.

4. **Shared services account**
   - Hosts centralized tooling and connectivity.
   - Examples:
     - VPN / private connectivity
     - Centralized monitoring and logging
     - Centralized ArgoCD

If Innovate Inc. wants to start even simpler and cheaper at the beginning, an acceptable first step is **two AWS accounts**:

- **Dev/Stage account**
- **Production account**

As the business grows, we can evolve this into the 4-account model by:
- Splitting **stage** from **dev**
- Adding a **shared services/management** account for centralized ArgoCD and monitoring (Grafana/Loki/Mimir/Tempo stack)

This gives a smooth path from a small startup setup to a more mature structure without re-architecting everything.

Why AWS Organizations:
- Better cost tracking and chargeback per environment
- Stronger isolation between environments
- Smaller blast radius if something goes wrong
- Easier policy enforcement with SCPs
- Cleaner path to compliance as the company grows

---

## 2. Network design

### VPC layout

Each account should have its own VPC.
For the EKS VPC, use **3 Availability Zones**.

To strengthen isolation for worker nodes, we would allocate a **secondary VPC CIDR from the CGNAT range (100.64.0.0/10)** and create the EKS **node subnets** from that range. This keeps node IPs in a dedicated, non-public address space and reduces the chance of IP overlap with typical enterprise RFC1918 networks. It also makes it easier to apply clear routing and security boundaries for node traffic while still allowing controlled access to internal services through VPC routing and security groups.

Subnets:
- **Public subnets**
  - Application Load Balancer (ALB)
  - NAT Gateways
  - No app pods here
  - For dev and staging, we will use an **internal (private) ALB**. Public ALB will be used only in production.

- **Private subnets**
  - EKS worker nodes
  - Application pods
  - EKS internal services

- **Database subnets**
  - Aurora PostgreSQL (no internet route)

### Network security

Main controls:
- **Security groups**
  - ALB SG: allow 80/443 from the internet (production)
  - App SG: allow traffic only from ALB SG
  - DB SG: allow 5432 only from app SG

- **Private connectivity where possible**
  - VPC endpoints for ECR, S3, CloudWatch (this depends on budget and how sensitive the data is)

- **EKS API access**
  - Private endpoint for production

- **Frontend edge security**
  - Use CloudFront in front of the SPA origin
  - Enable AWS WAF for common web threats when needed
  - Use TLS everywhere with ACM-managed certificates

---

## 3. Compute platform

### Managed Kubernetes with EKS

EKS provides a managed control plane and integrates well with:
- IAM
- VPC networking
- AWS Load Balancer Controller
- Karpenter

### Node strategy

We recommend separating system and application capacity:

1. **Small managed node group for system pods**
   - On-demand
   - Runs core `kube-system` components (CNI, CoreDNS, kube-proxy, etc.)
   - Keeps the cluster stable even when Spot capacity changes

2. **Karpenter for application nodes**
   - Handles autoscaling and right-sizing
   - Supports both architectures:
     - **x86 (amd64)**
     - **Graviton (arm64)**
   - Use **Spot in dev** and a mix of **Spot + On-Demand in production**.
     If we have fully critical workloads in production, we can use only **On-Demand**.

### Scaling approach

- **Karpenter** scales nodes based on real pod demands
- **HPA** scales pods based on CPU/memory
- **Cluster-wide limits** prevent runaway costs

### Frontend delivery (SPA)

For the React frontend, I would prefer to host the built static files in **S3** and serve them through **CloudFront**.
This keeps the frontend simpler and cheaper than running it as pods in EKS, especially early in the product.

Benefits of CloudFront for the SPA:
- Global CDN with low latency for users in different regions
- Caching reduces load on the backend and lowers cost
- Built-in DDoS protection (Shield Standard)
- Easy TLS setup with ACM certificates
- Works well with AWS WAF for extra security
- Clear separation of concerns: frontend at the edge, API inside the VPC
- Simple rollbacks by switching to a previous build in S3

In production, the CloudFront origin can be a private S3 bucket with Origin Access Control (OAC).
For React routing, we would configure SPA fallback so that unknown paths serve `index.html`.

### Containerization and delivery

Image build approach:
- Use multi-stage Docker builds
- Run as non-root when possible

Registry:
- Store images in **Amazon ECR**
- Enable basic image scanning
- Use lifecycle policies to delete old dev/test images

CI/CD:
- GitHub Actions (or GitLab CI)
- Build/push image to ECR
- Update Helm chart or Kustomize manifest
- Deploy with **ArgoCD** (GitOps)
- Use ArgoCD ApplicationSet

This keeps releases simple and auditable.

---

## 4. Database

### Recommended PostgreSQL service

I recommend **Amazon Aurora PostgreSQL**.

Why:
- Good performance for growth
- Built-in high availability
- Storage auto-scaling
- Easier operations than self-managed Postgres

If cost is the top concern early on, starting with standard RDS PostgreSQL is also acceptable.
Aurora can be adopted later.

For stronger security and simpler access management, we would also enable **IAM database authentication** for application services. This reduces long-lived password usage and lets us control database access using AWS IAM roles and short-lived tokens.

### Backups and HA

- Automated backups with 7–30 day retention
- Point-in-time recovery
- Multi-AZ deployment for production

### Disaster recovery

When traffic and data grow:
- Add cross-region read replica
- Define RPO/RTO targets
- Test restore procedures quarterly

---

## 5. High-level architecture diagram

```mermaid
flowchart TB
  U[Users] --> DNS[Route 53]
  DNS --> CF[CloudFront]

  CF --> S3[S3 SPA Bucket]
  CF --> ALB[Public ALB]

  subgraph VPC[VPC - 3 AZs]
    subgraph Public[Public Subnets]
      ALB
      NAT[NAT Gateways]
    end

    subgraph Private[Private Subnets]
      EKS[EKS Cluster]
      KP[Karpenter]
      APP[Flask API Pods]
    end

    subgraph DB[Database Subnets]
      AUR[Aurora PostgreSQL]
    end

    ALB --> APP
    APP --> AUR
  end

  CI[CI/CD Pipeline] --> ECR[ECR]
  ECR --> EKS
  CI --> S3
  Git[Git Repo] --> Argo[ArgoCD]
  Argo --> EKS
```

---

## 6. Notes for early-stage cost control

- Use smaller instance sizes in dev
- Prefer Spot for non-critical workloads
- Set Karpenter limits
- Use aggressive ECR cleanup policies
- Use budget alerts and cost anomaly detection

---

## 7. Summary

This design gives Innovate Inc. a clean starting point:
- Simple account structure with a clear growth path
- Strong network isolation
- EKS with modern autoscaling
- Support for Graviton and Spot
- CloudFront + S3 for a fast and low-maintenance SPA
- Managed PostgreSQL with solid backup options

It is easy to scale this design as the company grows without re-architecting the whole platform.
