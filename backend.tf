terraform {
  # Uncomment & configure to use remote state in S3 with DynamoDB lock
  # backend "s3" {
  #   bucket         = "your-terraform-state-bucket"
  #   key            = "aws-build-fellowship/terraform.tfstate"
  #   region         = "us-east-1"
  #   dynamodb_table = "your-terraform-locks"
  #   encrypt        = true
  # }
}
