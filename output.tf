output "webapp_ecr_repository_uri" {
  description = "URI of the ECR repository for the webapp"
  value       = aws_ecr_repository.webapp_repo.repository_url
}

output "mysql_ecr_repository_uri" {
  description = "URI of the ECR repository for MySQL"
  value       = aws_ecr_repository.mysql_repo.repository_url
}

output "ec2_public_ip" {
  description = "Public IP address of the EC2 instance"
  value       = aws_instance.app_server.public_ip
}

output "ec2_instance_id" {
  description = "ID of the EC2 instance"
  value       = aws_instance.app_server.id
}

output "alb_dns_name" {
  description = "DNS name of the Application Load Balancer"
  value       = aws_lb.main_alb.dns_name
}