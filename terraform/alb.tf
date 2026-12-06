# ===== Stage A: firewall for the load balancer =====
resource "aws_security_group" "alb" {
  name        = "shopflow-alb-sg"
  description = "ShopFlow load balancer"
  vpc_id      = "vpc-0b9162d0df2cb4b86"   # plain ID (a reference here caused a dependency cycle)

  ingress {
    description = "HTTP from my laptop"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["73.102.173.140/32"]   # only my home IP
  }

  egress {                                # ALB may forward traffic out to our server
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# ===== Stage B: find the public subnets, and create the ALB =====
data "aws_subnets" "public" {
  filter {
    name   = "vpc-id"
    values = [aws_security_group.shopflow.vpc_id]
  }
}

resource "aws_lb" "shopflow" {
  name               = "shopflow-alb"
  load_balancer_type = "application"           # ALB = understands HTTP
  internal           = false                   # internet-facing
  security_groups    = [aws_security_group.alb.id]
  subnets            = data.aws_subnets.public.ids   # one copy in each AZ
}

output "alb_dns_name" {
  value = aws_lb.shopflow.dns_name             # the ALB's permanent address
}

# ===== Stage C: target group (server list) + health check =====
resource "aws_lb_target_group" "shopflow" {
  name        = "shopflow-tg"
  port        = 8080
  protocol    = "HTTP"
  vpc_id      = aws_security_group.shopflow.vpc_id
  target_type = "instance"

  health_check {
    path                = "/actuator/health"
    matcher             = "200"
    interval            = 30
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }
}

resource "aws_lb_target_group_attachment" "shopflow" {
  target_group_arn = aws_lb_target_group.shopflow.arn
  target_id        = aws_instance.shopflow.id

  # Was 8080, which reached the app directly. Now 80, so traffic arrives at Traefik and goes
  # Traefik -> Ingress -> gateway -> app.
  #
  # Changed HERE and not on the target group above. An attachment's port overrides the target
  # group's for that target, so this is a re-registration. Editing aws_lb_target_group.port
  # would force the whole target group to be replaced, which collides with its fixed name and
  # with the listener that references it.
  #
  # The health check needs no change: it has no port of its own, so it defaults to
  # "traffic-port" and follows this value to 80. There it reaches the gateway's
  # /actuator/health through Traefik, which answers 200.
  port             = 80
}

# ===== Stage D: listener (port 80 -> target group) =====
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.shopflow.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.shopflow.arn
  }
}