# Stage A: firewall for the load balancer
resource "aws_security_group" "alb" {
  name        = "shopflow-alb-sg"
  description = "ShopFlow load balancer"
  vpc_id      = aws_security_group.shopflow.vpc_id   # same VPC as our server

  ingress {
    description = "HTTP from my laptop"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["73.102.173.140/32"]               # only my home IP
  }

  egress {                                            # ALB may forward traffic out to our server
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# Stage B: find the existing public subnets in our VPC (one per AZ)
data "aws_subnets" "public" {
  filter {
    name   = "vpc-id"
    values = [aws_security_group.shopflow.vpc_id]
  }
}

# Stage B: the load balancer itself
resource "aws_lb" "shopflow" {
  name               = "shopflow-alb"
  load_balancer_type = "application"            # ALB = understands HTTP (paths, hosts, headers)
  internal           = false                    # false = internet-facing (public)
  security_groups    = [aws_security_group.alb.id]
  subnets            = data.aws_subnets.public.ids   # stands in all 3 AZs (2a, 2b, 2c)
}

output "alb_dns_name" {
  value = aws_lb.shopflow.dns_name              # the ALB's permanent address
}

# Stage C: the list of servers behind the ALB, and how to check them
resource "aws_lb_target_group" "shopflow" {
  name        = "shopflow-tg"
  port        = 8080                         # targets listen on 8080
  protocol    = "HTTP"
  vpc_id      = aws_security_group.shopflow.vpc_id
  target_type = "instance"                   # targets are EC2 instances

  health_check {
    path                = "/actuator/health" # your Spring Boot health endpoint
    matcher             = "200"              # healthy = HTTP 200
    interval            = 30                 # check every 30 s
    healthy_threshold   = 2                  # 2 passes in a row = healthy
    unhealthy_threshold = 3                  # 3 fails in a row = unhealthy
  }
}

# Stage C: put our EC2 server in the list
resource "aws_lb_target_group_attachment" "shopflow" {
  target_group_arn = aws_lb_target_group.shopflow.arn
  target_id        = aws_instance.shopflow.id   # the server from ec2.tf
  port             = 8080
}

# Stage D: listen on port 80 and forward to our target group
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.shopflow.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"                          # send it on
    target_group_arn = aws_lb_target_group.shopflow.arn   # to our server list
  }
}