#!/bin/bash

# AWS Terraform Well-Architected Framework Analyzer Deployment Script
# This script automates the deployment process

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to print colored output
print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Function to check if command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Check prerequisites
check_prerequisites() {
    print_status "Checking prerequisites..."
    
    if ! command_exists terraform; then
        print_error "Terraform is not installed. Please install Terraform >= 1.0"
        exit 1
    fi
    
    if ! command_exists aws; then
        print_error "AWS CLI is not installed. Please install AWS CLI"
        exit 1
    fi
    
    # Check AWS credentials
    if ! aws sts get-caller-identity >/dev/null 2>&1; then
        print_error "AWS credentials not configured. Please run 'aws configure'"
        exit 1
    fi
    
    print_success "Prerequisites check passed"
}

# Function to setup variables file
setup_variables() {
    print_status "Setting up Terraform variables..."
    
    cd terraform
    
    if [ ! -f "terraform.tfvars" ]; then
        if [ -f "terraform.tfvars.example" ]; then
            cp terraform.tfvars.example terraform.tfvars
            print_warning "Created terraform.tfvars from example. Please review and customize the values."
            print_status "Edit terraform.tfvars with your preferred settings:"
            echo "  - aws_region: Your preferred AWS region"
            echo "  - project_name: Unique project name"
            echo "  - environment: dev, staging, or prod"
            
            read -p "Press Enter to continue after editing terraform.tfvars..."
        else
            print_error "terraform.tfvars.example not found"
            exit 1
        fi
    else
        print_success "terraform.tfvars already exists"
    fi
}

# Function to check Bedrock access
check_bedrock_access() {
    print_status "Checking AWS Bedrock access..."
    
    # Get AWS region from terraform.tfvars or use default
    AWS_REGION=$(grep -E "^aws_region" terraform.tfvars | cut -d'"' -f2 2>/dev/null || echo "us-east-1")
    
    # Try to list foundation models to check Bedrock access
    if aws bedrock list-foundation-models --region "$AWS_REGION" >/dev/null 2>&1; then
        print_success "Bedrock access confirmed"
        
        # Check if Claude 3 Sonnet is available
        if aws bedrock list-foundation-models --region "$AWS_REGION" --query 'modelSummaries[?contains(modelId, `claude-3-sonnet`)]' --output text | grep -q claude; then
            print_success "Claude 3 Sonnet model access confirmed"
        else
            print_warning "Claude 3 Sonnet model may not be available. Please check model access in AWS Console."
            print_status "Go to AWS Console → Bedrock → Model access and request access to Claude 3 Sonnet"
            read -p "Press Enter to continue after enabling model access..."
        fi
    else
        print_warning "Cannot verify Bedrock access. Please ensure:"
        echo "  1. Bedrock service is available in your region ($AWS_REGION)"
        echo "  2. Your AWS credentials have Bedrock permissions"
        echo "  3. Claude 3 Sonnet model access is enabled"
        read -p "Press Enter to continue..."
    fi
}

# Function to deploy infrastructure
deploy_infrastructure() {
    print_status "Deploying infrastructure with Terraform..."
    
    # Initialize Terraform
    print_status "Initializing Terraform..."
    terraform init
    
    # Validate configuration
    print_status "Validating Terraform configuration..."
    terraform validate
    
    # Plan deployment
    print_status "Creating deployment plan..."
    terraform plan -out=tfplan
    
    # Ask for confirmation
    echo
    print_warning "Review the deployment plan above."
    read -p "Do you want to proceed with deployment? (y/N): " -n 1 -r
    echo
    
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        # Apply the plan
        print_status "Applying Terraform configuration..."
        terraform apply tfplan
        
        # Clean up plan file
        rm -f tfplan
        
        print_success "Infrastructure deployed successfully!"
        
        # Show outputs
        echo
        print_status "Deployment outputs:"
        terraform output
        
    else
        print_status "Deployment cancelled by user"
        rm -f tfplan
        exit 0
    fi
}

# Function to create test zip file
create_test_file() {
    print_status "Creating test Terraform file..."
    
    cd ..
    
    # Create test zip with sample Terraform file
    if [ -f "docs/sample-terraform.tf" ]; then
        cd docs
        zip -q sample-infrastructure.zip sample-terraform.tf
        print_success "Created sample-infrastructure.zip for testing"
        
        # Get bucket name from Terraform output
        cd ../terraform
        BUCKET_NAME=$(terraform output -raw s3_bucket_name 2>/dev/null || echo "")
        
        if [ -n "$BUCKET_NAME" ]; then
            echo
            print_status "To test the deployment:"
            echo "  1. Upload the test file:"
            echo "     aws s3 cp ../docs/sample-infrastructure.zip s3://$BUCKET_NAME/"
            echo "  2. Monitor processing:"
            echo "     aws logs tail /aws/lambda/$(terraform output -raw lambda_function_name) --follow"
            echo "  3. Check for generated report:"
            echo "     aws s3 ls s3://$BUCKET_NAME/ --recursive"
        fi
    else
        print_warning "Sample Terraform file not found, skipping test file creation"
    fi
}

# Main deployment function
main() {
    echo "=========================================="
    echo "AWS Terraform WAF Analyzer Deployment"
    echo "=========================================="
    echo
    
    check_prerequisites
    setup_variables
    check_bedrock_access
    deploy_infrastructure
    create_test_file
    
    echo
    print_success "Deployment completed successfully!"
    echo
    print_status "Next steps:"
    echo "  1. Upload a zip file containing .tf files to the S3 bucket"
    echo "  2. Monitor the Lambda function logs for processing status"
    echo "  3. Download the generated HTML report from the S3 bucket"
    echo
    print_status "For detailed usage instructions, see README.md"
}

# Run main function
main "$@"

