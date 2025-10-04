# Dev/Test Quick Start Guide

**Total Cost: ~$20-30/month** (97% cheaper than original $675/month)

---

## What You Get

✅ **MySQL RDS** - Free tier (db.t3.micro, 20GB)
✅ **Kafka** - Self-hosted (t3.small)
✅ **Debezium** - CDC connector (t3.small)
✅ **SingleStore Cloud** - Free tier (128GB, permanent)
✅ **Full CDC pipeline** - MySQL → Debezium → Kafka → SingleStore

---

## Prerequisites

1. AWS account with credentials configured
2. Terraform installed (>= 1.0)
3. AWS CLI installed
4. SingleStore Cloud account (free)

---

## Quick Deploy (5 minutes)

### Step 1: SingleStore Cloud Setup (2 min)

```bash
# 1. Sign up (free, no credit card)
# https://www.singlestore.com/cloud-trial/

# 2. Create workspace
#    - Click "Create Workspace"
#    - Select "Free Shared Tier" (S-00)
#    - Choose region (match AWS region)
#    - Set admin password
#    - Click "Create"

# 3. Note connection details
#    Host: <workspace>.singlestore.com
#    Port: 3306
#    User: admin
#    Password: <your-password>
```

### Step 2: Deploy AWS Infrastructure (3 min)

```bash
# Run dev deployment script
./deploy-dev.sh

# Or manually:
cp terraform.tfvars.dev terraform.tfvars
nano terraform.tfvars  # Set mysql_password
./deploy-dev.sh
```

This will:
- ✅ Disable self-hosted SingleStore
- ✅ Use single NAT gateway (save $32/mo)
- ✅ Use self-hosted Kafka (save $120/mo)
- ✅ Use minimal EC2 instances
- ✅ Deploy everything

**Deployment time: ~10-15 minutes**

---

## Step 3: Configure CDC Pipeline (5 min)

Wait ~10 minutes after deployment, then:

```bash
# Connect to Debezium instance
aws ssm start-session --target $(terraform output -raw debezium_instance_id)

# Create MySQL source connector
/opt/debezium/create-mysql-connector.sh

# Verify connector
curl localhost:8083/connectors/mysql-source-connector/status

# Configure SingleStore sink connector
# Edit with your SingleStore Cloud credentials
nano /opt/debezium/create-singlestore-sink.sh

# Update these lines:
# "connection.url": "jdbc:mysql://<YOUR-WORKSPACE>.singlestore.com:3306",
# "connection.password": "<YOUR-PASSWORD>",

# Create sink connector
/opt/debezium/create-singlestore-sink.sh

# Verify
curl localhost:8083/connectors/singlestore-cloud-sink/status
```

---

## Step 4: Test the Pipeline

### Create Test Data in MySQL

```bash
# Get MySQL endpoint
MYSQL_ENDPOINT=$(terraform output -raw mysql_endpoint)

# Connect
mysql -h $MYSQL_ENDPOINT -u admin -p sourcedb

# Create table
CREATE TABLE users (
  id INT PRIMARY KEY AUTO_INCREMENT,
  name VARCHAR(100),
  email VARCHAR(100),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

# Insert data
INSERT INTO users (name, email) VALUES
  ('Alice Smith', 'alice@example.com'),
  ('Bob Jones', 'bob@example.com'),
  ('Carol White', 'carol@example.com');

# Add more data
INSERT INTO users (name, email) VALUES ('Dave Brown', 'dave@example.com');
UPDATE users SET email = 'alice.smith@example.com' WHERE id = 1;
DELETE FROM users WHERE id = 2;
```

### Verify in SingleStore Cloud

```bash
# Connect to SingleStore Cloud
mysql -h <workspace>.singlestore.com -P 3306 -u admin -p

# Check database
USE targetdb;
SHOW TABLES;

# View replicated data
SELECT * FROM users;

# You should see all changes captured!
```

---

## Monitoring

### Check Connector Status

```bash
# Debezium Connect API
DEBEZIUM_URL=$(terraform output -raw debezium_connect_url)

# List connectors
curl $DEBEZIUM_URL/connectors

# MySQL source status
curl $DEBEZIUM_URL/connectors/mysql-source-connector/status

# SingleStore sink status
curl $DEBEZIUM_URL/connectors/singlestore-cloud-sink/status
```

### View Kafka Topics

