output "vpc_id" {
  description = "VPC ID"
  value       = aws_vpc.main.id
}

output "mysql_endpoint" {
  description = "MySQL RDS endpoint"
  value       = aws_db_instance.mysql.endpoint
}

output "mysql_database" {
  description = "MySQL database name"
  value       = aws_db_instance.mysql.db_name
}

output "kafka_bootstrap_brokers" {
  description = "Kafka bootstrap brokers"
  value       = "${aws_instance.kafka.private_ip}:9092"
}

output "debezium_instance_id" {
  description = "Debezium EC2 instance ID"
  value       = aws_instance.debezium.id
}

output "debezium_public_ip" {
  description = "Debezium public IP"
  value       = aws_instance.debezium.public_ip
}

output "debezium_connect_url" {
  description = "Debezium Connect REST API URL"
  value       = "http://${aws_instance.debezium.public_ip}:8083"
}

output "deployment_instructions" {
  description = "Next steps for deployment"
  value       = <<-EOT

    Deployment completed! Next steps:

    1. Connect to Debezium instance:
       aws ssm start-session --target ${aws_instance.debezium.id}

    2. Check Debezium Connect status:
       curl ${aws_instance.debezium.public_ip}:8083

    3. Create Debezium MySQL connector:
       See scripts/create-connector.sh

    4. Monitor data flow:
       - MySQL -> Kafka

  EOT
}
