locals {
  sidekiq_on_demand_pools = {
    for pool, resources in var.sidekiq_pools : pool => resources if pool != "default"
  }
}

# Always running: processes default/batch jobs and runs the pool controller.
# Terraform owns this service's desired count.
resource "aws_ecs_service" "sidekiq_default" {
  name                   = "${var.site_prefix}-sidekiq-default"
  cluster                = aws_ecs_cluster.app.id
  task_definition        = aws_ecs_task_definition.sidekiq["default"].arn
  desired_count          = 1
  launch_type            = "FARGATE"
  enable_execute_command = true

  deployment_minimum_healthy_percent = 50
  deployment_maximum_percent         = 200

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  network_configuration {
    subnets          = local.private_subnet_ids
    security_groups  = [aws_security_group.sidekiq_tasks.id]
    assign_public_ip = var.sidekiq_assign_public_ip
  }

  depends_on = [
    aws_iam_role_policy.sidekiq_scaler,
    aws_iam_role_policy.sidekiq_scaler_app,
    aws_security_group_rule.aurora_from_sidekiq_tasks,
    aws_rds_cluster_instance.aurora,
    aws_ecs_service.fits,
    aws_efs_mount_target.uploads_primary,
    aws_efs_mount_target.uploads_secondary,
    aws_ecs_service.solr,
  ]
}

moved {
  from = aws_ecs_service.sidekiq["default"]
  to   = aws_ecs_service.sidekiq_default
}

# On demand: start at zero; the controller owns their live counts (0 or 1).
# These services stay separate because only they ignore desired-count changes.
resource "aws_ecs_service" "sidekiq" {
  for_each = local.sidekiq_on_demand_pools

  name                   = "${var.site_prefix}-sidekiq-${each.key}"
  cluster                = aws_ecs_cluster.app.id
  task_definition        = aws_ecs_task_definition.sidekiq[each.key].arn
  desired_count          = 0
  launch_type            = "FARGATE"
  enable_execute_command = true

  deployment_minimum_healthy_percent = 50
  deployment_maximum_percent         = 200

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  lifecycle {
    ignore_changes = [desired_count]
  }

  network_configuration {
    subnets          = local.private_subnet_ids
    security_groups  = [aws_security_group.sidekiq_tasks.id]
    assign_public_ip = var.sidekiq_assign_public_ip
  }

  depends_on = [
    aws_iam_role_policy.sidekiq_scaler,
    aws_iam_role_policy.sidekiq_scaler_app,
    aws_security_group_rule.aurora_from_sidekiq_tasks,
    aws_rds_cluster_instance.aurora,
    aws_ecs_service.fits,
    aws_efs_mount_target.uploads_primary,
    aws_efs_mount_target.uploads_secondary,
    aws_ecs_service.solr,
  ]
}

# Worker subscriptions and controller queue checks use the same YAML files.
locals {
  sidekiq_queue_files = {
    for pool in keys(var.sidekiq_pools) : pool => pool == "default" ? "config/sidekiq.yml" : "config/sidekiq/${pool}.yml"
  }

  sidekiq_scaler_pools = {
    for pool in keys(local.sidekiq_on_demand_pools) : pool => {
      # Construct the ARN to avoid a dependency cycle between services and task definitions.
      service = "arn:${data.aws_partition.current.partition}:ecs:${var.aws_region}:${data.aws_caller_identity.current.account_id}:service/${aws_ecs_cluster.app.name}/${var.site_prefix}-sidekiq-${pool}"
      tag     = "${var.site_prefix}-${pool}"
      queues  = [for entry in yamldecode(file("${path.module}/../${local.sidekiq_queue_files[pool]}"))[":queues"] : entry[0]]
    }
  }

  sidekiq_scaler_container_environment = [
    { name = "SIDEKIQ_SCALER_CLUSTER", value = aws_ecs_cluster.app.arn },
    { name = "SIDEKIQ_SCALER_REGION", value = var.aws_region },
    { name = "SIDEKIQ_SCALER_POOLS", value = jsonencode(local.sidekiq_scaler_pools) },
    { name = "SIDEKIQ_SCALER_KEY", value = "${var.site_prefix}:sidekiq-scaler" },
  ]
}

resource "aws_cloudwatch_log_group" "sidekiq" {
  for_each = var.sidekiq_pools

  name              = "/ecs/${var.site_prefix}/sidekiq/${each.key}"
  retention_in_days = var.sidekiq_log_retention_days

  tags = {
    Name = "${var.site_prefix}-sidekiq-${each.key}"
  }
}

# Shared task setup; only default gets the controller's IAM role and environment.
resource "aws_ecs_task_definition" "sidekiq" {
  for_each = var.sidekiq_pools

  family                   = "${var.site_prefix}-sidekiq-${each.key}"
  requires_compatibilities = ["FARGATE"]
  cpu                      = tostring(each.value.cpu)
  memory                   = tostring(each.value.memory)
  network_mode             = "awsvpc"
  execution_role_arn       = aws_iam_role.ecs_task_execution_role.arn
  task_role_arn            = each.key == "default" ? aws_iam_role.sidekiq_scaler.arn : aws_iam_role.ecs_task_role.arn

  container_definitions = jsonencode([
    {
      name        = "sidekiq-${each.key}"
      image       = trimspace(var.sidekiq_image)
      essential   = true
      stopTimeout = var.sidekiq_container_stop_timeout_seconds
      command = concat(
        [
          "bundle", "exec", "sidekiq",
          "-C", local.sidekiq_queue_files[each.key],
          "-t", tostring(var.sidekiq_shutdown_timeout_seconds)
        ],
        each.key == "default" ? [] : ["--tag", local.sidekiq_scaler_pools[each.key].tag]
      )
      environment = concat(
        local.ecs_common_container_environment,
        [{ name = "SIDEKIQ_WORKER_POOL", value = each.key }],
        each.key == "default" ? local.sidekiq_scaler_container_environment : []
      )
      secrets = local.ecs_common_container_secrets
      mountPoints = [
        local.ecs_uploads_mount_point,
        local.ecs_repository_files_mount_point
      ]
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = aws_cloudwatch_log_group.sidekiq[each.key].name
          awslogs-region        = var.aws_region
          awslogs-stream-prefix = each.key
        }
      }
    }
  ])

  volume {
    name = "uploads"

    efs_volume_configuration {
      file_system_id     = aws_efs_file_system.uploads.id
      root_directory     = "/"
      transit_encryption = "ENABLED"

      authorization_config {
        access_point_id = aws_efs_access_point.uploads.id
        iam             = "DISABLED"
      }
    }
  }

  volume {
    name = "repository-files"

    efs_volume_configuration {
      file_system_id     = aws_efs_file_system.uploads.id
      root_directory     = "/"
      transit_encryption = "ENABLED"

      authorization_config {
        access_point_id = aws_efs_access_point.repository_files.id
        iam             = "DISABLED"
      }
    }
  }
}
