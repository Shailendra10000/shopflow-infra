# The secret "box" only. The VALUES are never in Terraform.
resource "aws_secretsmanager_secret" "app" {
  name        = "shopflow/prod/app"
  description = "ShopFlow DB password and JWT secret"

  lifecycle { prevent_destroy = true }   # deleting it would break the app's login to the DB
}

import {
  to = aws_secretsmanager_secret.app
  id = "arn:aws:secretsmanager:us-east-2:944870884752:secret:shopflow/prod/app-CCoPux"
}

# Kafka SASL/SCRAM passwords, one per service account.
# Keys inside the secret: svc-shopflow, svc-notification, svc-keda
resource "aws_secretsmanager_secret" "kafka" {
  name        = "shopflow/prod/kafka"
  description = "Kafka SASL/SCRAM passwords for svc-shopflow, svc-notification, svc-keda"

  lifecycle { prevent_destroy = true }   # deleting it would lock every app out of Kafka
}