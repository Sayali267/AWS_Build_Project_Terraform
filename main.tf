data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  azs = slice(data.aws_availability_zones.available.names, 0, 2)
  tags = {
    Project = var.project_name
    Owner   = "AWS-Build-Fellowship"
  }
}

# ------------------------ VPC & Subnets ------------------------
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true
  tags = merge(local.tags, { Name = "${var.project_name}-vpc" })
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id
  tags   = merge(local.tags, { Name = "${var.project_name}-igw" })
}

# Public subnets (2 AZs)
resource "aws_subnet" "public" {
  for_each = { for idx, cidr in var.public_subnet_cidrs : idx => { cidr = cidr, az = local.azs[idx] } }
  vpc_id                  = aws_vpc.main.id
  cidr_block              = each.value.cidr
  availability_zone       = each.value.az
  map_public_ip_on_launch = true
  tags = merge(local.tags, { Name = "${var.project_name}-public-${each.key}" , Tier = "public"})
}

# Private-web subnets
resource "aws_subnet" "private_web" {
  for_each = { for idx, cidr in var.private_web_subnet_cidrs : idx => { cidr = cidr, az = local.azs[idx] } }
  vpc_id            = aws_vpc.main.id
  cidr_block        = each.value.cidr
  availability_zone = each.value.az
  tags = merge(local.tags, { Name = "${var.project_name}-private-web-${each.key}", Tier = "private-web"})
}

# Private-app subnets
resource "aws_subnet" "private_app" {
  for_each = { for idx, cidr in var.private_app_subnet_cidrs : idx => { cidr = cidr, az = local.azs[idx] } }
  vpc_id            = aws_vpc.main.id
  cidr_block        = each.value.cidr
  availability_zone = each.value.az
  tags = merge(local.tags, { Name = "${var.project_name}-private-app-${each.key}", Tier = "private-app"})
}

# Route tables
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  tags   = merge(local.tags, { Name = "${var.project_name}-rt-public" })
}

resource "aws_route" "public_internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.igw.id
}

resource "aws_route_table_association" "public_assoc" {
  for_each       = aws_subnet.public
  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

# NAT per AZ (or single NAT)
resource "aws_eip" "nat" {
  for_each = var.nat_gateway_per_az ? aws_subnet.public : { "0" = element(aws_subnet.public, 0) }
  domain   = "vpc"
  tags     = merge(local.tags, { Name = "${var.project_name}-eip-nat-${each.key}" })
}

resource "aws_nat_gateway" "nat" {
  for_each      = var.nat_gateway_per_az ? aws_subnet.public : { "0" = element(aws_subnet.public, 0) }
  allocation_id = aws_eip.nat[each.key].id
  subnet_id     = var.nat_gateway_per_az ? aws_subnet.public[each.key].id : element(aws_subnet.public, 0).id
  tags          = merge(local.tags, { Name = "${var.project_name}-nat-${each.key}" })
  depends_on    = [aws_internet_gateway.igw]
}

# Private route tables (web)
resource "aws_route_table" "private_web" {
  for_each = aws_subnet.private_web
  vpc_id   = aws_vpc.main.id
  tags     = merge(local.tags, { Name = "${var.project_name}-rt-private-web-${each.key}" })
}

resource "aws_route" "private_web_egress" {
  for_each               = aws_route_table.private_web
  route_table_id         = each.value.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = var.nat_gateway_per_az ? aws_nat_gateway.nat[each.key].id : aws_nat_gateway.nat["0"].id
}

resource "aws_route_table_association" "private_web_assoc" {
  for_each       = aws_subnet.private_web
  subnet_id      = each.value.id
  route_table_id = aws_route_table.private_web[each.key].id
}

# Private route tables (app)
resource "aws_route_table" "private_app" {
  for_each = aws_subnet.private_app
  vpc_id   = aws_vpc.main.id
  tags     = merge(local.tags, { Name = "${var.project_name}-rt-private-app-${each.key}" })
}

resource "aws_route" "private_app_egress" {
  for_each               = aws_route_table.private_app
  route_table_id         = each.value.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = var.nat_gateway_per_az ? aws_nat_gateway.nat[each.key].id : aws_nat_gateway.nat["0"].id
}

resource "aws_route_table_association" "private_app_assoc" {
  for_each       = aws_subnet.private_app
  subnet_id      = each.value.id
  route_table_id = aws_route_table.private_app[each.key].id
}

# ------------------------ Security Groups ------------------------
resource "aws_security_group" "alb_sg" {
  name        = "${var.project_name}-alb-sg"
  description = "ALB security group"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.tags, { Name = "${var.project_name}-alb-sg" })
}