```bash
# SSH to Kafka instance
KAFKA_ID=$(terraform output -raw kafka_instance_id)
aws ssm start-session --target $KAFKA_ID

# List topics
/opt/kafka/bin/kafka-topics.sh --bootstrap-server localhost:9092 --list

# View messages
/opt/kafka/bin/kafka-console-consumer.sh \
  --bootstrap-server localhost:9092 \
  --topic mysql-server.sourcedb.users \
  --from-beginning
```

### Check Logs

```bash
# Debezium logs
aws ssm start-session --target $(terraform output -raw debezium_instance_id)
sudo journalctl -u debezium-connect -f

# Kafka logs
aws ssm start-session --target $(terraform output -raw kafka_instance_id)
sudo journalctl -u kafka -f
```

---

## Cost Breakdown

| Component | Instance | Monthly Cost |
|-----------|----------|--------------|
| MySQL RDS | db.t3.micro | **$0** (free tier, 12mo) |
| Kafka | t3.small | $15 |
| Debezium | t3.small | $15 |
| NAT Gateway | 1x | $10-15 (data transfer) |
| SingleStore | Cloud Free | **$0** |
| **TOTAL** | | **~$20-30/mo** |

**After 12 months** (MySQL free tier expires): ~$32-42/month

---

## Further Cost Reduction

### Option 1: Stop Instances When Not Using

```bash
# Stop when not in use (e.g., nights/weekends)
aws ec2 stop-instances --instance-ids \
  $(terraform output -raw kafka_instance_id) \
  $(terraform output -raw debezium_instance_id)

# Start when needed
aws ec2 start-instances --instance-ids \
  $(terraform output -raw kafka_instance_id) \
  $(terraform output -raw debezium_instance_id)
```

**Running 8hrs/day, 5 days/week: ~$10/month**

### Option 2: Use t3.micro Instead of t3.small

Edit `terraform.tfvars.dev`:
```hcl
kafka_instance_type = "t3.micro"     # $7.50/mo
debezium_instance_type = "t3.micro"  # $7.50/mo
```

**New total: ~$12-20/month**

Trade-off: Slower performance, but fine for light dev/test

---

## Cleanup

When done testing:

```bash
# Destroy all AWS resources
terraform destroy

# This will delete:
# - RDS MySQL
# - EC2 instances (Kafka, Debezium)
# - VPC, subnets, NAT gateway
# - All associated resources

# Note: SingleStore Cloud workspace will remain
# (delete manually from SingleStore Cloud portal if desired)
```

---

## Troubleshooting

### Connector Fails to Start

```bash
# Check Kafka is running
aws ssm start-session --target $(terraform output -raw kafka_instance_id)
sudo systemctl status kafka

# Check Debezium logs
aws ssm start-session --target $(terraform output -raw debezium_instance_id)
sudo journalctl -u debezium-connect -f
```

### Cannot Connect to MySQL

```bash
# Verify RDS is available
aws rds describe-db-instances \
  --db-instance-identifier mysql-debezium-dev-mysql \
  --query 'DBInstances[0].DBInstanceStatus'

# Check security group allows Debezium
terraform output mysql_endpoint
```

### SingleStore Cloud Connection Issues

```bash
# Test from Debezium instance
aws ssm start-session --target $(terraform output -raw debezium_instance_id)

mysql -h <workspace>.singlestore.com -P 3306 -u admin -p

# If fails:
# 1. Check SingleStore Cloud firewall settings
# 2. Verify credentials
# 3. Check outbound 3306 allowed in Debezium security group
```

### No Data Appearing in SingleStore

```bash
# 1. Check MySQL connector is capturing changes
curl localhost:8083/connectors/mysql-source-connector/status

# 2. Verify Kafka topics exist and have data
/opt/kafka/bin/kafka-topics.sh --bootstrap-server localhost:9092 --list
/opt/kafka/bin/kafka-console-consumer.sh \
  --bootstrap-server localhost:9092 \
  --topic mysql-server.sourcedb.users \
  --from-beginning

# 3. Check sink connector status
curl localhost:8083/connectors/singlestore-cloud-sink/status

# 4. View sink connector logs
sudo journalctl -u debezium-connect | grep -i singlestore
```

---

## Next Steps

- Read `singlestore-cloud-setup.md` for detailed SingleStore configuration
- See `COST_OPTIMIZATION.md` for more savings options
- Check `README.md` for production deployment guide

---

## Support

- AWS issues: Check CloudWatch logs
- Debezium: https://debezium.io/documentation/
- SingleStore: https://docs.singlestore.com/
- Kafka: https://kafka.apache.org/documentation/

Enjoy your ultra-cheap CDC pipeline! 🚀
