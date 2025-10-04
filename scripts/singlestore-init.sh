#!/bin/bash
set -e

# Update system
yum update -y

# Install required packages
yum install -y wget tar

# Download and install SingleStore
cd /tmp
wget https://release.memsql.com/production/rpm/x86_64/singlestoredb-toolbox-1.15.9.rpm
yum install -y singlestoredb-toolbox-1.15.9.rpm

# Initialize SingleStore cluster
singlestoredb-toolbox-config set license="${license_key}"

# Install SingleStore DB
wget https://release.memsql.com/production/rpm/x86_64/singlestoredb-8.5.7-a9cda87a6e.x86_64.rpm
yum install -y singlestoredb-8.5.7-a9cda87a6e.x86_64.rpm

# Deploy SingleStore cluster
singlestoredb-deploy cluster-in-a-box \
  --license "${license_key}" \
  --root-password "" \
  --version 8.5.7

# Wait for cluster to start
sleep 30

# Create target database
singlestore -u root -e "CREATE DATABASE IF NOT EXISTS targetdb;"

# Enable pipelines for Kafka ingestion
singlestore -u root -D targetdb -e "SET GLOBAL pipelines_enable = ON;"

# Create a sample pipeline configuration script
cat > /opt/singlestore-pipeline.sql <<'EOF'
-- Example: Create a pipeline from Kafka
-- Adjust topic and columns based on your schema

CREATE PIPELINE kafka_pipeline AS
LOAD DATA KAFKA 'KAFKA_BOOTSTRAP_SERVERS/mysql-server.sourcedb.table_name'
INTO TABLE target_table
FIELDS TERMINATED BY ','
LINES TERMINATED BY '\n';

-- Start the pipeline
START PIPELINE kafka_pipeline;
EOF

echo "SingleStore installation completed"

# Install and configure SingleStore Studio
mkdir -p /opt/studio
cd /opt/studio
wget https://release.memsql.com/production/studio/singlestore-studio-4.0.14.tar.gz
tar -xzf singlestore-studio-4.0.14.tar.gz

# Create systemd service for Studio
cat > /etc/systemd/system/singlestore-studio.service <<'STUDIOEOF'
[Unit]
Description=SingleStore Studio
After=network.target

[Service]
Type=simple
User=root
WorkingDirectory=/opt/studio
ExecStart=/opt/studio/singlestore-studio
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
STUDIOEOF

systemctl daemon-reload
systemctl start singlestore-studio
systemctl enable singlestore-studio

echo "SingleStore Studio started on port 8080"
