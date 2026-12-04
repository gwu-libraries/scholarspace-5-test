# Container startup: ECS uses the execution role, not the application's task role.

# Lets the ECS agent pull images, publish logs, and retrieve container startup secrets.
resource "aws_iam_role" "ecs_task_execution_role" {
  name = "${var.site_prefix}-ecs-task-execution-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "ecs-tasks.amazonaws.com" }
    }]
  })
}

# Grants the execution role AWS's standard ECR image-pull and CloudWatch log permissions.
resource "aws_iam_role_policy_attachment" "ecs_task_execution" {
  role       = aws_iam_role.ecs_task_execution_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

data "aws_caller_identity" "current" {}

data "aws_partition" "current" {}

locals {
  ssm_env_parameter_children_arn = "arn:aws:ssm:${var.aws_region}:${data.aws_caller_identity.current.account_id}:parameter${trimsuffix(var.ssm_env_parameter_name, "/")}/*"
}

data "aws_iam_policy_document" "ecs_task_execution_ssm" {
  statement {
    actions   = ["ssm:GetParameters", "ssm:GetParameter"]
    resources = [local.ssm_env_parameter_children_arn]
  }
}

# Allows ECS to fetch individual runtime parameters before starting containers.
resource "aws_iam_role_policy" "ecs_task_execution_ssm" {
  name   = "${var.site_prefix}-ecs-task-execution-ssm"
  role   = aws_iam_role.ecs_task_execution_role.id
  policy = data.aws_iam_policy_document.ecs_task_execution_ssm.json
}

# Running containers: application SSM/S3 access and ECS Exec channels.
resource "aws_iam_role" "ecs_task_role" {
  name = "${var.site_prefix}-ecs-task-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "ecs-tasks.amazonaws.com" }
    }]
  })
}

data "aws_iam_policy_document" "ecs_task_policy" {
  statement {
    actions   = ["ssm:GetParameters", "ssm:GetParameter"]
    resources = [local.ssm_env_parameter_children_arn]
  }

  statement {
    actions = [
      "s3:ListBucket",
      "s3:GetBucketLocation",
      "s3:ListBucketMultipartUploads",
    ]
    resources = [aws_s3_bucket.app_bucket.arn]
  }

  statement {
    actions = [
      "s3:GetObject",
      "s3:GetObjectVersion",
      "s3:PutObject",
      "s3:DeleteObject",
      "s3:DeleteObjectVersion",
      "s3:AbortMultipartUpload",
      "s3:ListMultipartUploadParts",
    ]
    resources = ["${aws_s3_bucket.app_bucket.arn}/*"]
  }

  statement {
    actions = [
      "s3:ListBucket",
      "s3:GetBucketLocation",
    ]
    resources = [aws_s3_bucket.derivative_cache_bucket.arn]
  }

  statement {
    actions = [
      "s3:GetObject",
      "s3:PutObject",
      "s3:DeleteObject",
      "s3:AbortMultipartUpload",
      "s3:ListMultipartUploadParts",
    ]
    resources = ["${aws_s3_bucket.derivative_cache_bucket.arn}/*"]
  }

  # Required for ECS Exec (rails console via aws ecs execute-command)
  statement {
    actions = [
      "ssmmessages:CreateControlChannel",
      "ssmmessages:CreateDataChannel",
      "ssmmessages:OpenControlChannel",
      "ssmmessages:OpenDataChannel",
    ]
    resources = ["*"]
  }
}

# Grants running containers access to application secrets, S3 objects, and ECS Exec channels.
resource "aws_iam_role_policy" "ecs_task_policy" {
  name   = "${var.site_prefix}-ecs-task-policy"
  role   = aws_iam_role.ecs_task_role.id
  policy = data.aws_iam_policy_document.ecs_task_policy.json
}

# Only the default Sidekiq pool gets application permissions plus ECS scaling access.
resource "aws_iam_role" "sidekiq_scaler" {
  name               = "${var.site_prefix}-sidekiq-scaler"
  assume_role_policy = aws_iam_role.ecs_task_role.assume_role_policy
}

resource "aws_iam_role_policy" "sidekiq_scaler_app" {
  name   = "${var.site_prefix}-sidekiq-app"
  role   = aws_iam_role.sidekiq_scaler.id
  policy = data.aws_iam_policy_document.ecs_task_policy.json
}

resource "aws_iam_role_policy" "sidekiq_scaler" {
  name = "${var.site_prefix}-sidekiq-scale"
  role = aws_iam_role.sidekiq_scaler.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["ecs:DescribeServices", "ecs:UpdateService"]
      Resource = [for pool in values(local.sidekiq_scaler_pools) : pool.service]
    }]
  })
}
