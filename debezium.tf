# Debezium Connect on ECS Fargate
data "aws_ami" "amazon_linux_2" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }
}

resource "aws_security_group" "debezium" {
  name        = "${var.project_name}-debezium-sg"
  description = "Security group for Debezium Connect"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port   = 8083
    to_port     = 8083
    protocol    = "tcp"
    cidr_blocks = var.allowed_cidr_blocks
    description = "Debezium Connect REST API"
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
    Name = "${var.project_name}-debezium-sg"
  }
}

resource "aws_iam_role" "debezium" {
  name = "${var.project_name}-debezium-role"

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

resource "aws_iam_role_policy_attachment" "debezium_ssm" {
  role       = aws_iam_role.debezium.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "debezium" {
  name = "${var.project_name}-debezium-profile"
  role = aws_iam_role.debezium.name
}

resource "aws_instance" "debezium" {
  ami                    = data.aws_ami.amazon_linux_2.id
  instance_type          = var.debezium_instance_type
  subnet_id              = aws_subnet.public[0].id
  vpc_security_group_ids = [aws_security_group.debezium.id]
  iam_instance_profile   = aws_iam_instance_profile.debezium.name

  user_data = templatefile("${path.module}/scripts/debezium-init.sh", {
    kafka_bootstrap_servers = aws_msk_cluster.kafka.bootstrap_brokers
    mysql_host             = aws_db_instance.mysql.address
    mysql_port             = aws_db_instance.mysql.port
    mysql_user             = var.mysql_username
    mysql_password         = var.mysql_password
    singlestore_host       = aws_instance.singlestore.private_ip
  })

  tags = {
    Name = "${var.project_name}-debezium"
  }

  depends_on = [
    aws_msk_cluster.kafka,
    aws_db_instance.mysql,
    aws_instance.singlestore
  ]
}