resource "aws_security_group" "web_sg" {
  name        = "${var.project_name}-web-sg"
  description = "Web tier SG"
  vpc_id      = aws_vpc.main.id

  ingress {
    description                = "HTTP from ALB"
    from_port                  = 80
    to_port                    = 80
    protocol                   = "tcp"
    security_groups            = [aws_security_group.alb_sg.id]
  }

  ingress {
    description = "SSH from admin CIDR"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.allow_ssh_cidr]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.tags, { Name = "${var.project_name}-web-sg" })
}

resource "aws_security_group" "app_sg" {
  name        = "${var.project_name}-app-sg"
  description = "App tier SG"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "Flask API from web"
    from_port       = 5000
    to_port         = 5000
    protocol        = "tcp"
    security_groups = [aws_security_group.web_sg.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.tags, { Name = "${var.project_name}-app-sg" })
}

resource "aws_security_group" "db_sg" {
  name        = "${var.project_name}-db-sg"
  description = "DB SG"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "MySQL from app"
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.app_sg.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.tags, { Name = "${var.project_name}-db-sg" })
}

# ------------------------ AMI Lookup ------------------------
data "aws_ami" "al2023" {
  owners      = ["137112412989"] # Amazon
  most_recent = true
  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }
}

# ------------------------ IAM for EC2 (S3 Read) ------------------------
resource "aws_iam_role" "ec2_role" {
  name = "${var.project_name}-ec2-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [{
      Action = "sts:AssumeRole",
      Effect = "Allow",
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })
  tags = local.tags
}

resource "aws_iam_policy" "s3_read" {
  name        = "${var.project_name}-s3-read"
  description = "Allow read access to S3 bucket"
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [{
      Action   = ["s3:GetObject","s3:ListBucket"],
      Effect   = "Allow",
      Resource = ["*"]
    }]
  })
}

resource "aws_iam_role_policy_attachment" "s3_attach" {
  role       = aws_iam_role.ec2_role.name
  policy_arn = aws_iam_policy.s3_read.arn
}

resource "aws_iam_instance_profile" "ec2_profile" {
  name = "${var.project_name}-ec2-profile"
  role = aws_iam_role.ec2_role.name
}

# ------------------------ Launch Templates & ASGs ------------------------
locals {
  web_user_data = base64encode(<<EOF
#!/bin/bash
set -eux
dnf update -y
dnf install -y nginx
echo "<h1>${var.project_name}: NGINX up via Terraform (web tier)</h1>" > /usr/share/nginx/html/index.html
systemctl enable nginx
systemctl start nginx
EOF
  )

  app_user_data = base64encode(<<EOF
#!/bin/bash
set -eux
dnf update -y
dnf install -y python3
pip3 install flask
cat <<'PY' > /opt/app.py
from flask import Flask
app = Flask(__name__)
@app.get("/")
def root():
    return {"service":"${var.project_name}-app","status":"ok"}
if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)
PY
nohup python3 /opt/app.py &
EOF
  )
}

resource "aws_launch_template" "web_lt" {
  name_prefix   = "${var.project_name}-web-"
  image_id      = data.aws_ami.al2023.id
  instance_type = var.instance_type_web
  iam_instance_profile {
    name = aws_iam_instance_profile.ec2_profile.name
  }
  vpc_security_group_ids = [aws_security_group.web_sg.id]
  user_data              = local.web_user_data
  tag_specifications {
    resource_type = "instance"
    tags = merge(local.tags, { Role = "web" })
  }
  tags = merge(local.tags, { Name = "${var.project_name}-web-lt" })
}

resource "aws_launch_template" "app_lt" {
  name_prefix   = "${var.project_name}-app-"
  image_id      = data.aws_ami.al2023.id
  instance_type = var.instance_type_app
  iam_instance_profile {
    name = aws_iam_instance_profile.ec2_profile.name
  }
  vpc_security_group_ids = [aws_security_group.app_sg.id]
  user_data              = local.app_user_data
  tag_specifications {
    resource_type = "instance"
    tags = merge(local.tags, { Role = "app" })
  }
  tags = merge(local.tags, { Name = "${var.project_name}-app-lt" })
}

# ------------------------ ALB ------------------------
resource "aws_lb" "public_alb" {
  name               = "${var.project_name}-alb"
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb_sg.id]
  subnets            = values(aws_subnet.public)[*].id
  tags               = merge(local.tags, { Name = "${var.project_name}-alb" })
}

resource "aws_lb_target_group" "web_tg" {
  name     = "${var.project_name}-web-tg"
  port     = 80
  protocol = "HTTP"
  vpc_id   = aws_vpc.main.id
  health_check {
    path                = "/"
    healthy_threshold   = 3
    unhealthy_threshold = 3
    timeout             = 5
    interval            = 30
    matcher             = "200-399"
  }
  tags = local.tags
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.public_alb.arn
  port              = 80
  protocol          = "HTTP"
  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.web_tg.arn
  }
}

