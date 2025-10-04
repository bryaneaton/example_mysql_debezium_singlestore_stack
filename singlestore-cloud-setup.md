# SingleStore Cloud Free Tier Setup

## Why Use SingleStore Cloud Free Tier?

- **Cost**: $0/month (vs ~$60-380/month for self-hosted EC2)
- **No management**: Automatic backups, updates, scaling
- **128GB storage**: Enough for development and small production
- **Always-on**: No need to manage EC2 instances

---

## Setup Steps

### 1. Sign Up for SingleStore Cloud

```bash
# Visit https://www.singlestore.com/cloud-trial/
# Create account (free, no credit card required for trial)
```

### 2. Create Free Workspace

1. Log into SingleStore Cloud Portal
2. Click **"Create Workspace"**
3. Select **"Free Shared Tier"** (S-00)
   - 128GB storage
   - Shared compute
   - Always available
4. Choose region (match your AWS region for lower latency)
5. Set admin password
6. Click **"Create"**

### 3. Get Connection Details

Once workspace is created:

```
Host: <workspace-name>-<region>.singlestore.com
Port: 3306
User: admin
Password: <your-password>
Database: (create below)
```

### 4. Create Target Database

```bash
# Connect via MySQL client
mysql -h <workspace-name>-<region>.singlestore.com \
      -P 3306 \
      -u admin \
      -p

# Or use SingleStore Cloud SQL Editor in the web portal
```

```sql
-- Create target database
CREATE DATABASE targetdb;

-- Enable pipelines (for Kafka integration)
SET GLOBAL pipelines_enable = ON;

-- Create sample table (or let Debezium auto-create)
USE targetdb;
CREATE TABLE test_users (
  id INT PRIMARY KEY,
  name VARCHAR(100),
  email VARCHAR(100),
  created_at TIMESTAMP
);
```

### 5. Update Terraform Configuration

**Option A: Skip SingleStore EC2 instance entirely (recommended)**

```bash
# Comment out SingleStore EC2 configuration
mv singlestore.tf singlestore.tf.disabled

# Deploy without self-hosted SingleStore
terraform apply
```

**Option B: Keep config but don't use it**

Just don't deploy the SingleStore EC2 instance, use cloud instead.

### 6. Update Debezium Sink Connector

When creating the SingleStore sink connector, use cloud connection details:

```bash
# SSH into Debezium instance
aws ssm start-session --target $(terraform output -raw debezium_instance_id)

# Create/modify sink connector script
cat > /opt/debezium/create-singlestore-sink.sh <<'EOF'
#!/bin/bash

curl -X POST \
  http://localhost:8083/connectors \
  -H 'Content-Type: application/json' \
  -d '{
  "name": "singlestore-cloud-sink",
  "config": {
    "connector.class": "com.singlestore.kafka.SingleStoreSinkConnector",
    "tasks.max": "1",
    "topics.regex": "mysql-server.sourcedb.*",
    "connection.url": "jdbc:mysql://<YOUR-WORKSPACE>.singlestore.com:3306",
    "connection.user": "admin",
    "connection.password": "<YOUR-PASSWORD>",
    "connection.database": "targetdb",
    "auto.create": "true",
    "insert.mode": "INSERT",
    "key.converter": "org.apache.kafka.connect.json.JsonConverter",
    "value.converter": "org.apache.kafka.connect.json.JsonConverter"
  }
}'
EOF

chmod +x /opt/debezium/create-singlestore-sink.sh

# Run it
/opt/debezium/create-singlestore-sink.sh
```

### 7. Verify Data Flow

```bash
# Check connector status
curl localhost:8083/connectors/singlestore-cloud-sink/status

# Connect to SingleStore Cloud
mysql -h <workspace>.singlestore.com -P 3306 -u admin -p

# Verify data
USE targetdb;
SHOW TABLES;
SELECT * FROM test_users LIMIT 10;
```

---

## Network Configuration

### Allow Debezium to Connect to SingleStore Cloud

SingleStore Cloud is accessible over the internet, so no VPC peering needed.

**Security Group Update** (if needed):

```hcl
# In debezium.tf, ensure outbound HTTPS/MySQL is allowed
resource "aws_security_group" "debezium" {
  # ... existing config ...

  egress {
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "MySQL to SingleStore Cloud"
  }

  egress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTPS"
  }
}
```

