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