# Cost Optimization Guide

## Current Cost: ~$675/month → Optimized: ~$60-90/month

### Quick Savings Summary (With SingleStore Cloud Free Tier)

| Component | Original | Optimized | Savings |
|-----------|----------|-----------|---------|
| RDS MySQL | db.t3.medium ($50) | db.t3.micro ($12) | $38/mo |
| Kafka MSK | 2 brokers ($150) | Self-hosted t3.medium ($30) | $120/mo |
| Debezium EC2 | t3.medium ($30) | t3.small ($15) | $15/mo |
| SingleStore EC2 | r5.2xlarge ($380) | **Cloud Free Tier ($0)** | **$380/mo** |
| NAT Gateways | 2x ($65) | 1x ($32) | $33/mo |
| **TOTAL SAVINGS** | | | **~$586/mo (87% reduction)** |

---

## Option 1: Use SingleStore Cloud Free Tier (BIGGEST SAVINGS - RECOMMENDED)

**Savings: $380/month** (eliminates EC2 instance completely)

```bash
# 1. Sign up for SingleStore Cloud free tier
# Visit: https://www.singlestore.com/cloud-trial/

# 2. Disable self-hosted SingleStore
mv singlestore.tf singlestore.tf.disabled

# 3. Use cost-optimized config
cp terraform.tfvars.cost-optimized terraform.tfvars
nano terraform.tfvars  # Set MySQL password

# 4. Deploy
./deploy.sh

# 5. Configure Debezium to connect to SingleStore Cloud
# See singlestore-cloud-setup.md for details
```

**Total Cost: ~$60-90/month** (87% reduction)

See `singlestore-cloud-setup.md` for complete setup instructions.

---

## Option 2: Replace MSK with Self-Hosted Kafka

MSK costs ~$150/month. Self-hosted Kafka on EC2 costs ~$30/month.

```bash
# 1. Comment out MSK configuration
mv kafka.tf kafka.tf.msk-backup

# 2. Use self-hosted Kafka
mv kafka-selfhosted.tf kafka-selfhosted.tf.disabled  # Keep as reference
# Or manually integrate kafka-selfhosted.tf into your config

# 3. Deploy
terraform apply
```

**Savings: ~$120/month**

**Trade-offs:**
- Manual Kafka management
- No automatic multi-AZ failover
- Need to handle backups/scaling yourself

---

## Option 3: Single NAT Gateway (Reduce High Availability)

NAT Gateways cost $32.40/month each. Using 1 instead of 2 saves ~$32/month.

```bash
# Replace main.tf with single-NAT version
mv main.tf main-dual-nat.tf.backup
mv main-single-nat.tf main.tf

terraform apply
```

**Savings: ~$32/month**

**Trade-offs:**
- Single point of failure for NAT
- If NAT gateway fails, private subnets lose internet access
- Fine for dev/test, risky for production

---

## Option 4: Use Spot Instances (50-70% savings on EC2)

Add spot instance configuration for Debezium and SingleStore:

```hcl
# In debezium.tf and singlestore.tf
resource "aws_instance" "debezium" {
  # ... existing config ...

  instance_market_options {
    market_type = "spot"
    spot_options {
      max_price          = "0.05"  # Set your max price
      spot_instance_type = "one-time"
    }
  }
}
```

**Savings: ~$250/month** (on EC2 instances)

**Trade-offs:**
- Instances can be terminated with 2-minute notice
- Need to handle graceful shutdowns
- Not suitable for critical production workloads

---

## Option 5: SingleStore Cloud Free Tier (RECOMMENDED)

**Savings: $380/month** (vs self-hosted r5.2xlarge) or **$60/month** (vs t3.xlarge)

```bash
# 1. Sign up at https://www.singlestore.com/cloud-trial/
# 2. Create free S-00 workspace (128GB storage, shared compute)
# 3. Disable self-hosted instance
mv singlestore.tf singlestore.tf.disabled

# 4. Configure Debezium to connect to cloud endpoint
# See singlestore-cloud-setup.md
```

**Benefits:**
- **$0/month** (permanent free tier)
- 128GB storage (enough for millions of rows)
- Automatic backups, HA, management
- No EC2 instance to manage

**Limits:**
- 1 free workspace per account
- Shared compute (upgrade to S-0 for $0.60/hr if needed)

**Cost: FREE** (best option for dev/test and small production)

---

## Option 6: Use RDS MySQL Free Tier

If under 750 hours/month (always running):

```hcl
variable "mysql_instance_class" {
  default = "db.t3.micro"  # Free tier eligible
}

variable "mysql_allocated_storage" {
  default = 20  # Free tier: 20GB
}
```

**Savings: ~$12/month** (first 12 months only)

---

## Option 7: Schedule On/Off Times (Dev/Test Only)

For development environments, run only during business hours:

```bash
# Create Lambda function to stop/start instances
# Run 8 hours/day, 5 days/week = ~33% of time

# Add to variables.tf
variable "enable_scheduling" {
  default = true  # Enable for dev environments
}

variable "schedule_stop_cron" {
  default = "cron(0 18 ? * MON-FRI *)"  # 6 PM weekdays
}

variable "schedule_start_cron" {
  default = "cron(0 8 ? * MON-FRI *)"   # 8 AM weekdays
}
```

