cat > ~/taskapp-capstone/scripts/write-terraform.sh << 'SCRIPT'
#!/bin/bash
set -e
echo "Writing Terraform files..."

# ─── S3 MODULE ───────────────────────────────────────────────

cat > terraform/modules/s3/main.tf << 'EOF'
resource "aws_s3_bucket" "terraform_state" {
  bucket = var.terraform_state_bucket_name
  tags = {
    Name        = "terraform-state"
    Project     = "taskapp-capstone"
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

resource "aws_s3_bucket_versioning" "terraform_state" {
  bucket = aws_s3_bucket.terraform_state.id
  versioning_configuration { status = "Enabled" }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "terraform_state" {
  bucket = aws_s3_bucket.terraform_state.id
  rule {
    apply_server_side_encryption_by_default { sse_algorithm = "AES256" }
  }
}

resource "aws_s3_bucket_public_access_block" "terraform_state" {
  bucket                  = aws_s3_bucket.terraform_state.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket" "kops_state" {
  bucket = var.kops_state_bucket_name
  tags = {
    Name        = "kops-state"
    Project     = "taskapp-capstone"
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

resource "aws_s3_bucket_versioning" "kops_state" {
  bucket = aws_s3_bucket.kops_state.id
  versioning_configuration { status = "Enabled" }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "kops_state" {
  bucket = aws_s3_bucket.kops_state.id
  rule {
    apply_server_side_encryption_by_default { sse_algorithm = "AES256" }
  }
}

resource "aws_s3_bucket_public_access_block" "kops_state" {
  bucket                  = aws_s3_bucket.kops_state.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket" "etcd_backups" {
  bucket = var.etcd_backup_bucket_name
  tags = {
    Name        = "etcd-backups"
    Project     = "taskapp-capstone"
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

resource "aws_s3_bucket_versioning" "etcd_backups" {
  bucket = aws_s3_bucket.etcd_backups.id
  versioning_configuration { status = "Enabled" }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "etcd_backups" {
  bucket = aws_s3_bucket.etcd_backups.id
  rule {
    apply_server_side_encryption_by_default { sse_algorithm = "AES256" }
  }
}

resource "aws_s3_bucket_public_access_block" "etcd_backups" {
  bucket                  = aws_s3_bucket.etcd_backups.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_dynamodb_table" "terraform_locks" {
  name         = var.dynamodb_table_name
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "LockID"
  attribute {
    name = "LockID"
    type = "S"
  }
  tags = {
    Name        = "terraform-state-lock"
    Project     = "taskapp-capstone"
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}
EOF

cat > terraform/modules/s3/variables.tf << 'EOF'
variable "terraform_state_bucket_name" {
  description = "S3 bucket for Terraform remote state"
  type        = string
  validation {
    condition     = length(var.terraform_state_bucket_name) > 3
    error_message = "Bucket name must be longer than 3 characters."
  }
}
variable "kops_state_bucket_name" {
  description = "S3 bucket for Kops cluster state"
  type        = string
}
variable "etcd_backup_bucket_name" {
  description = "S3 bucket for etcd backups"
  type        = string
}
variable "dynamodb_table_name" {
  description = "DynamoDB table for Terraform state locking"
  type        = string
  default     = "taskapp-terraform-locks"
}
variable "environment" {
  description = "Environment name"
  type        = string
  default     = "production"
}
EOF

cat > terraform/modules/s3/outputs.tf << 'EOF'
output "terraform_state_bucket_name" {
  value = aws_s3_bucket.terraform_state.bucket
}
output "terraform_state_bucket_arn" {
  value = aws_s3_bucket.terraform_state.arn
}
output "kops_state_bucket_name" {
  value = aws_s3_bucket.kops_state.bucket
}
output "kops_state_bucket_arn" {
  value = aws_s3_bucket.kops_state.arn
}
output "etcd_backup_bucket_name" {
  value = aws_s3_bucket.etcd_backups.bucket
}
output "dynamodb_table_name" {
  value = aws_dynamodb_table.terraform_locks.name
}
output "dynamodb_table_arn" {
  value = aws_dynamodb_table.terraform_locks.arn
}
EOF

# ─── VPC MODULE ──────────────────────────────────────────────

cat > terraform/modules/vpc/main.tf << 'EOF'
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true
  tags = {
    Name                                        = "${var.project_name}-vpc"
    Project                                     = var.project_name
    Environment                                 = var.environment
    ManagedBy                                   = "terraform"
    "kubernetes.io/cluster/${var.cluster_name}" = "shared"
  }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
  tags = {
    Name        = "${var.project_name}-igw"
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

resource "aws_subnet" "public" {
  count                   = length(var.availability_zones)
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_cidrs[count.index]
  availability_zone       = var.availability_zones[count.index]
  map_public_ip_on_launch = true
  tags = {
    Name                                        = "${var.project_name}-public-${var.availability_zones[count.index]}"
    Project                                     = var.project_name
    Environment                                 = var.environment
    ManagedBy                                   = "terraform"
    Type                                        = "public"
    "kubernetes.io/role/elb"                    = "1"
    "kubernetes.io/cluster/${var.cluster_name}" = "shared"
  }
}

resource "aws_subnet" "private" {
  count                   = length(var.availability_zones)
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.private_subnet_cidrs[count.index]
  availability_zone       = var.availability_zones[count.index]
  map_public_ip_on_launch = false
  tags = {
    Name                                        = "${var.project_name}-private-${var.availability_zones[count.index]}"
    Project                                     = var.project_name
    Environment                                 = var.environment
    ManagedBy                                   = "terraform"
    Type                                        = "private"
    "kubernetes.io/role/internal-elb"           = "1"
    "kubernetes.io/cluster/${var.cluster_name}" = "shared"
  }
}

resource "aws_eip" "nat" {
  count      = length(var.availability_zones)
  domain     = "vpc"
  depends_on = [aws_internet_gateway.main]
  tags = {
    Name        = "${var.project_name}-nat-eip-${var.availability_zones[count.index]}"
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

resource "aws_nat_gateway" "main" {
  count         = length(var.availability_zones)
  allocation_id = aws_eip.nat[count.index].id
  subnet_id     = aws_subnet.public[count.index].id
  depends_on    = [aws_internet_gateway.main]
  tags = {
    Name        = "${var.project_name}-nat-${var.availability_zones[count.index]}"
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }
  tags = {
    Name        = "${var.project_name}-public-rt"
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

resource "aws_route_table_association" "public" {
  count          = length(var.availability_zones)
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table" "private" {
  count  = length(var.availability_zones)
  vpc_id = aws_vpc.main.id
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main[count.index].id
  }
  tags = {
    Name        = "${var.project_name}-private-rt-${var.availability_zones[count.index]}"
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

resource "aws_route_table_association" "private" {
  count          = length(var.availability_zones)
  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private[count.index].id
}
EOF

cat > terraform/modules/vpc/variables.tf << 'EOF'
variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0))
    error_message = "VPC CIDR must be a valid IPv4 CIDR block."
  }
}
variable "public_subnet_cidrs" {
  description = "CIDR blocks for public subnets"
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
}
variable "private_subnet_cidrs" {
  description = "CIDR blocks for private subnets"
  type        = list(string)
  default     = ["10.0.10.0/24", "10.0.11.0/24", "10.0.12.0/24"]
}
variable "availability_zones" {
  description = "List of availability zones"
  type        = list(string)
}
variable "project_name" {
  description = "Project name"
  type        = string
  default     = "taskapp"
}
variable "cluster_name" {
  description = "Kubernetes cluster name"
  type        = string
}
variable "environment" {
  description = "Environment name"
  type        = string
  default     = "production"
}
EOF

cat > terraform/modules/vpc/outputs.tf << 'EOF'
output "vpc_id" {
  value = aws_vpc.main.id
}
output "vpc_cidr" {
  value = aws_vpc.main.cidr_block
}
output "public_subnet_ids" {
  value = aws_subnet.public[*].id
}
output "private_subnet_ids" {
  value = aws_subnet.private[*].id
}
output "nat_gateway_ids" {
  value = aws_nat_gateway.main[*].id
}
output "internet_gateway_id" {
  value = aws_internet_gateway.main.id
}
EOF

# ─── IAM MODULE ──────────────────────────────────────────────

cat > terraform/modules/iam/main.tf << 'EOF'
resource "aws_iam_user" "kops" {
  name = "kops-${var.project_name}"
  path = "/system/"
  tags = {
    Name        = "kops-user"
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

resource "aws_iam_access_key" "kops" {
  user = aws_iam_user.kops.name
}

resource "aws_iam_user_policy_attachment" "kops_ec2" {
  user       = aws_iam_user.kops.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2FullAccess"
}
resource "aws_iam_user_policy_attachment" "kops_route53" {
  user       = aws_iam_user.kops.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonRoute53FullAccess"
}
resource "aws_iam_user_policy_attachment" "kops_s3" {
  user       = aws_iam_user.kops.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonS3FullAccess"
}
resource "aws_iam_user_policy_attachment" "kops_iam" {
  user       = aws_iam_user.kops.name
  policy_arn = "arn:aws:iam::aws:policy/IAMFullAccess"
}
resource "aws_iam_user_policy_attachment" "kops_vpc" {
  user       = aws_iam_user.kops.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonVPCFullAccess"
}
resource "aws_iam_user_policy_attachment" "kops_sqs" {
  user       = aws_iam_user.kops.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSQSFullAccess"
}
resource "aws_iam_user_policy_attachment" "kops_events" {
  user       = aws_iam_user.kops.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEventBridgeFullAccess"
}

resource "aws_iam_role" "masters" {
  name = "masters.${var.cluster_name}"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })
  tags = {
    Name        = "masters-role"
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

resource "aws_iam_role_policy_attachment" "masters_ec2" {
  role       = aws_iam_role.masters.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2FullAccess"
}
resource "aws_iam_role_policy_attachment" "masters_route53" {
  role       = aws_iam_role.masters.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonRoute53FullAccess"
}
resource "aws_iam_role_policy_attachment" "masters_s3" {
  role       = aws_iam_role.masters.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonS3FullAccess"
}
resource "aws_iam_role_policy_attachment" "masters_iam" {
  role       = aws_iam_role.masters.name
  policy_arn = "arn:aws:iam::aws:policy/IAMFullAccess"
}
resource "aws_iam_role_policy_attachment" "masters_vpc" {
  role       = aws_iam_role.masters.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonVPCFullAccess"
}

resource "aws_iam_instance_profile" "masters" {
  name = "masters.${var.cluster_name}"
  role = aws_iam_role.masters.name
}

resource "aws_iam_role" "workers" {
  name = "nodes.${var.cluster_name}"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })
  tags = {
    Name        = "workers-role"
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

resource "aws_iam_role_policy_attachment" "workers_ec2" {
  role       = aws_iam_role.workers.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ReadOnlyAccess"
}
resource "aws_iam_role_policy_attachment" "workers_ecr" {
  role       = aws_iam_role.workers.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
}
resource "aws_iam_role_policy_attachment" "workers_s3" {
  role       = aws_iam_role.workers.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonS3ReadOnlyAccess"
}

resource "aws_iam_instance_profile" "workers" {
  name = "nodes.${var.cluster_name}"
  role = aws_iam_role.workers.name
}
EOF

cat > terraform/modules/iam/variables.tf << 'EOF'
variable "project_name" {
  description = "Project name"
  type        = string
  default     = "taskapp"
}
variable "cluster_name" {
  description = "Full Kubernetes cluster name"
  type        = string
}
variable "environment" {
  description = "Environment name"
  type        = string
  default     = "production"
}
EOF

cat > terraform/modules/iam/outputs.tf << 'EOF'
output "kops_user_name" {
  value = aws_iam_user.kops.name
}
output "kops_access_key_id" {
  value = aws_iam_access_key.kops.id
}
output "kops_secret_access_key" {
  value     = aws_iam_access_key.kops.secret
  sensitive = true
}
output "masters_role_arn" {
  value = aws_iam_role.masters.arn
}
output "workers_role_arn" {
  value = aws_iam_role.workers.arn
}
output "masters_instance_profile_name" {
  value = aws_iam_instance_profile.masters.name
}
output "workers_instance_profile_name" {
  value = aws_iam_instance_profile.workers.name
}
EOF

# ─── DNS MODULE ──────────────────────────────────────────────

cat > terraform/modules/dns/main.tf << 'EOF'
resource "aws_route53_zone" "main" {
  name = var.domain_name
  tags = {
    Name        = var.domain_name
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

resource "aws_route53_zone" "cluster" {
  name = var.cluster_name
  tags = {
    Name        = "cluster-zone"
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

resource "aws_route53_record" "cluster_ns" {
  zone_id = aws_route53_zone.main.zone_id
  name    = var.cluster_name
  type    = "NS"
  ttl     = 300
  records = aws_route53_zone.cluster.name_servers
}
EOF

cat > terraform/modules/dns/variables.tf << 'EOF'
variable "domain_name" {
  description = "Your registered domain name"
  type        = string
}
variable "cluster_name" {
  description = "Subdomain for the Kubernetes cluster"
  type        = string
}
variable "project_name" {
  description = "Project name"
  type        = string
  default     = "taskapp"
}
variable "environment" {
  description = "Environment name"
  type        = string
  default     = "production"
}
EOF

cat > terraform/modules/dns/outputs.tf << 'EOF'
output "zone_id" {
  value = aws_route53_zone.main.zone_id
}
output "name_servers" {
  description = "Add these to your Namecheap DNS settings"
  value       = aws_route53_zone.main.name_servers
}
output "cluster_zone_id" {
  value = aws_route53_zone.cluster.zone_id
}
output "cluster_name_servers" {
  value = aws_route53_zone.cluster.name_servers
}
EOF

# ─── PRODUCTION ENVIRONMENT ──────────────────────────────────

cat > terraform/environments/production/main.tf << 'EOF'
terraform {
  required_version = ">= 1.0.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # Uncomment after running the bootstrap script
  # backend "s3" {
  #   bucket         = "taskapp-terraform-state-umeche01"
  #   key            = "production/terraform.tfstate"
  #   region         = "us-east-1"
  #   dynamodb_table = "taskapp-terraform-locks"
  #   encrypt        = true
  # }
}

provider "aws" {
  region = var.aws_region
  default_tags {
    tags = {
      Project     = "taskapp-capstone"
      Environment = "production"
      ManagedBy   = "terraform"
    }
  }
}

module "s3" {
  source                      = "../../modules/s3"
  terraform_state_bucket_name = var.terraform_state_bucket_name
  kops_state_bucket_name      = var.kops_state_bucket_name
  etcd_backup_bucket_name     = var.etcd_backup_bucket_name
  dynamodb_table_name         = var.dynamodb_table_name
  environment                 = var.environment
}

module "vpc" {
  source               = "../../modules/vpc"
  vpc_cidr             = var.vpc_cidr
  public_subnet_cidrs  = var.public_subnet_cidrs
  private_subnet_cidrs = var.private_subnet_cidrs
  availability_zones   = var.availability_zones
  project_name         = var.project_name
  cluster_name         = var.cluster_name
  environment          = var.environment
}

module "iam" {
  source       = "../../modules/iam"
  project_name = var.project_name
  cluster_name = var.cluster_name
  environment  = var.environment
}

module "dns" {
  source       = "../../modules/dns"
  domain_name  = var.domain_name
  cluster_name = var.cluster_name
  project_name = var.project_name
  environment  = var.environment
}
EOF

cat > terraform/environments/production/variables.tf << 'EOF'
variable "aws_region" {
  type    = string
  default = "us-east-1"
}
variable "environment" {
  type    = string
  default = "production"
}
variable "project_name" {
  type    = string
  default = "taskapp"
}
variable "cluster_name" {
  type = string
}
variable "domain_name" {
  type = string
}
variable "terraform_state_bucket_name" {
  type = string
}
variable "kops_state_bucket_name" {
  type = string
}
variable "etcd_backup_bucket_name" {
  type = string
}
variable "dynamodb_table_name" {
  type    = string
  default = "taskapp-terraform-locks"
}
variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}
variable "public_subnet_cidrs" {
  type    = list(string)
  default = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
}
variable "private_subnet_cidrs" {
  type    = list(string)
  default = ["10.0.10.0/24", "10.0.11.0/24", "10.0.12.0/24"]
}
variable "availability_zones" {
  type    = list(string)
  default = ["us-east-1a", "us-east-1b", "us-east-1c"]
}
EOF

cat > terraform/environments/production/outputs.tf << 'EOF'
output "vpc_id" {
  value = module.vpc.vpc_id
}
output "public_subnet_ids" {
  value = module.vpc.public_subnet_ids
}
output "private_subnet_ids" {
  value = module.vpc.private_subnet_ids
}
output "kops_state_bucket" {
  value = module.s3.kops_state_bucket_name
}
output "name_servers" {
  description = "Add these NS records to Namecheap"
  value       = module.dns.name_servers
}
output "kops_access_key_id" {
  value = module.iam.kops_access_key_id
}
output "kops_secret_access_key" {
  value     = module.iam.kops_secret_access_key
  sensitive = true
}
EOF

cat > terraform/environments/production/terraform.tfvars << 'EOF'
# ================================================
# YOUR PROJECT CONFIGURATION
# This file is in .gitignore — never commit it
# ================================================
aws_region   = "us-east-1"
environment  = "production"
project_name = "taskapp"

# Update these once you purchase your domain
domain_name  = "yourdomain.com"
cluster_name = "k8s.yourdomain.com"

# Your unique bucket names
terraform_state_bucket_name = "taskapp-terraform-state-umeche01"
kops_state_bucket_name      = "taskapp-kops-state-umeche01"
etcd_backup_bucket_name     = "taskapp-etcd-backups-umeche01"
dynamodb_table_name         = "taskapp-terraform-locks"

vpc_cidr             = "10.0.0.0/16"
public_subnet_cidrs  = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
private_subnet_cidrs = ["10.0.10.0/24", "10.0.11.0/24", "10.0.12.0/24"]
availability_zones   = ["us-east-1a", "us-east-1b", "us-east-1c"]
EOF

echo "All Terraform files written successfully!"
SCRIPT
