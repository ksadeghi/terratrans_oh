


# Sample Terraform file for testing the WAF Analyzer
# This file demonstrates various AWS resources that can be analyzed

terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-gov-east-1"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "test"
}

# VPC Configuration
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name        = "main-vpc-${var.environment}"
    Environment = var.environment
  }
}

# Internet Gateway
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name        = "main-igw-${var.environment}"
    Environment = var.environment
  }
}

# Public Subnet
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "${var.aws_region}a"
  map_public_ip_on_launch = true

  tags = {
    Name        = "public-subnet-${var.environment}"
    Environment = var.environment
    Type        = "Public"
  }
}

# Private Subnet
resource "aws_subnet" "private" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.2.0/24"
  availability_zone = "${var.aws_region}b"

  tags = {
    Name        = "private-subnet-${var.environment}"
    Environment = var.environment
    Type        = "Private"
  }
}

# Route Table for Public Subnet
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name        = "public-rt-${var.environment}"
    Environment = var.environment
  }
}

# Route Table Association
resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# Security Group for Web Servers
resource "aws_security_group" "web" {
  name_prefix = "web-sg-${var.environment}"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]  # This is a security concern for WAF analysis
  }

  ingress {
    description = "HTTPS"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]  # Another security concern
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name        = "web-sg-${var.environment}"
    Environment = var.environment
  }
}

# EC2 Instance (without encryption - cost optimization concern)
resource "aws_instance" "web" {
  ami           = "ami-0c55b159cbfafe1d0"  # This AMI may not exist - reliability concern
  instance_type = "t3.large"              # Potentially oversized - cost concern

  subnet_id                   = aws_subnet.public.id
  vpc_security_group_ids      = [aws_security_group.web.id]
  associate_public_ip_address = true

  # No encryption specified - security concern
  root_block_device {
    volume_type = "gp2"  # Not using gp3 - performance concern
    volume_size = 100    # Potentially oversized - cost concern
  }

  tags = {
    Name        = "web-server-${var.environment}"
    Environment = var.environment
  }
}

# S3 Bucket (with some security issues for analysis)
resource "aws_s3_bucket" "data" {
  bucket = "my-data-bucket-${var.environment}-${random_id.bucket_suffix.hex}"
}

resource "random_id" "bucket_suffix" {
  byte_length = 4
}

# Missing: S3 bucket encryption, versioning, public access block
# These omissions will be flagged by WAF analysis

# RDS Instance (with some concerns)
resource "aws_db_instance" "main" {
  identifier = "main-db-${var.environment}"

  engine         = "mysql"
  engine_version = "8.0"
  instance_class = "db.t3.micro"

  allocated_storage     = 20
  max_allocated_storage = 100

  db_name  = "maindb"
  username = "admin"
  password = "password123"  # Hardcoded password - major security issue

  vpc_security_group_ids = [aws_security_group.db.id]
  db_subnet_group_name   = aws_db_subnet_group.main.name

  backup_retention_period = 0  # No backups - reliability concern
  skip_final_snapshot     = true

  # Missing: encryption, monitoring, performance insights
  # These will be flagged in the analysis

  tags = {
    Name        = "main-db-${var.environment}"
    Environment = var.environment
  }
}

# Database Security Group
resource "aws_security_group" "db" {
  name_prefix = "db-sg-${var.environment}"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "MySQL"
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.web.id]
  }

  tags = {
    Name        = "db-sg-${var.environment}"
    Environment = var.environment
  }
}

# DB Subnet Group
resource "aws_db_subnet_group" "main" {
  name       = "main-db-subnet-group-${var.environment}"
  subnet_ids = [aws_subnet.private.id, aws_subnet.public.id]  # Should use only private subnets

  tags = {
    Name        = "main-db-subnet-group-${var.environment}"
    Environment = var.environment
  }
}

# Outputs
output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.main.id
}

output "web_instance_ip" {
  description = "Public IP of web instance"
  value       = aws_instance.web.public_ip
}

output "s3_bucket_name" {
  description = "Name of the S3 bucket"
  value       = aws_s3_bucket.data.bucket
}



