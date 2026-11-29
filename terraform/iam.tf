# ---------- The 3 apps and their GitHub details ----------
locals {
  account_id  = "944870884752"
  region      = "us-east-2"
  instance_id = "i-0cdc07fe8fd52cf82"
  gh_owner    = "Shailendra10000@155706663"   # GitHub owner name @ immutable owner ID

  apps = {
    "shopflow" = {
      repo    = "shopflow-backend"
      repo_id = "1409322735"
      branch  = "main"
      role    = "shopflow-github-deploy"
      policy  = "shopflow-deploy-permissions"
    }
    "inventory-service" = {
      repo    = "inventory-service"
      repo_id = "1421194278"
      branch  = "master"
      role    = "inventory-service-github-deploy"
      policy  = "inventory-service-deploy-permissions"
    }
    "notification-service" = {
      repo    = "notification-service"
      repo_id = "1469772617"
      branch  = "main"
      role    = "notification-service-github-deploy"
      policy  = "notification-service-deploy-permissions"
    }
  }
}

# ---------- 1) Trust GitHub Actions as an identity provider ----------
resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

# ---------- 2) One deploy role per app, trusted only by its repo + branch ----------
resource "aws_iam_role" "github_deploy" {
  for_each = local.apps
  name     = each.value.role

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Federated = aws_iam_openid_connect_provider.github.arn }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          "token.actions.githubusercontent.com:sub" = "repo:${local.gh_owner}/${each.value.repo}@${each.value.repo_id}:ref:refs/heads/${each.value.branch}"
        }
      }
    }]
  })
}

# ---------- 3) What each deploy role may do (least privilege) ----------
resource "aws_iam_role_policy" "github_deploy" {
  for_each = local.apps
  name     = each.value.policy
  role     = aws_iam_role.github_deploy[each.key].name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      { Effect = "Allow", Action = "ecr:GetAuthorizationToken", Resource = "*" },
      {
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability", "ecr:InitiateLayerUpload", "ecr:UploadLayerPart",
          "ecr:CompleteLayerUpload", "ecr:PutImage", "ecr:BatchGetImage", "ecr:GetDownloadUrlForLayer"
        ]
        Resource = aws_ecr_repository.app[each.key].arn      # only ITS OWN repository
      },
      {
        Effect = "Allow"
        Action = "ssm:SendCommand"
        Resource = [
          "arn:aws:ec2:${local.region}:${local.account_id}:instance/${local.instance_id}",
          "arn:aws:ssm:${local.region}::document/AWS-RunShellScript"
        ]
      },
      { Effect = "Allow", Action = ["ssm:GetCommandInvocation", "ssm:ListCommandInvocations"], Resource = "*" }
    ]
  })
}

# ---------- 4) The EC2 server's role ----------
resource "aws_iam_role" "ec2" {
  name = "shopflow-ec2-role"
  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Principal = { Service = "ec2.amazonaws.com" }, Action = "sts:AssumeRole" }]
  })
}

resource "aws_iam_role_policy_attachment" "ec2_ssm" {
  role       = aws_iam_role.ec2.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy_attachment" "ec2_ecr_read" {
  role       = aws_iam_role.ec2.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
}

resource "aws_iam_role_policy" "ec2_secrets_read" {
  name = "shopflow-secrets-read"
  role = aws_iam_role.ec2.name
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
      Resource = "arn:aws:secretsmanager:${local.region}:${local.account_id}:secret:shopflow/prod/app-*"
    }]
  })
}

resource "aws_iam_instance_profile" "ec2" {
  name = "shopflow-ec2-role"
  role = aws_iam_role.ec2.name
}

# ---------- Adopt everything that already exists ----------
import {
  to = aws_iam_openid_connect_provider.github
  id = "arn:aws:iam::944870884752:oidc-provider/token.actions.githubusercontent.com"
}
import {
  for_each = local.apps
  to       = aws_iam_role.github_deploy[each.key]
  id       = each.value.role
}
import {
  for_each = local.apps
  to       = aws_iam_role_policy.github_deploy[each.key]
  id       = "${each.value.role}:${each.value.policy}"
}
import {
  to = aws_iam_role.ec2
  id = "shopflow-ec2-role"
}
import {
  to = aws_iam_role_policy_attachment.ec2_ssm
  id = "shopflow-ec2-role/arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}
import {
  to = aws_iam_role_policy_attachment.ec2_ecr_read
  id = "shopflow-ec2-role/arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
}
import {
  to = aws_iam_role_policy.ec2_secrets_read
  id = "shopflow-ec2-role:shopflow-secrets-read"
}
import {
  to = aws_iam_instance_profile.ec2
  id = "shopflow-ec2-role"
}