# Web ASG attaches to web target group
resource "aws_autoscaling_group" "web_asg" {
  name                      = "${var.project_name}-web-asg"
  min_size                  = var.min_size_web
  max_size                  = var.max_size_web
  desired_capacity          = var.min_size_web
  vpc_zone_identifier       = values(aws_subnet.private_web)[*].id
  health_check_type         = "EC2"
  health_check_grace_period = 90

  launch_template {
    id      = aws_launch_template.web_lt.id
    version = "$Latest"
  }

  target_group_arns = [aws_lb_target_group.web_tg.arn]
  tag {
    key                 = "Name"
    value               = "${var.project_name}-web"
    propagate_at_launch = true
  }
  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_autoscaling_group" "app_asg" {
  name                      = "${var.project_name}-app-asg"
  min_size                  = var.min_size_app
  max_size                  = var.max_size_app
  desired_capacity          = var.min_size_app
  vpc_zone_identifier       = values(aws_subnet.private_app)[*].id
  health_check_type         = "EC2"
  health_check_grace_period = 90

  launch_template {
    id      = aws_launch_template.app_lt.id
    version = "$Latest"
  }

  tag {
    key                 = "Name"
    value               = "${var.project_name}-app"
    propagate_at_launch = true
  }
  lifecycle {
    create_before_destroy = true
  }
}

# ------------------------ RDS MySQL ------------------------
resource "aws_db_subnet_group" "db_subnets" {
  name       = "${var.project_name}-db-subnets"
  subnet_ids = values(aws_subnet.private_app)[*].id
  tags       = merge(local.tags, { Name = "${var.project_name}-db-subnets" })
}

resource "aws_db_instance" "mysql" {
  identifier                 = "${var.project_name}-mysql"
  engine                     = "mysql"
  engine_version             = "8.0"
  instance_class             = var.rds_instance_class
  allocated_storage          = var.rds_allocated_storage
  db_name                    = var.db_name
  username                   = var.rds_username
  password                   = var.rds_password
  db_subnet_group_name       = aws_db_subnet_group.db_subnets.name
  vpc_security_group_ids     = [aws_security_group.db_sg.id]
  multi_az                   = false
  storage_encrypted          = true
  backup_retention_period    = 7
  skip_final_snapshot        = true
  deletion_protection        = false
  publicly_accessible        = false
  apply_immediately          = true
  tags                       = merge(local.tags, { Name = "${var.project_name}-mysql" })
}

# ------------------------ S3 with Lifecycle ------------------------
resource "random_id" "suffix" {
  byte_length = 3
}

resource "aws_s3_bucket" "docs" {
  bucket = "${var.project_name}-docs-${random_id.suffix.hex}"
  tags   = merge(local.tags, { Name = "${var.project_name}-docs" })
}

resource "aws_s3_bucket_versioning" "docs" {
  bucket = aws_s3_bucket.docs.id
  versioning_configuration { status = "Enabled" }
}

resource "aws_s3_bucket_lifecycle_configuration" "docs" {
  bucket = aws_s3_bucket.docs.id
  rule {
    id     = "archive-and-expire"
    status = "Enabled"
    filter { prefix = "" }
    transition {
      days          = 90
      storage_class = "GLACIER"
    }
    expiration {
      days = 1825 # ~5 years
    }
  }
}

# ------------------------ Monitoring (CloudWatch + SNS) ------------------------
resource "aws_sns_topic" "alerts" {
  name = "${var.project_name}-alerts"
  tags = local.tags
}

resource "aws_sns_topic_subscription" "email" {
  count     = length(var.notification_email) > 0 ? 1 : 0
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.notification_email
}

resource "aws_cloudwatch_metric_alarm" "alb_5xx" {
  alarm_name          = "${var.project_name}-alb-5xx"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "HTTPCode_ELB_5XX_Count"
  namespace           = "AWS/ApplicationELB"
  period              = 60
  statistic           = "Sum"
  threshold           = 5
  dimensions = {
    LoadBalancer = aws_lb.public_alb.arn_suffix
  }
  alarm_actions = [aws_sns_topic.alerts.arn]
  tags          = local.tags
}

resource "aws_cloudwatch_metric_alarm" "alb_unhealthy" {
  alarm_name          = "${var.project_name}-alb-unhealthyhosts"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "UnHealthyHostCount"
  namespace           = "AWS/ApplicationELB"
  period              = 60
  statistic           = "Average"
  threshold           = 0
  dimensions = {
    TargetGroup = aws_lb_target_group.web_tg.arn_suffix
    LoadBalancer = aws_lb.public_alb.arn_suffix
  }
  alarm_actions = [aws_sns_topic.alerts.arn]
  tags          = local.tags
}
