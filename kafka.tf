# Self-hosted Kafka on EC2 (instead of MSK)
# To use: comment out kafka.tf and uncomment this file
# COST SAVINGS: ~$150/month (MSK) → ~$30/month (EC2)

resource "aws_security_group" "kafka" {
  name        = "${var.project_name}-kafka-sg"
  description = "Security group for Kafka cluster"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port       = 9092
    to_port         = 9092
    protocol        = "tcp"
    security_groups = [aws_security_group.debezium.id]
    description     = "Kafka plaintext"
  }

  ingress {
    from_port   = 2181
    to_port     = 2181
    protocol    = "tcp"
    cidr_blocks = aws_subnet.private[*].cidr_block
    description = "Zookeeper"
  }

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = var.allowed_cidr_blocks
    description = "SSH access"
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-kafka-sg"
  }
}

resource "aws_iam_role" "kafka" {
  name = "${var.project_name}-kafka-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "kafka_ssm" {
  role       = aws_iam_role.kafka.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "kafka" {
  name = "${var.project_name}-kafka-profile"
  role = aws_iam_role.kafka.name
}

resource "aws_instance" "kafka" {
  ami                    = data.aws_ami.amazon_linux_2.id
  instance_type          = var.kafka_instance_type
  subnet_id              = aws_subnet.public[0].id
  vpc_security_group_ids = [aws_security_group.kafka.id]
  iam_instance_profile   = aws_iam_instance_profile.kafka.name

  root_block_device {
    volume_size = 50
    volume_type = "gp3"
  }

  user_data = <<-EOF
              #!/bin/bash
              yum update -y
              amazon-linux-extras install java-openjdk11 -y

              # Install Kafka
              cd /opt
              wget https://archive.apache.org/dist/kafka/3.5.1/kafka_2.13-3.5.1.tgz
              tar -xzf kafka_2.13-3.5.1.tgz
              ln -s kafka_2.13-3.5.1 kafka

              # Configure Kafka
              cat > /opt/kafka/config/server.properties <<'KAFKAEOF'
              broker.id=0
              listeners=PLAINTEXT://0.0.0.0:9092
              advertised.listeners=PLAINTEXT://$(hostname -I | awk '{print $1}'):9092
              num.network.threads=3
              num.io.threads=8
              socket.send.buffer.bytes=102400
              socket.receive.buffer.bytes=102400
              socket.request.max.bytes=104857600
              log.dirs=/var/kafka-logs
              num.partitions=1
              log.retention.hours=168
              log.segment.bytes=1073741824
              zookeeper.connect=localhost:2181
              KAFKAEOF

              mkdir -p /var/kafka-logs

              # Start Zookeeper
              cat > /etc/systemd/system/zookeeper.service <<'ZOOEOF'
              [Unit]
              Description=Apache Zookeeper
              After=network.target

              [Service]
              Type=simple
              User=root
              ExecStart=/opt/kafka/bin/zookeeper-server-start.sh /opt/kafka/config/zookeeper.properties
              Restart=always

              [Install]
              WantedBy=multi-user.target
              ZOOEOF

              # Start Kafka
              cat > /etc/systemd/system/kafka.service <<'SVCEOF'
              [Unit]
              Description=Apache Kafka
              After=zookeeper.service
              Requires=zookeeper.service

              [Service]
              Type=simple
              User=root
              ExecStart=/opt/kafka/bin/kafka-server-start.sh /opt/kafka/config/server.properties
              Restart=always

              [Install]
              WantedBy=multi-user.target
              SVCEOF

              systemctl daemon-reload
              systemctl start zookeeper
              systemctl enable zookeeper
              sleep 10
              systemctl start kafka
              systemctl enable kafka
              EOF

  tags = {
    Name = "${var.project_name}-kafka"
  }
}

output "kafka_bootstrap_servers" {
  description = "Kafka bootstrap servers"
  value       = "${aws_instance.kafka.private_ip}:9092"
}

output "kafka_instance_id" {
  description = "Kafka EC2 instance ID"
  value       = aws_instance.kafka.id
}
