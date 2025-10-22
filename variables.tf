variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project name for resource tagging"
  type        = string
  default     = "mysql-debezium-singlestore"
}

variable "vpc_cidr" {
  description = "VPC CIDR block"
  type        = string
  default     = "10.0.0.0/16"
}

variable "mysql_instance_class" {
  description = "RDS MySQL instance class"
  type        = string
  default     = "db.t3.medium"
}

variable "mysql_allocated_storage" {
  description = "RDS MySQL allocated storage in GB"
  type        = number
  default     = 20
}

variable "mysql_username" {
  description = "MySQL master username"
  type        = string
  default     = "admin"
  sensitive   = true
}

variable "mysql_password" {
  description = "MySQL master password"
  type        = string
  sensitive   = true
}

variable "msk_kafka_version" {
  description = "Kafka version for MSK cluster"
  type        = string
  default     = "3.5.1"
}

variable "msk_instance_type" {
  description = "Instance type for MSK brokers"
  type        = string
  default     = "kafka.t3.small"
}

variable "msk_broker_nodes" {
  description = "Number of broker nodes in MSK cluster"
  type        = number
  default     = 2
}

variable "msk_volume_size" {
  description = "EBS volume size for MSK brokers (GB)"
  type        = number
  default     = 100
}

variable "debezium_instance_type" {
  description = "EC2 instance type for Debezium Connect"
  type        = string
  default     = "t3.medium"
}

variable "singlestore_instance_type" {
  description = "EC2 instance type for SingleStore"
  type        = string
  default     = "r5.2xlarge"
}

variable "singlestore_license" {
  description = "SingleStore license key"
  type        = string
  default     = ""
  sensitive   = true
}

variable "allowed_cidr_blocks" {
  description = "CIDR blocks allowed to access resources"
  type        = list(string)
  default     = ["0.0.0.0/0"]
}
