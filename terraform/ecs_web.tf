locals {
  web_command = <<-EOT
    set -e
    bundle exec rails db:migrate
    exec ./bin/rails server -p 3000 -b 0.0.0.0
  EOT
}

resource "aws_cloudwatch_log_group" "web" {
  name              = "/ecs/${var.site_prefix}/web"
  retention_in_days = var.web_log_retention_days

  tags = {
    Name = "${var.site_prefix}-web"
  }
}

# Accepts Rails traffic from the shared ALB and permits required internal and external connections.
resource "aws_security_group" "web_tasks" {
  name        = "${var.site_prefix}-web-tasks"
  description = "Ingress from ALB and egress for Rails web ECS tasks"
  vpc_id      = local.vpc_id

  ingress {
    description     = "Allow ALB to reach Rails web tasks"
    from_port       = 3000
    to_port         = 3000
    protocol        = "tcp"
    security_groups = data.aws_lb.existing.security_groups
  }

  egress {
    description = "Allow HTTPS to AWS APIs and external integrations"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Allow HTTP to external integrations"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Allow PostgreSQL to Aurora within the VPC"
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = [local.vpc_cidr]
  }

  egress {
    description = "Allow TLS Redis to ElastiCache within the VPC"
    from_port   = 6379
    to_port     = 6379
    protocol    = "tcp"
    cidr_blocks = [local.vpc_cidr]
  }

  egress {
    description = "Allow FITS within the VPC"
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = [local.vpc_cidr]
  }

  egress {
    description = "Allow Solr to its service within the VPC"
    from_port   = 8983
    to_port     = 8983
    protocol    = "tcp"
    cidr_blocks = [local.vpc_cidr]
  }

  egress {
    description = "Allow NFS mounts to EFS within the VPC"
    from_port   = 2049
    to_port     = 2049
    protocol    = "tcp"
    cidr_blocks = [local.vpc_cidr]
  }

  tags = {
    Name = "${var.site_prefix}-web-tasks"
  }
}

# Defines the Rails container, startup migrations, secrets, logging, and shared storage mounts.
resource "aws_ecs_task_definition" "web" {
  family                   = "${var.site_prefix}-web"
  requires_compatibilities = ["FARGATE"]
  cpu                      = tostring(var.web_task_cpu)
  memory                   = tostring(var.web_task_memory)
  network_mode             = "awsvpc"
  execution_role_arn       = aws_iam_role.ecs_task_execution_role.arn
  task_role_arn            = aws_iam_role.ecs_task_role.arn

  container_definitions = jsonencode([
    {
      name      = "web"
      image     = var.web_image
      essential = true
      command = [
        "sh",
        "-lc",
        local.web_command
      ]
      environment = local.ecs_common_container_environment
      secrets     = local.ecs_common_container_secrets
      portMappings = [
        {
          containerPort = 3000
          hostPort      = 3000
          protocol      = "tcp"
        }
      ]
      mountPoints = [
        local.ecs_uploads_mount_point,
        local.ecs_repository_files_mount_point
      ]
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = aws_cloudwatch_log_group.web.name
          awslogs-region        = var.aws_region
          awslogs-stream-prefix = "web"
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

# Keeps Rails tasks running in private subnets and registers them with the ALB target group.
resource "aws_ecs_service" "web" {
  name                               = "${var.site_prefix}-web"
  cluster                            = aws_ecs_cluster.app.id
  task_definition                    = aws_ecs_task_definition.web.arn
  desired_count                      = var.web_desired_count
  launch_type                        = "FARGATE"
  enable_execute_command             = true
  deployment_minimum_healthy_percent = 50
  deployment_maximum_percent         = 200
  health_check_grace_period_seconds  = 120

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  network_configuration {
    subnets          = local.private_subnet_ids
    security_groups  = [aws_security_group.web_tasks.id]
    assign_public_ip = var.web_assign_public_ip
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.scholarspace.arn
    container_name   = "web"
    container_port   = 3000
  }

  depends_on = [
    aws_lb_listener_rule.scholarspace,
    aws_security_group_rule.aurora_from_web_tasks,
    aws_rds_cluster_instance.aurora,
    aws_ecs_service.fits,
    aws_efs_mount_target.uploads_primary,
    aws_efs_mount_target.uploads_secondary,
    aws_ecs_service.solr,
  ]

  lifecycle {
    # AWS Application Auto Scaling owns the live count after service creation.
    ignore_changes = [desired_count]
  }
}

# Defines the minimum and maximum Rails task counts for autoscaling.
resource "aws_appautoscaling_target" "web" {
  max_capacity       = var.web_max_capacity
  min_capacity       = var.web_min_capacity
  resource_id        = "service/${aws_ecs_cluster.app.name}/${aws_ecs_service.web.name}"
  scalable_dimension = "ecs:service:DesiredCount"
  service_namespace  = "ecs"
}

# Adjusts Rails task count to maintain the configured CPU utilization target.
resource "aws_appautoscaling_policy" "web_cpu" {
  name               = "${var.site_prefix}-web-cpu"
  policy_type        = "TargetTrackingScaling"
  resource_id        = aws_appautoscaling_target.web.resource_id
  scalable_dimension = aws_appautoscaling_target.web.scalable_dimension
  service_namespace  = aws_appautoscaling_target.web.service_namespace

  target_tracking_scaling_policy_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageCPUUtilization"
    }
    target_value       = var.web_target_cpu_utilization
    scale_in_cooldown  = 120
    scale_out_cooldown = 120
  }
}

# Adjusts Rails task count to maintain the configured memory utilization target.
resource "aws_appautoscaling_policy" "web_memory" {
  name               = "${var.site_prefix}-web-memory"
  policy_type        = "TargetTrackingScaling"
  resource_id        = aws_appautoscaling_target.web.resource_id
  scalable_dimension = aws_appautoscaling_target.web.scalable_dimension
  service_namespace  = aws_appautoscaling_target.web.service_namespace

  target_tracking_scaling_policy_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageMemoryUtilization"
    }
    target_value       = var.web_target_memory_utilization
    scale_in_cooldown  = 120
    scale_out_cooldown = 120
  }
}
