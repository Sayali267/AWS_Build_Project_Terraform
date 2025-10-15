variable "project_name" {
  description = "Project prefix used for tagging and naming."
  type        = string
  default     = "greenshield"
}

variable "aws_region" {
  description = "AWS region to deploy into."
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr" {
  description = "CIDR for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidrs" {
  description = "List of CIDRs for public subnets (two AZs)."
  type        = list(string)
  default     = ["10.0.0.0/24", "10.0.1.0/24"]
}

variable "private_web_subnet_cidrs" {
  description = "List of CIDRs for private-web subnets (two AZs)."
  type        = list(string)
  default     = ["10.0.10.0/24", "10.0.11.0/24"]
}

variable "private_app_subnet_cidrs" {
  description = "List of CIDRs for private-app subnets (two AZs)."
  type        = list(string)
  default     = ["10.0.20.0/24", "10.0.21.0/24"]
}

variable "nat_gateway_per_az" {
  description = "Create a NAT gateway in each AZ for HA (true) or a single NAT (false)."
  type        = bool
  default     = true
}

variable "allow_ssh_cidr" {
  description = "CIDR allowed to SSH into instances (set to your IP/CIDR)."
  type        = string
  default     = "0.0.0.0/32"
}

variable "instance_type_web" {
  description = "EC2 instance type for web tier."
  type        = string
  default     = "t3.micro"
}

variable "instance_type_app" {
  description = "EC2 instance type for app tier."
  type        = string
  default     = "t3.micro"
}

variable "min_size_web" {
  type    = number
  default = 1
}

variable "max_size_web" {
  type    = number
  default = 2
}

variable "min_size_app" {
  type    = number
  default = 1
}

variable "max_size_app" {
  type    = number
  default = 2
}

variable "db_name" {
  description = "Initial DB name for RDS MySQL."
  type        = string
  default     = "appdb"
}

variable "rds_username" {
  description = "Master username for RDS."
  type        = string
  sensitive   = true
  default     = "adminuser"
}

variable "rds_password" {
  description = "Master password for RDS."
  type        = string
  sensitive   = true
}

variable "rds_instance_class" {
  description = "Instance class for RDS."
  type        = string
  default     = "db.t3.micro"
}

variable "rds_allocated_storage" {
  description = "Allocated storage in GB."
  type        = number
  default     = 20
}

variable "notification_email" {
  description = "Email to subscribe to SNS for alarms (optional)."
  type        = string
  default     = ""
}
