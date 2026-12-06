# ---------- Firewall (Security Group) ----------
resource "aws_security_group" "shopflow" {
  name        = "shopflow-sg"
  description = "ShopFlow server firewall"   # must match exactly, or AWS replaces it
  vpc_id      = "vpc-0b9162d0df2cb4b86"

  ingress {
    description = "ShopFlow API"
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = ["73.102.173.140/32"]
  }

  ingress {
    description = "SSH from my laptop"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["73.102.173.140/32"]
  }

  # Stage E (NEW): let the load balancer reach the app on 8080
  ingress {
    description     = "From the load balancer"
    from_port       = 8080
    to_port         = 8080
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]   # trust the ALB's firewall, not an IP
  }

  # Stage F: the gateway's port. Traefik owns 80 on the node and forwards to the gateway,
  # which forwards to the app. Source is the ALB's security group and never a CIDR: opening
  # 80 to the internet would make the load balancer bypassable.
  ingress {
    description     = "HTTP (Traefik) from the load balancer"
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  lifecycle { prevent_destroy = true }
}

# ---------- The Server (EC2 Instance) ----------
resource "aws_instance" "shopflow" {
  ami                    = "ami-09cdee81def788c75"
  instance_type          = "m7i-flex.large"
  key_name               = "shopflow-key"
  subnet_id              = "subnet-07383d6df51641b8c"
  vpc_security_group_ids = [aws_security_group.shopflow.id]
  iam_instance_profile   = aws_iam_instance_profile.ec2.name

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"   # IMDSv2 only
    http_put_response_hop_limit = 2            # lets pods reach it
  }

  root_block_device {
    volume_size = 30
    volume_type = "gp3"
    encrypted   = true
  }

  tags = { Name = "shopflow" }

  lifecycle {
    prevent_destroy = true                 # SAFETY LOCK: Terraform refuses to delete this
    ignore_changes  = [ami, user_data, user_data_base64]
  }
}

# ---------- Adopt the existing ones ----------
import {
  to = aws_security_group.shopflow
  id = "sg-0d69f837a182e8c2e"
}

import {
  to = aws_instance.shopflow
  id = "i-0cdc07fe8fd52cf82"
}