### IP Whitelist (Optional)

In SingleStore Cloud Portal:
1. Go to **Workspace Settings**
2. Click **"Firewall"**
3. Add Debezium instance public IP or NAT gateway IP
4. Or use **"Allow all IPs"** for testing (less secure)

---

## Cost Comparison

| Component | Self-Hosted | Cloud Free Tier |
|-----------|-------------|-----------------|
| **EC2 Instance** | $60-380/mo | $0 |
| **EBS Storage** | $10/mo | $0 (128GB included) |
| **Backups** | Manual | Automatic (free) |
| **Management** | Your time | Included |
| **High Availability** | Extra cost | Included |
| **Total** | **$70-390/mo** | **$0** |

---

## Free Tier Limits

- **Storage**: 128GB (enough for millions of rows)
- **Compute**: Shared (S-00)
- **Queries**: Unlimited
- **Duration**: Permanent free tier
- **Workspaces**: 1 free workspace per account

If you need more:
- **S-0**: $0.60/hour (~$432/mo) - dedicated small cluster
- **S-1**: $1.70/hour (~$1,224/mo) - production-grade

---

## Updated Cost Breakdown

### With SingleStore Cloud Free Tier:

| Component | Cost/Month |
|-----------|------------|
| RDS MySQL (db.t3.micro) | $12 |
| Kafka (self-hosted t3.medium) | $30 |
| Debezium (t3.small) | $15 |
| NAT Gateway (1x) | $32 |
| SingleStore Cloud | **$0** |
| **TOTAL** | **~$90/mo** |

**Savings: $585/month** (87% reduction from $675/month)

---

## Production Considerations

For production workloads with >128GB or heavy compute:

1. **Upgrade to S-0** ($0.60/hr = ~$432/mo)
   - Dedicated compute
   - Better performance
   - Still cheaper than self-hosted r5.2xlarge

2. **Use VPC Peering** (for better security)
   - Available on paid tiers
   - Direct private connection to your VPC

3. **Set up monitoring**
   - SingleStore Cloud has built-in monitoring
   - Set up alerts for storage/compute usage

---

## Migration Path

### From Self-Hosted to Cloud:

```sql
-- 1. Export from self-hosted
mysqldump -h <self-hosted-ip> -u root targetdb > backup.sql

-- 2. Import to cloud
mysql -h <workspace>.singlestore.com -u admin -p targetdb < backup.sql

-- 3. Update connector to point to cloud
# Update connection.url in sink connector

-- 4. Terminate self-hosted EC2 instance
terraform destroy -target=aws_instance.singlestore
```

---

## Troubleshooting

### Cannot Connect to Cloud

1. Check firewall rules in SingleStore Cloud Portal
2. Verify Debezium security group allows outbound 3306
3. Test connection manually:
   ```bash
   mysql -h <workspace>.singlestore.com -P 3306 -u admin -p
   ```

### Connector Errors

```bash
# View connector logs
curl localhost:8083/connectors/singlestore-cloud-sink/status

# Common issues:
# - Wrong password/host
# - Database doesn't exist
# - Table schema mismatch
```

### Performance Issues

- Free tier has shared compute
- Upgrade to S-0 for dedicated resources
- Optimize queries with indexes
- Use columnar storage for analytics

---

## Complete Deployment with Cloud Free Tier

```bash
# 1. Sign up for SingleStore Cloud and create free workspace

# 2. Update Terraform config
mv singlestore.tf singlestore.tf.disabled

# 3. Deploy AWS infrastructure
cp terraform.tfvars.cost-optimized terraform.tfvars
nano terraform.tfvars  # Set MySQL password
terraform init
terraform apply

# 4. Configure Debezium (wait 10 mins after deployment)
aws ssm start-session --target $(terraform output -raw debezium_instance_id)

# 5. Create MySQL source connector
/opt/debezium/create-mysql-connector.sh

# 6. Create SingleStore cloud sink connector
# (Edit with your cloud credentials first)
/opt/debezium/create-singlestore-sink.sh

# 7. Test data flow
# Insert data into MySQL, verify in SingleStore Cloud
```

**Total cost: ~$90/month** (or ~$60/month with self-hosted Kafka)
