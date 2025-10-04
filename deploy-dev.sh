#!/bin/bash
set -e

echo "=========================================="
echo "DEV/TEST Stack Deployment"
echo "Cost-Optimized: ~$20-30/month"
echo "=========================================="
echo ""

# Check prerequisites
if ! command -v terraform &> /dev/null; then
    echo "Error: Terraform is not installed"
    exit 1
fi

if ! command -v aws &> /dev/null; then
    echo "Error: AWS CLI is not installed"
    exit 1
fi

if ! aws sts get-caller-identity &> /dev/null; then
    echo "Error: AWS credentials not configured"
    exit 1
fi

echo "✓ Prerequisites check passed"
echo ""

# Confirm SingleStore Cloud setup
echo "IMPORTANT: This setup uses SingleStore Cloud FREE tier"
echo "Before proceeding, ensure you have:"
echo "  1. Signed up at https://www.singlestore.com/cloud-trial/"
echo "  2. Created a free S-00 workspace"
echo "  3. Noted down your connection details"
echo ""
read -p "Have you completed SingleStore Cloud setup? (yes/no): " ss_ready

if [ "$ss_ready" != "yes" ]; then
    echo ""
    echo "Please complete SingleStore Cloud setup first:"
    echo "  1. Visit: https://www.singlestore.com/cloud-trial/"
    echo "  2. Create account (free, no credit card)"
    echo "  3. Create S-00 workspace"
    echo "  4. Run this script again"
    echo ""
    exit 0
fi

# Disable self-hosted SingleStore
echo ""
echo "Disabling self-hosted SingleStore (using cloud instead)..."
if [ -f singlestore.tf ]; then
    mv singlestore.tf singlestore.tf.disabled
    echo "✓ singlestore.tf disabled"
fi

# Use single NAT gateway for cost savings
echo ""
echo "Switching to single NAT gateway configuration..."
if [ -f main.tf ] && [ ! -f main-dual-nat.tf.backup ]; then
    mv main.tf main-dual-nat.tf.backup
    mv main-single-nat.tf main.tf
    echo "✓ Using single NAT gateway (saves ~$32/month)"
fi

# Replace MSK with self-hosted Kafka
echo ""
echo "Switching to self-hosted Kafka..."
if [ -f kafka.tf ] && [ ! -f kafka.tf.msk-backup ]; then
    mv kafka.tf kafka.tf.msk-backup
    mv kafka-selfhosted.tf kafka.tf
    echo "✓ Using self-hosted Kafka (saves ~$120/month)"
fi

# Setup dev config
echo ""
if [ ! -f terraform.tfvars ]; then
    echo "Creating terraform.tfvars from dev template..."
    cp terraform.tfvars.dev terraform.tfvars
    echo ""
    echo "IMPORTANT: Edit terraform.tfvars and set:"
    echo "  - mysql_password (change from default)"
    echo "  - allowed_cidr_blocks (restrict to your IP for security)"
    echo ""
    read -p "Press Enter after editing terraform.tfvars..."
fi

# Initialize Terraform
echo ""
echo "Initializing Terraform..."
terraform init

# Validate
echo ""
echo "Validating configuration..."
terraform validate

# Plan
echo ""
echo "Planning deployment..."
terraform plan -out=tfplan

# Show cost estimate
echo ""
echo "=========================================="
echo "ESTIMATED MONTHLY COST: ~$20-30"
echo "=========================================="
echo "Breakdown:"
echo "  - MySQL RDS (t3.micro):    $0 (free tier, 12mo)"
echo "  - Kafka (t3.small):        ~$15"
echo "  - Debezium (t3.small):     ~$15"
echo "  - NAT Gateway:             ~$10-15"
echo "  - SingleStore Cloud:       $0 (free tier)"
echo "=========================================="
echo ""

# Confirm
read -p "Deploy infrastructure? (yes/no): " confirm

if [ "$confirm" != "yes" ]; then
    echo "Deployment cancelled"
    exit 0
fi

# Deploy
echo ""
echo "Deploying infrastructure..."
terraform apply tfplan

# Show outputs
echo ""
echo "=========================================="
echo "Deployment Complete!"
echo "=========================================="
terraform output

echo ""
echo "=========================================="
echo "NEXT STEPS"
echo "=========================================="
echo ""
echo "1. Wait ~10 minutes for services to initialize"
echo ""
echo "2. Configure MySQL source connector:"
echo "   aws ssm start-session --target \$(terraform output -raw debezium_instance_id)"
echo "   /opt/debezium/create-mysql-connector.sh"
echo ""
echo "3. Configure SingleStore Cloud sink connector:"
echo "   - Edit /opt/debezium/create-singlestore-sink.sh"
echo "   - Add your SingleStore Cloud connection details"
echo "   - Run: /opt/debezium/create-singlestore-sink.sh"
echo ""
echo "4. Test the pipeline:"
echo "   - Connect to MySQL RDS"
echo "   - Create tables and insert data"
echo "   - Verify data appears in SingleStore Cloud"
echo ""
echo "5. View detailed setup guide:"
echo "   cat singlestore-cloud-setup.md"
echo ""
echo "=========================================="
echo "Total Monthly Cost: ~$20-30"
echo "=========================================="
