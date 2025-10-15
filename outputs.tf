output "alb_dns_name" {
  description = "DNS name of the public ALB"
  value       = aws_lb.public_alb.dns_name
}

output "s3_bucket_name" {
  description = "S3 bucket name"
  value       = aws_s3_bucket.docs.id
}

output "db_endpoint" {
  description = "RDS endpoint"
  value       = aws_db_instance.mysql.address
  sensitive   = true
}
