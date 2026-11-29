# The 3 services that have an ECR repository
locals {
  services = ["shopflow", "inventory-service", "notification-service"]
}

# One ECR repository per service (for_each = make one for each name in the list)
resource "aws_ecr_repository" "app" {
  for_each = toset(local.services)

  name                 = each.key
  image_tag_mutability = "MUTABLE"   # we reuse the "latest" tag

  image_scanning_configuration {
    scan_on_push = true              # scan every new image for vulnerabilities
  }
}

# Adopt the repositories that already exist (one-time; safe to keep)
import {
  for_each = toset(local.services)
  to       = aws_ecr_repository.app[each.key]
  id       = each.key
}