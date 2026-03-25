cat > scripts/write-kops.sh << 'SCRIPT'
#!/bin/bash
set -e
echo "Writing Kops configuration files..."

# ─── CLUSTER DEFINITION ──────────────────────────────────────

cat > kops/cluster.yaml << 'EOF'
apiVersion: kops.k8s.io/v1alpha2
kind: Cluster
metadata:
  name: k8s.yourdomain.com
spec:
  # Kubernetes version — stable release
  kubernetesVersion: 1.28.5

  # This is where kops stores its state
  configBase: s3://taskapp-kops-state-umeche01/k8s.yourdomain.com

  # Cloud provider
  cloudProvider: aws

  # The domain for your cluster's DNS
  dnsZone: k8s.yourdomain.com

  # ── NETWORKING ──────────────────────────────────────────────
  # VPC networking — kops will use the VPC terraform created
  networkCIDR: 10.0.0.0/16

  # Subnets — one public and one private per AZ
  # These CIDR blocks must match your terraform.tfvars exactly
  subnets:
  - name: us-east-1a
    type: Private
    zone: us-east-1a
    cidr: 10.0.10.0/24
  - name: us-east-1b
    type: Private
    zone: us-east-1b
    cidr: 10.0.11.0/24
  - name: us-east-1c
    type: Private
    zone: us-east-1c
    cidr: 10.0.12.0/24
  - name: utility-us-east-1a
    type: Utility
    zone: us-east-1a
    cidr: 10.0.1.0/24
  - name: utility-us-east-1b
    type: Utility
    zone: us-east-1b
    cidr: 10.0.2.0/24
  - name: utility-us-east-1c
    type: Utility
    zone: us-east-1c
    cidr: 10.0.3.0/24

  # Topology — masters and nodes in private subnets
  # bastion in public subnet for SSH access
  topology:
    masters: private
    nodes: private
    dns:
      type: Public
    bastion:
      bastionPublicName: bastion.k8s.yourdomain.com

  # ── CNI (Container Network Interface) ───────────────────────
  # Calico supports NetworkPolicy — required by the project spec
  networking:
    calico:
      crossSubnet: true

  # ── CONTROL PLANE ───────────────────────────────────────────
  # 3 masters across 3 AZs — no single point of failure
  # etcd runs on masters — 3 nodes gives us quorum
  etcdClusters:
  - name: main
    enableEtcdTLS: true
    enableTLSAuth: true
    etcdMembers:
    - instanceGroup: master-us-east-1a
      name: a
    - instanceGroup: master-us-east-1b
      name: b
    - instanceGroup: master-us-east-1c
      name: c
    # Automated etcd backups to S3 — daily minimum as required
    backups:
      backupStore: s3://taskapp-etcd-backups-umeche01/k8s.yourdomain.com/main
  - name: events
    enableEtcdTLS: true
    enableTLSAuth: true
    etcdMembers:
    - instanceGroup: master-us-east-1a
      name: a
    - instanceGroup: master-us-east-1b
      name: b
    - instanceGroup: master-us-east-1c
      name: c
    backups:
      backupStore: s3://taskapp-etcd-backups-umeche01/k8s.yourdomain.com/events

  # ── API SERVER ───────────────────────────────────────────────
  # The Kubernetes API is accessible via a load balancer
  api:
    loadBalancer:
      type: Public
      additionalSecurityGroups: []

  # ── AUTHORIZATION ────────────────────────────────────────────
  authorization:
    rbac: {}

  # ── IAM ──────────────────────────────────────────────────────
  # Use instance profiles — no hardcoded credentials
  iam:
    allowContainerRegistry: true
    legacy: false

  # ── SSH ACCESS ───────────────────────────────────────────────
  # SSH only via bastion host — never directly to nodes
  sshAccess:
  - 0.0.0.0/0

  # ── CLUSTER AUTOSCALER ───────────────────────────────────────
  # Automatically adds/removes worker nodes based on load
  clusterAutoscaler:
    enabled: true
    skipNodesWithLocalStorage: false
    skipNodesWithSystemPods: true

  # ── STORAGE ──────────────────────────────────────────────────
  # EBS CSI driver for persistent volumes (gp3 backed)
  cloudConfig:
    awsEBSCSIDriver:
      enabled: true
      version: v1.24.0

  # ── ADDONS ───────────────────────────────────────────────────
  certManager:
    enabled: true

  # ── NODE TERMINATION HANDLER ─────────────────────────────────
  # Gracefully handles spot instance interruptions
  nodeTerminationHandler:
    enabled: true

  # ── METRICS ──────────────────────────────────────────────────
  metricsServer:
    enabled: true
