# TaskApp Capstone — Cloud-Native Kubernetes Deployment

## Overview
Production-grade deployment of TaskApp (React + Flask + PostgreSQL) on AWS
using Kops for Kubernetes cluster management and Terraform for infrastructure provisioning.

## Architecture
- **Cloud:** AWS (multi-AZ, ap-southeast-1 or eu-west-1)
- **Cluster:** Kops-managed Kubernetes (3 masters + 3 workers)
- **IaC:** Terraform with remote state (S3 + DynamoDB)
- **Ingress:** NGINX Ingress Controller + cert-manager (Let's Encrypt)
- **Secrets:** Bitnami Sealed Secrets

## Repository Structure
```
taskapp-capstone/
├── terraform/          # All AWS infrastructure as code
│   ├── modules/        # Reusable modules (vpc, iam, dns, s3)
│   └── environments/   # Production environment config
├── kops/               # Kubernetes cluster specification
├── k8s/                # Kubernetes application manifests
│   ├── base/           # Base manifests (reusable)
│   └── overlays/       # Production-specific patches
├── ansible/            # Optional node configuration
├── scripts/            # Deployment and validation scripts
└── docs/               # Architecture, runbook, cost analysis
```

## Quickstart
See docs/runbook.md for full deployment instructions.

## Live URLs
- Frontend: https://taskapp.yourdomain.com
- Backend API: https://api.yourdomain.com
