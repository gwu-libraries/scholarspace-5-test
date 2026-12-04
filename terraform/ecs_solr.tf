locals {
  solr_command = <<-EOT
    set -e
    test -d /opt/solr/server/configsets/hyraxconf || {
      echo 'Missing hyraxconf configset. Build and set solr_image from Dockerfile-solr.'
      exit 1
    }
    mkdir -p /var/solr/data
    exec solr-precreate ${var.solr_core_name} /opt/solr/server/configsets/hyraxconf
  EOT
}

resource "aws_cloudwatch_log_group" "solr" {
  name              = "/ecs/${var.site_prefix}/solr"
  retention_in_days = var.solr_log_retention_days

  tags = {
    Name = "${var.site_prefix}-solr"
  }
}

# Publishes Solr task IP addresses under its private service hostname.
resource "aws_service_discovery_service" "solr" {
  name = "solr"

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

# Allows web and Sidekiq access to Solr and permits Solr to mount its EFS data directory.
resource "aws_security_group" "solr_tasks" {
  name        = "${var.site_prefix}-solr-tasks"
  description = "Ingress from web/sidekiq ECS tasks to Solr"
  vpc_id      = local.vpc_id

  ingress {
    description     = "Allow Rails web ECS tasks to reach Solr"
    from_port       = 8983
    to_port         = 8983
    protocol        = "tcp"
    security_groups = [aws_security_group.web_tasks.id]
  }

  ingress {
    description     = "Allow Sidekiq ECS tasks to reach Solr"
    from_port       = 8983
    to_port         = 8983
    protocol        = "tcp"
    security_groups = [aws_security_group.sidekiq_tasks.id]
  }

  egress {
    description = "Allow Solr tasks to mount EFS in private subnets"
    from_port   = 2049
    to_port     = 2049
    protocol    = "tcp"
    cidr_blocks = local.private_subnet_cidrs
  }

  egress {
    description = "Allow HTTPS to ECR, CloudWatch Logs, and SSM"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.site_prefix}-solr-tasks"
  }
}

# Defines the search container, heap settings, logging, and persistent EFS data mount.
resource "aws_ecs_task_definition" "solr" {
  family                   = "${var.site_prefix}-solr"
  requires_compatibilities = ["FARGATE"]
  cpu                      = tostring(var.solr_task_cpu)
  memory                   = tostring(var.solr_task_memory)
  network_mode             = "awsvpc"
  execution_role_arn       = aws_iam_role.ecs_task_execution_role.arn
  task_role_arn            = aws_iam_role.ecs_task_role.arn

  container_definitions = jsonencode([
    {
      name      = "solr"
      image     = var.solr_image
      essential = true
      command = [
        "sh",
        "-lc",
        local.solr_command
      ]
      environment = [
        { name = "SOLR_HEAP", value = "${var.solr_heap_mb}m" }
      ]
      portMappings = [
        {
          containerPort = 8983
          hostPort      = 8983
          protocol      = "tcp"
        }
      ]
      mountPoints = [
        {
          sourceVolume  = "solr-data"
          containerPath = "/var/solr"
          readOnly      = false
        }
      ]
      healthCheck = {
        command     = ["CMD-SHELL", "curl -fsS http://localhost:8983/solr/admin/info/system || exit 1"]
        interval    = 30
        timeout     = 10
        retries     = 5
        startPeriod = 90
      }
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = aws_cloudwatch_log_group.solr.name
          awslogs-region        = var.aws_region
          awslogs-stream-prefix = "solr"
        }
      }
    }
  ])

  volume {
    name = "solr-data"

    efs_volume_configuration {
      file_system_id     = aws_efs_file_system.uploads.id
      root_directory     = "/"
      transit_encryption = "ENABLED"

      authorization_config {
        access_point_id = aws_efs_access_point.solr_data.id
        iam             = "DISABLED"
      }
    }
  }
}

# Keeps Solr running in private subnets and registers it in service discovery.
resource "aws_ecs_service" "solr" {
  name            = "${var.site_prefix}-solr"
  cluster         = aws_ecs_cluster.app.id
  task_definition = aws_ecs_task_definition.solr.arn
  # Pinned: a second task would write the same Lucene index directory.
  desired_count          = 1
  launch_type            = "FARGATE"
  enable_execute_command = true

  # Solr is configured as a single-node core on shared storage. Avoid overlapping
  # old/new tasks during deployments to prevent concurrent writers.
  deployment_minimum_healthy_percent = 0
  deployment_maximum_percent         = 100

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  network_configuration {
    subnets          = local.private_subnet_ids
    security_groups  = [aws_security_group.solr_tasks.id]
    assign_public_ip = var.solr_assign_public_ip
  }

  service_registries {
    registry_arn = aws_service_discovery_service.solr.arn
  }
}
