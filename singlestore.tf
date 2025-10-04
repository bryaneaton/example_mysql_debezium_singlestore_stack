# SingleStore Cluster
resource "aws_security_group" "singlestore" {
  name        = "${var.project_name}-singlestore-sg"
  description = "Security group for SingleStore"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.debezium.id]
    description     = "MySQL protocol from Debezium"
  }

  ingress {
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    cidr_blocks = var.allowed_cidr_blocks
    description = "MySQL protocol external"
  }

  ingress {
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = var.allowed_cidr_blocks
    description = "SingleStore Studio"
  }

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = var.allowed_cidr_blocks
    description = "SSH access"
  }

  ingress {
    from_port = 0
    to_port   = 0
    protocol  = "-1"
    self      = true
    description = "Internal cluster communication"
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-singlestore-sg"
  }
}

resource "aws_iam_role" "singlestore" {
  name = "${var.project_name}-singlestore-role"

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

resource "aws_iam_role_policy_attachment" "singlestore_ssm" {
  role       = aws_iam_role.singlestore.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "singlestore" {
  name = "${var.project_name}-singlestore-profile"
  role = aws_iam_role.singlestore.name
}

resource "aws_instance" "singlestore" {
  ami                    = data.aws_ami.amazon_linux_2.id
  instance_type          = var.singlestore_instance_type
  subnet_id              = aws_subnet.private[0].id
  vpc_security_group_ids = [aws_security_group.singlestore.id]
  iam_instance_profile   = aws_iam_instance_profile.singlestore.name

  root_block_device {
    volume_size = 100
    volume_type = "gp3"
    encrypted   = true
  }

  user_data = templatefile("${path.module}/scripts/singlestore-init.sh", {
    license_key = var.singlestore_license
  })

  tags = {
    Name = "${var.project_name}-singlestore"
  }
}
