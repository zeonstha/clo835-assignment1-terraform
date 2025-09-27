terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

resource "aws_ecr_repository" "webapp_repo" {
  name                 = "${var.app_name}-app"
  image_tag_mutability = "MUTABLE"
  image_scanning_configuration {
    scan_on_push = true
  }
}

resource "aws_ecr_repository" "mysql_repo" {
  name                 = "${var.app_name}-db"
  image_tag_mutability = "MUTABLE"
  image_scanning_configuration {
    scan_on_push = true
  }
}

resource "aws_key_pair" "deployer_key" {
  key_name   = var.key_pair_name
  public_key = file("/home/ec2-user/environment/my-clo835-key.pub")
}

resource "aws_security_group" "webapp_sg" {
  name        = "${var.app_name}-sg"
  description = "Allow SSH and application web traffic"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "SSH from anywhere"
  }

  ingress {
    from_port   = 8081
    to_port     = 8083
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTP App Ports (8081-8083)"
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.app_name}-webapp-sg"
  }
}

data "aws_vpc" "default" {
  default = true
}

data "aws_subnet" "public_subnet" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
  filter {
    name   = "map-public-ip-on-launch"
    values = ["true"]
  }
  availability_zone = var.aws_region_az
}

data "aws_ami" "amazon_linux_2" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_instance" "app_server" {
  ami                    = data.aws_ami.amazon_linux_2.id
  instance_type          = "t2.micro"
  key_name               = aws_key_pair.deployer_key.key_name
  vpc_security_group_ids = [aws_security_group.webapp_sg.id]
  associate_public_ip_address = true
  subnet_id              = data.aws_subnet.public_subnet.id
  iam_instance_profile   = "LabInstanceProfile"

  user_data              = <<-EOT
#!/bin/bash
yum update -y
amazon-linux-extras install docker -y
service docker start
usermod -a -G docker ec2-user
chkconfig docker on
EOT

  tags = {
    Name = "${var.app_name} Assignment 1 Server"
  }
}

resource "aws_security_group" "alb_sg" {
  name        = "${var.app_name}-alb-sg"
  description = "Allow HTTP access to ALB"
  vpc_id      = data.aws_vpc.default.id

  ingress {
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
}

resource "aws_security_group_rule" "allow_alb_to_ec2_blue" {
  type              = "ingress"
  from_port         = 8081
  to_port           = 8081
  protocol          = "tcp"
  security_group_id = aws_security_group.webapp_sg.id
  source_security_group_id = aws_security_group.alb_sg.id
  description       = "Allow ALB to Blue App"
}

resource "aws_security_group_rule" "allow_alb_to_ec2_pink" {
  type              = "ingress"
  from_port         = 8082
  to_port           = 8082
  protocol          = "tcp"
  security_group_id = aws_security_group.webapp_sg.id
  source_security_group_id = aws_security_group.alb_sg.id
  description       = "Allow ALB to Pink App"
}

resource "aws_security_group_rule" "allow_alb_to_ec2_lime" {
  type              = "ingress"
  from_port         = 8083
  to_port           = 8083
  protocol          = "tcp"
  security_group_id = aws_security_group.webapp_sg.id
  source_security_group_id = aws_security_group.alb_sg.id
  description       = "Allow ALB to Lime App"
}

data "aws_subnets" "public_subnets_for_alb" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
  filter {
    name   = "map-public-ip-on-launch"
    values = ["true"]
  }
}

resource "aws_lb" "main_alb" {
  name               = "${var.app_name}-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb_sg.id]
  subnets            = data.aws_subnets.public_subnets_for_alb.ids

  enable_deletion_protection = false

  tags = {
    Name = "${var.app_name}-alb"
  }
}

resource "aws_lb_target_group" "blue_tg" {
  name     = "${var.app_name}-blue-tg"
  port     = 8081
  protocol = "HTTP"
  vpc_id   = data.aws_vpc.default.id
  target_type = "instance"
}

resource "aws_lb_target_group" "pink_tg" {
  name     = "${var.app_name}-pink-tg"
  port     = 8082
  protocol = "HTTP"
  vpc_id   = data.aws_vpc.default.id
  target_type = "instance"
}

resource "aws_lb_target_group" "lime_tg" {
  name     = "${var.app_name}-lime-tg"
  port     = 8083
  protocol = "HTTP"
  vpc_id   = data.aws_vpc.default.id
  target_type = "instance"
}

resource "aws_lb_target_group_attachment" "blue_attachment" {
  target_group_arn = aws_lb_target_group.blue_tg.arn
  target_id        = aws_instance.app_server.id
  port             = 8081
}

resource "aws_lb_target_group_attachment" "pink_attachment" {
  target_group_arn = aws_lb_target_group.pink_tg.arn
  target_id        = aws_instance.app_server.id
  port             = 8082
}

resource "aws_lb_target_group_attachment" "lime_attachment" {
  target_group_arn = aws_lb_target_group.lime_tg.arn
  target_id        = aws_instance.app_server.id
  port             = 8083
}

resource "aws_lb_listener" "http_listener" {
  load_balancer_arn = aws_lb.main_alb.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "fixed-response"
    fixed_response {
      content_type = "text/plain"
      message_body = "Not Found - Use /blue, /pink, or /lime"
      status_code  = "404"
    }
  }
}

resource "aws_lb_listener_rule" "blue_rule" {
  listener_arn = aws_lb_listener.http_listener.arn
  priority     = 10

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.blue_tg.arn
  }

  condition {
    path_pattern {
      values = ["/blue", "/blue/*"]
    }
  }
}

resource "aws_lb_listener_rule" "pink_rule" {
  listener_arn = aws_lb_listener.http_listener.arn
  priority     = 20

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.pink_tg.arn
  }

  condition {
    path_pattern {
      values = ["/pink", "/pink/*"]
    }
  }
}

resource "aws_lb_listener_rule" "lime_rule" {
  listener_arn = aws_lb_listener.http_listener.arn
  priority     = 30

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.lime_tg.arn
  }

  condition {
    path_pattern {
      values = ["/lime", "/lime/*"]
    }
  }
}