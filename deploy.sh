#!/bin/bash
set -e

echo "=========================================="
echo "MySQL - Debezium - SingleStore Stack"
echo "AWS Deployment Script"
echo "=========================================="

# Check prerequisites
if ! command -v terraform &> /dev/null; then
    echo "Error: Terraform is not installed"
    exit 1
fi

if ! command -v aws &> /dev/null; then
    echo "Error: AWS CLI is not installed"
    exit 1
fi

# Check AWS credentials
if ! aws sts get-caller-identity &> /dev/null; then
    echo "Error: AWS credentials not configured"
    exit 1
fi

echo ""
echo "Prerequisites check passed!"
echo ""

# Create terraform.tfvars if it doesn't exist
if [ ! -f terraform.tfvars ]; then
    echo "Creating terraform.tfvars from example..."
    cp terraform.tfvars.example terraform.tfvars
    echo ""
    echo "IMPORTANT: Edit terraform.tfvars and set:"
    echo "  - mysql_password"
    echo "  - singlestore_license"
    echo "  - allowed_cidr_blocks (for security)"
    echo ""
    read -p "Press Enter after editing terraform.tfvars to continue..."
fi

# Initialize Terraform
echo "Initializing Terraform..."
terraform init

# Validate configuration
echo ""
echo "Validating Terraform configuration..."
terraform validate

# Plan deployment
echo ""
echo "Planning deployment..."
terraform plan -out=tfplan

# Confirm deployment
echo ""
read -p "Do you want to proceed with deployment? (yes/no): " confirm

if [ "$confirm" != "yes" ]; then
    echo "Deployment cancelled"
    exit 0
fi

# Apply configuration
echo ""
echo "Deploying infrastructure..."
terraform apply tfplan

# Get outputs
echo ""
echo "=========================================="
echo "Deployment Complete!"
echo "=========================================="
terraform output

echo ""
echo "Next steps:"
echo "1. Wait 5-10 minutes for all services to initialize"
echo "2. Run: terraform output debezium_connect_url"
echo "3. Configure MySQL source connector"
echo "4. Configure SingleStore sink connector"
echo "5. Test the CDC pipeline"
echo ""
