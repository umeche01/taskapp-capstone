#!/bin/bash

#Full Folder Structure
mkdir -p terraform/modules/vpc
mkdir -p terraform/modules/iam
mkdir -p terraform/modules/dns
mkdir -p terraform/modules/s3
mkdir -p terraform/environments/production
mkdir -p kops/instancegroups
mkdir -p k8s/base/frontend
mkdir -p k8s/base/backend
mkdir -p k8s/base/database
mkdir -p k8s/overlays/production
mkdir -p ansible/roles
mkdir -p ansible/playbooks
mkdir -p scripts
mkdir -p docs


#Placeholder Files

# Terraform root files
touch terraform/environments/production/main.tf
touch terraform/environments/production/variables.tf
touch terraform/environments/production/outputs.tf
touch terraform/environments/production/backend.tf
touch terraform/environments/production/terraform.tfvars

# Terraform modules
touch terraform/modules/vpc/main.tf
touch terraform/modules/vpc/variables.tf
touch terraform/modules/vpc/outputs.tf

touch terraform/modules/iam/main.tf
touch terraform/modules/iam/variables.tf
touch terraform/modules/iam/outputs.tf

touch terraform/modules/dns/main.tf
touch terraform/modules/dns/variables.tf
touch terraform/modules/dns/outputs.tf

touch terraform/modules/s3/main.tf
touch terraform/modules/s3/variables.tf
touch terraform/modules/s3/outputs.tf

# Kops files
touch kops/cluster.yaml
touch kops/instancegroups/masters.yaml
touch kops/instancegroups/workers.yaml

# Kubernetes base manifests
touch k8s/base/frontend/deployment.yaml
touch k8s/base/frontend/service.yaml
touch k8s/base/backend/deployment.yaml
touch k8s/base/backend/service.yaml
touch k8s/base/database/statefulset.yaml
touch k8s/base/database/service.yaml
touch k8s/base/database/pvc.yaml
touch k8s/base/kustomization.yaml

# Kubernetes production overlay
touch k8s/overlays/production/kustomization.yaml
touch k8s/overlays/production/ingress.yaml
touch k8s/overlays/production/sealed-secrets.yaml

# Scripts
touch scripts/deploy.sh
touch scripts/destroy.sh
touch scripts/validate.sh

# Docs
touch docs/architecture.md
touch docs/runbook.md
touch docs/cost-analysis.md

# Root files
touch README.md


#.gitignore Files
cat > .gitignore << 'EOF'
# Terraform
**/.terraform/
*.tfstate
*.tfstate.*
*.tfstate.backup
.terraform.lock.hcl
*.tfvars.backup
override.tf
override.tf.json
*_override.tf
*_override.tf.json

# Sensitive variable files
*.tfvars
!example.tfvars

# Kops secrets
kops/secrets/

# Kubernetes secrets (never commit plain secrets)
*-secret.yaml
*-secrets.yaml
!sealed-*.yaml
!*sealed-secret*.yaml

# AWS credentials
.aws/
credentials

# OS files
.DS_Store
*.swp
*.swo
*~

# Logs
*.log
logs/

# Editor
.vscode/
.idea/

# Ansible vault
*.vault
vault-password

# Temporary files
tmp/
temp/
EOF



#README
cat > README.md << 'EOF'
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
EOF

