#!/bin/bash
set -e

# Update system
yum update -y

# Install Java 11
amazon-linux-extras install java-openjdk11 -y

# Install Docker
yum install -y docker
systemctl start docker
systemctl enable docker
usermod -a -G docker ec2-user

# Create directories
mkdir -p /opt/debezium/config
mkdir -p /opt/debezium/plugins

# Download Debezium Connect
cd /opt/debezium
wget https://repo1.maven.org/maven2/io/debezium/debezium-connector-mysql/2.5.0.Final/debezium-connector-mysql-2.5.0.Final-plugin.tar.gz
tar -xzf debezium-connector-mysql-2.5.0.Final-plugin.tar.gz -C plugins/

# Create Kafka Connect configuration
cat > /opt/debezium/config/connect-distributed.properties <<'EOF'
bootstrap.servers=${kafka_bootstrap_servers}
group.id=debezium-cluster
key.converter=org.apache.kafka.connect.json.JsonConverter
value.converter=org.apache.kafka.connect.json.JsonConverter
key.converter.schemas.enable=true
value.converter.schemas.enable=true
offset.storage.topic=debezium-offsets
offset.storage.replication.factor=2
offset.storage.partitions=25
config.storage.topic=debezium-configs
config.storage.replication.factor=2
status.storage.topic=debezium-status
status.storage.replication.factor=2
status.storage.partitions=5
offset.flush.interval.ms=10000
plugin.path=/opt/debezium/plugins
rest.port=8083
EOF

# Pull Debezium Connect image
docker pull debezium/connect:2.5

# Create systemd service
cat > /etc/systemd/system/debezium-connect.service <<EOF
[Unit]
Description=Debezium Kafka Connect
After=docker.service
Requires=docker.service

[Service]
Type=simple
ExecStart=/usr/bin/docker run --rm --name debezium-connect \
  -p 8083:8083 \
  -e BOOTSTRAP_SERVERS=${kafka_bootstrap_servers} \
  -e GROUP_ID=debezium-cluster \
  -e CONFIG_STORAGE_TOPIC=debezium-configs \
  -e OFFSET_STORAGE_TOPIC=debezium-offsets \
  -e STATUS_STORAGE_TOPIC=debezium-status \
  debezium/connect:2.5

ExecStop=/usr/bin/docker stop debezium-connect
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF

# Start service
systemctl daemon-reload
systemctl start debezium-connect
systemctl enable debezium-connect

# Create connector configuration script
cat > /opt/debezium/create-mysql-connector.sh <<'CONNEOF'
#!/bin/bash

curl -X POST \
  http://localhost:8083/connectors \
  -H 'Content-Type: application/json' \
  -d '{
  "name": "mysql-source-connector",
  "config": {
    "connector.class": "io.debezium.connector.mysql.MySqlConnector",
    "tasks.max": "1",
    "database.hostname": "${mysql_host}",
    "database.port": "${mysql_port}",
    "database.user": "${mysql_user}",
    "database.password": "${mysql_password}",
    "database.server.id": "184054",
    "database.server.name": "mysql-server",
    "database.include.list": "sourcedb",
    "table.include.list": "sourcedb.*",
    "database.history.kafka.bootstrap.servers": "${kafka_bootstrap_servers}",
    "database.history.kafka.topic": "schema-changes.sourcedb",
    "include.schema.changes": "true",
    "snapshot.mode": "initial",
    "snapshot.locking.mode": "minimal"
  }
}'
CONNEOF

chmod +x /opt/debezium/create-mysql-connector.sh

# Create SingleStore sink connector script
cat > /opt/debezium/create-singlestore-sink.sh <<'SINKEOF'
#!/bin/bash

curl -X POST \
  http://localhost:8083/connectors \
  -H 'Content-Type: application/json' \
  -d '{
  "name": "singlestore-sink-connector",
  "config": {
    "connector.class": "com.singlestore.kafka.SingleStoreSinkConnector",
    "tasks.max": "1",
    "topics.regex": "mysql-server.sourcedb.*",
    "connection.url": "jdbc:mysql://${singlestore_host}:3306",
    "connection.user": "root",
    "connection.password": "",
    "connection.database": "targetdb",
    "auto.create": "true",
    "insert.mode": "INSERT",
    "key.converter": "org.apache.kafka.connect.json.JsonConverter",
    "value.converter": "org.apache.kafka.connect.json.JsonConverter"
  }
}'
SINKEOF

chmod +x /opt/debezium/create-singlestore-sink.sh

echo "Debezium Connect installation completed"
