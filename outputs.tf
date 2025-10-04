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
  value       = aws_msk_cluster.kafka.bootstrap_brokers
}

output "kafka_bootstrap_brokers_tls" {
  description = "Kafka bootstrap brokers TLS"
  value       = aws_msk_cluster.kafka.bootstrap_brokers_tls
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

output "singlestore_instance_id" {
  description = "SingleStore EC2 instance ID"
  value       = aws_instance.singlestore.id
}

output "singlestore_private_ip" {
  description = "SingleStore private IP"
  value       = aws_instance.singlestore.private_ip
}

output "singlestore_studio_url" {
  description = "SingleStore Studio URL (access via port forwarding)"
  value       = "http://${aws_instance.singlestore.private_ip}:8080"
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

    4. Connect to SingleStore:
       aws ssm start-session --target ${aws_instance.singlestore.id}

    5. Monitor data flow:
       - MySQL -> Kafka -> SingleStore

  EOT
}
