# The container root is read-only; these writable paths use per-task ephemeral volumes, not EFS.
locals {
  fits_writable_paths = {
    processing  = "/processing"
    uploads     = "/usr/local/tomcat/webapps/fits/upload"
    tmp         = "/tmp"
    fits_logs   = "/var/log/fits"
    tomcat_logs = "/usr/local/tomcat/logs"
    tomcat_temp = "/usr/local/tomcat/temp"
    tomcat_work = "/usr/local/tomcat/work"
  }
}

resource "aws_cloudwatch_log_group" "fits" {
  name              = "/ecs/${var.site_prefix}/fits"
  retention_in_days = var.fits_log_retention_days

  tags = {
    Name = "${var.site_prefix}-fits"
  }
}

# Publishes FITS task IP addresses under its private service hostname.
resource "aws_service_discovery_service" "fits" {
  name = "fits"

  dns_config {
    namespace_id = aws_service_discovery_private_dns_namespace.internal.id

    dns_records {
      ttl  = 10
      type = "A"
    }

    routing_policy = "MULTIVALUE"
  }

  health_check_custom_config {
    failure_threshold = 1
  }
}

# Allows web and Sidekiq tasks to reach FITS on port 8080.
resource "aws_security_group" "fits_tasks" {
  name        = "${var.site_prefix}-fits-tasks"
  description = "Ingress from web/sidekiq ECS tasks to FITS"
  vpc_id      = local.vpc_id

  ingress {
    description     = "Allow Rails web ECS tasks to reach FITS"
    from_port       = 8080
    to_port         = 8080
    protocol        = "tcp"
    security_groups = [aws_security_group.web_tasks.id]
  }

  ingress {
    description     = "Allow Sidekiq ECS tasks to reach FITS"
    from_port       = 8080
    to_port         = 8080
    protocol        = "tcp"
    security_groups = [aws_security_group.sidekiq_tasks.id]
  }

  egress {
    description = "Allow HTTPS to ECR, CloudWatch Logs, and SSM"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.site_prefix}-fits-tasks"
  }
}

# Defines the FITS file-characterization container, compute resources, port, and logging.
resource "aws_ecs_task_definition" "fits" {
  family                   = "${var.site_prefix}-fits"
  requires_compatibilities = ["FARGATE"]
  cpu                      = tostring(var.fits_task_cpu)
  memory                   = tostring(var.fits_task_memory)
  network_mode             = "awsvpc"
  execution_role_arn       = aws_iam_role.ecs_task_execution_role.arn
  task_role_arn            = aws_iam_role.ecs_task_role.arn

  container_definitions = jsonencode([
    {
      name                   = "fits"
      image                  = var.fits_image
      essential              = true
      readonlyRootFilesystem = true
      mountPoints = [
        for name, path in local.fits_writable_paths : {
          sourceVolume  = name
          containerPath = path
          readOnly      = false
        }
      ]
      portMappings = [
        {
          containerPort = 8080
          hostPort      = 8080
          protocol      = "tcp"
        }
      ]
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = aws_cloudwatch_log_group.fits.name
          awslogs-region        = var.aws_region
          awslogs-stream-prefix = "fits"
        }
      }
    }
  ])

  dynamic "volume" {
    for_each = local.fits_writable_paths
    content {
      name = volume.key
    }
  }
}

# Terraform owns the fixed FITS task count; this service does not autoscale.
resource "aws_ecs_service" "fits" {
  name                   = "${var.site_prefix}-fits"
  cluster                = aws_ecs_cluster.app.id
  task_definition        = aws_ecs_task_definition.fits.arn
  desired_count          = var.fits_desired_count
  launch_type            = "FARGATE"
  enable_execute_command = false

  deployment_minimum_healthy_percent = 50
  deployment_maximum_percent         = 200

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  network_configuration {
    subnets          = local.private_subnet_ids
    security_groups  = [aws_security_group.fits_tasks.id]
    assign_public_ip = var.fits_assign_public_ip
  }

  service_registries {
    registry_arn = aws_service_discovery_service.fits.arn
  }
}
