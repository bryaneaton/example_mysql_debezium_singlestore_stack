# MySQL - Debezium - SingleStore CDC Stack on AWS

This Terraform configuration deploys a complete Change Data Capture (CDC) pipeline on AWS:
- **MySQL (RDS)** - Source database with binlog enabled
- **Apache Kafka (MSK)** - Message broker for CDC events
- **Debezium** - CDC connector running on EC2
- **SingleStore** - Target database for analytics

## Architecture

```
MySQL RDS → Debezium → Kafka (MSK) → SingleStore
```

## Prerequisites

1. **AWS Account** with appropriate permissions
2. **Terraform** >= 1.0
3. **AWS CLI** configured with credentials
4. **SingleStore License** (free tier available at singlestore.com)

## Quick Start

### 1. Clone and Configure

```bash
# Copy example variables
cp terraform.tfvars.example terraform.tfvars

# Edit configuration
nano terraform.tfvars
```

Required configurations:
- `mysql_password` - Strong password for MySQL
- `singlestore_license` - Your SingleStore license key
- `allowed_cidr_blocks` - Your IP for security

### 2. Deploy

```bash
# Option A: Use deployment script
chmod +x deploy.sh
./deploy.sh

# Option B: Manual deployment
terraform init
terraform plan
terraform apply
```

Deployment takes ~15-20 minutes.

### 3. Configure CDC Pipeline

After deployment completes:

```bash
# Get Debezium Connect URL
DEBEZIUM_URL=$(terraform output -raw debezium_connect_url)

# Wait for Debezium to be ready
curl $DEBEZIUM_URL

# Connect to Debezium instance
INSTANCE_ID=$(terraform output -raw debezium_instance_id)
aws ssm start-session --target $INSTANCE_ID

# On Debezium instance, create MySQL source connector
/opt/debezium/create-mysql-connector.sh

# Verify connector is running
curl localhost:8083/connectors
curl localhost:8083/connectors/mysql-source-connector/status
```

### 4. Test the Pipeline

```bash
# Connect to MySQL RDS
MYSQL_ENDPOINT=$(terraform output -raw mysql_endpoint)

mysql -h $MYSQL_ENDPOINT -u admin -p sourcedb

# Create test table and data
CREATE TABLE test_users (
  id INT PRIMARY KEY AUTO_INCREMENT,
  name VARCHAR(100),
  email VARCHAR(100),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO test_users (name, email) VALUES
  ('John Doe', 'john@example.com'),
  ('Jane Smith', 'jane@example.com');

# Check Kafka topics
# (From Debezium instance)
kafka-console-consumer --bootstrap-server <KAFKA_BROKERS> \
  --topic mysql-server.sourcedb.test_users --from-beginning
```

### 5. Configure SingleStore

```bash
# Connect to SingleStore instance
SINGLESTORE_ID=$(terraform output -raw singlestore_instance_id)
aws ssm start-session --target $SINGLESTORE_ID

# On SingleStore instance
singlestore -u root

# Verify data replication or create pipeline
USE targetdb;
SHOW TABLES;
```

## Components

### MySQL RDS
- Engine: MySQL 8.0
- Binlog format: ROW (required for CDC)
- Automated backups enabled
- CloudWatch logging enabled

### Kafka (MSK)
- Version: 3.5.1
- 2 broker nodes across AZs
- TLS encryption in transit
- CloudWatch logging

### Debezium Connect
- Running on EC2 (t3.medium)
- Debezium 2.5 Docker image
- REST API on port 8083
- Auto-restart systemd service

### SingleStore
- Self-hosted on EC2 (r5.2xlarge)
- Studio UI on port 8080
- Optimized for analytics

## Networking

- **VPC**: 10.0.0.0/16
- **Public Subnets**: 2 AZs for NAT and Debezium
- **Private Subnets**: 2 AZs for RDS, MSK, SingleStore
- **Security Groups**: Minimal required access

## Costs

Estimated monthly costs (us-east-1):
- RDS MySQL (db.t3.medium): ~$50
- MSK (kafka.t3.small x2): ~$150
- EC2 Debezium (t3.medium): ~$30
- EC2 SingleStore (r5.2xlarge): ~$380
- NAT Gateways (x2): ~$65
- **Total: ~$675/month**

To reduce costs:
- Use smaller instance types for dev/test
- Use spot instances for EC2
- Stop instances when not in use

## Monitoring

### Check Debezium Status
```bash
curl http://<DEBEZIUM_IP>:8083/connectors
curl http://<DEBEZIUM_IP>:8083/connectors/mysql-source-connector/status
```

### View Kafka Topics
```bash
# List topics
kafka-topics --bootstrap-server <KAFKA_BROKERS> --list

# Consume messages
kafka-console-consumer --bootstrap-server <KAFKA_BROKERS> \
  --topic mysql-server.sourcedb.table_name --from-beginning
```

### SingleStore Monitoring
```bash
# Check cluster status
singlestore -u root -e "SHOW CLUSTER STATUS;"

# View pipelines
singlestore -u root -e "SHOW PIPELINES;"
```

## Troubleshooting

### Debezium Not Starting
```bash
# Check logs
sudo journalctl -u debezium-connect -f

# Verify Kafka connectivity
telnet <KAFKA_BROKER> 9092
```

### MySQL Binlog Issues
```bash
# Check binlog configuration
mysql> SHOW VARIABLES LIKE 'binlog%';
mysql> SHOW BINARY LOGS;
```

### Connector Errors
```bash
# View connector logs
curl localhost:8083/connectors/mysql-source-connector/status

# Delete and recreate
curl -X DELETE localhost:8083/connectors/mysql-source-connector
/opt/debezium/create-mysql-connector.sh
```

## Cleanup

```bash
# Destroy all resources
terraform destroy

# Confirm when prompted
```

## Security Considerations

1. **Change default passwords** in terraform.tfvars
2. **Restrict CIDR blocks** to your IP only
3. **Enable MFA** on AWS account
4. **Use Secrets Manager** for production passwords
5. **Enable VPN** for private resource access
6. **Regular security updates** on EC2 instances

## Production Recommendations

1. Use **AWS Secrets Manager** for credentials
2. Enable **Multi-AZ** for RDS
3. Increase **Kafka broker count** to 3+
4. Use **Auto Scaling Groups** for Debezium
5. Add **Application Load Balancer** for Debezium
6. Configure **CloudWatch alarms** for monitoring
7. Enable **VPC Flow Logs**
8. Use **SingleStore Cloud** instead of self-hosted
9. Implement **backup/disaster recovery** plan
10. Set up **SSL/TLS** for all connections

## References

- [Debezium Documentation](https://debezium.io/documentation/)
- [AWS MSK Documentation](https://docs.aws.amazon.com/msk/)
- [SingleStore Documentation](https://docs.singlestore.com/)
- [Terraform AWS Provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)

## License

MIT