EOF

# ─── MASTER INSTANCE GROUPS ──────────────────────────────────

cat > kops/instancegroups/masters.yaml << 'EOF'
# Master node in AZ us-east-1a
apiVersion: kops.k8s.io/v1alpha2
kind: InstanceGroup
metadata:
  name: master-us-east-1a
  labels:
    kops.k8s.io/cluster: k8s.yourdomain.com
spec:
  role: Master
  # t3.medium is the minimum recommended for masters
  # gives 2 vCPU and 4GB RAM
  machineType: t3.medium
  minSize: 1
  maxSize: 1
  # Place in private subnet
  subnets:
  - us-east-1a
  # EBS root volume — gp3 is faster and cheaper than gp2
  rootVolume:
    size: 20
    type: gp3
    encrypted: true
  nodeLabels:
    kops.k8s.io/instancegroup: master-us-east-1a
    node-role.kubernetes.io/control-plane: ""
---
# Master node in AZ us-east-1b
apiVersion: kops.k8s.io/v1alpha2
kind: InstanceGroup
metadata:
  name: master-us-east-1b
  labels:
    kops.k8s.io/cluster: k8s.yourdomain.com
spec:
  role: Master
  machineType: t3.medium
  minSize: 1
  maxSize: 1
  subnets:
  - us-east-1b
  rootVolume:
    size: 20
    type: gp3
    encrypted: true
  nodeLabels:
    kops.k8s.io/instancegroup: master-us-east-1b
    node-role.kubernetes.io/control-plane: ""
---
# Master node in AZ us-east-1c
apiVersion: kops.k8s.io/v1alpha2
kind: InstanceGroup
metadata:
  name: master-us-east-1c
  labels:
    kops.k8s.io/cluster: k8s.yourdomain.com
spec:
  role: Master
  machineType: t3.medium
  minSize: 1
  maxSize: 1
  subnets:
  - us-east-1c
  rootVolume:
    size: 20
    type: gp3
    encrypted: true
  nodeLabels:
    kops.k8s.io/instancegroup: master-us-east-1c
    node-role.kubernetes.io/control-plane: ""
EOF

# ─── WORKER INSTANCE GROUPS ──────────────────────────────────

cat > kops/instancegroups/workers.yaml << 'EOF'
# Worker nodes — one instance group spanning all 3 AZs
# Auto-scaling from 3 to 6 nodes based on load
apiVersion: kops.k8s.io/v1alpha2
kind: InstanceGroup
metadata:
  name: nodes
  labels:
    kops.k8s.io/cluster: k8s.yourdomain.com
spec:
  role: Node
  # t3.medium gives enough room for our app pods
  machineType: t3.medium
  # Minimum 3 workers — one per AZ for high availability
  minSize: 3
  maxSize: 6
  # Spread across all 3 private subnets
  subnets:
  - us-east-1a
  - us-east-1b
  - us-east-1c
  rootVolume:
    size: 30
    type: gp3
    encrypted: true
  nodeLabels:
    kops.k8s.io/instancegroup: nodes
    node-role.kubernetes.io/node: ""
  # Spread pods evenly across AZs
  cloudLabels:
    k8s.io/cluster-autoscaler/enabled: "true"
    k8s.io/cluster-autoscaler/k8s.yourdomain.com: "owned"
---
# Bastion host — jump server in public subnet for SSH access
# This is the ONLY server with a public IP
apiVersion: kops.k8s.io/v1alpha2
kind: InstanceGroup
metadata:
  name: bastions
  labels:
    kops.k8s.io/cluster: k8s.yourdomain.com
spec:
  role: Bastion
  machineType: t3.micro
  minSize: 1
  maxSize: 1
  # Bastion lives in PUBLIC subnets
  subnets:
  - utility-us-east-1a
  - utility-us-east-1b
  - utility-us-east-1c
  nodeLabels:
    kops.k8s.io/instancegroup: bastions
EOF

echo "Kops configuration files written successfully!"
SCRIPT