**Savings: ~67% of compute costs** (~$270/month for dev)

---

## Option 8: Combine All Optimizations (Maximum Savings)

For **dev/test environments**, combine multiple strategies:

1. ✅ **SingleStore Cloud Free Tier** (eliminates biggest cost)
2. ✅ Self-hosted Kafka instead of MSK
3. ✅ Single NAT gateway
4. ✅ RDS t3.micro (free tier if eligible)
5. ✅ Schedule on/off times (8hrs/day, 5 days/week)
6. ✅ Spot instances for Debezium and Kafka

**Total Cost: ~$20-40/month** (94% reduction!)

**Breakdown:**
- MySQL RDS (free tier): $0
- Kafka (t3.small spot, 8hrs/day): ~$5/mo
- Debezium (t3.small spot, 8hrs/day): ~$5/mo
- NAT Gateway: ~$10/mo (data transfer only)
- SingleStore Cloud: $0
- **Total: ~$20-25/month**

**Suitable for:** Development, testing, proof-of-concept

---

## Recommended Configurations by Use Case

### Development/Testing
```bash
# Cost: ~$20-40/month
cp terraform.tfvars.cost-optimized terraform.tfvars
mv singlestore.tf singlestore.tf.disabled
# Use: SingleStore Cloud Free Tier, single NAT, self-hosted Kafka
# Use: t3.micro RDS (free tier), spot instances
# Schedule: 8hrs/day, 5 days/week
```

### Small Production
```bash
# Cost: ~$60-90/month
cp terraform.tfvars.cost-optimized terraform.tfvars
mv singlestore.tf singlestore.tf.disabled
# Use: SingleStore Cloud Free Tier, single NAT, self-hosted Kafka
# Use: t3.micro RDS, t3.small Debezium
# Schedule: Always on
```

### Medium Production
```bash
# Cost: ~$150-200/month
# Use: SingleStore Cloud S-0 ($0.60/hr), dual NAT, MSK
# Use: t3.medium RDS, t3.medium Debezium
# Keep: High availability, no spot instances
```

### Enterprise Production
```bash
# Cost: ~$675+/month
# Use: Original configuration (MSK, dual NAT, larger instances)
# Use: SingleStore Cloud S-1+ or self-hosted cluster
# Add: Multi-AZ RDS, auto-scaling, monitoring
```

---

## Implementation: Ultra-Cheap Dev Stack (~$20-25/month)

```bash
# 1. Sign up for SingleStore Cloud free tier
# https://www.singlestore.com/cloud-trial/

# 2. Disable self-hosted SingleStore and MSK
mv singlestore.tf singlestore.tf.disabled
mv kafka.tf kafka.tf.msk-backup

# 3. Use single NAT gateway
mv main.tf main-dual-nat.tf.backup
mv main-single-nat.tf main.tf

# 4. Create ultra-cheap config
cat > terraform.tfvars <<EOF
aws_region   = "us-east-1"
project_name = "mysql-debezium-dev"

vpc_cidr             = "10.0.0.0/16"
allowed_cidr_blocks  = ["YOUR_IP/32"]

# Free tier MySQL
mysql_instance_class     = "db.t3.micro"
mysql_allocated_storage  = 20
mysql_username           = "admin"
mysql_password           = "ChangeMe123!"

# Minimal compute
debezium_instance_type   = "t3.small"
kafka_instance_type      = "t3.small"
singlestore_license      = ""
EOF

# 5. Deploy
terraform init
terraform apply

# 6. Connect Debezium to SingleStore Cloud
# See singlestore-cloud-setup.md
```

**Total: ~$20-25/month** (with schedule) or ~$60/month (always-on)

---

## Cost Monitoring

Enable AWS Cost Explorer and set up budgets:

```bash
# Create budget alert
aws budgets create-budget \
  --account-id YOUR_ACCOUNT_ID \
  --budget file://budget.json

# budget.json:
{
  "BudgetName": "MySQL-Debezium-Stack",
  "BudgetLimit": {
    "Amount": "150",
    "Unit": "USD"
  },
  "TimeUnit": "MONTHLY",
  "BudgetType": "COST"
}
```

---

## Summary

| Strategy | Effort | Savings | Risk |
|----------|--------|---------|------|
| **SingleStore Cloud Free** | **Low** | **$380/mo** | **None** |
| Self-hosted Kafka | Medium | $120/mo | Medium |
| Single NAT | Low | $32/mo | Low-Medium |
| Spot instances | Medium | $250/mo | High |
| Scheduling | Medium | $270/mo | None (dev) |
| **Combined** | Medium | **~$650/mo** | **Varies** |

**Recommendation:**
- **Dev/Test:** SingleStore Cloud Free + cost-optimized config = **~$60-90/month**
- **Production:** SingleStore Cloud Free + MSK = **~$200/month**
