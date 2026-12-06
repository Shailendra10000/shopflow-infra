locals {
  services = ["shopflow", "inventory-service", "notification-service", "shopflow-gateway"]
}

resource "aws_ecr_repository" "app" {
  for_each             = toset(local.services)
  name                 = each.key
  image_tag_mutability = "MUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }
}