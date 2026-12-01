# Aurora stores application metadata; repository binaries are on EFS.

# Places Aurora instances in the application's existing private subnets.
resource "aws_db_subnet_group" "aurora" {
  name       = "${var.site_prefix}-aurora"
  subnet_ids = local.private_subnet_ids

  tags = {
    Name = "${var.site_prefix}-aurora"
  }
}

# Groups PostgreSQL access rules for the application's Aurora cluster.
resource "aws_security_group" "aurora" {
  name        = "${var.site_prefix}-aurora"
  description = "Allow Postgres access from ECS tasks"
  vpc_id      = local.vpc_id

  tags = {
    Name = "${var.site_prefix}-aurora"
  }
}

# Allows Rails web tasks to access PostgreSQL on port 5432.
resource "aws_security_group_rule" "aurora_from_web_tasks" {
  type                     = "ingress"
  from_port                = 5432
  to_port                  = 5432
  protocol                 = "tcp"
  security_group_id        = aws_security_group.aurora.id
  source_security_group_id = aws_security_group.web_tasks.id
  description              = "Allow Rails web ECS tasks to reach Aurora"
}

# Allows Sidekiq workers to access PostgreSQL on port 5432.
resource "aws_security_group_rule" "aurora_from_sidekiq_tasks" {
  type                     = "ingress"
  from_port                = 5432
  to_port                  = 5432
  protocol                 = "tcp"
  security_group_id        = aws_security_group.aurora.id
  source_security_group_id = aws_security_group.sidekiq_tasks.id
  description              = "Allow Sidekiq ECS tasks to reach Aurora"
}

# Provides the PostgreSQL 16 cluster parameter group for application database settings.
resource "aws_rds_cluster_parameter_group" "aurora" {
  name        = "${var.site_prefix}-aurora-pg16"
  family      = "aurora-postgresql16"
  description = "Aurora PostgreSQL 16 parameter group for ${var.site_prefix}"

  tags = {
    Name = "${var.site_prefix}-aurora-pg16"
  }
}

# Provides encrypted PostgreSQL storage for Rails and Valkyrie metadata, with backups and database log exports.
resource "aws_rds_cluster" "aurora" {
  cluster_identifier                  = "${var.site_prefix}-aurora"
  engine                              = "aurora-postgresql"
  engine_version                      = var.aurora_engine_version
  database_name                       = var.aurora_database_name
  master_username                     = var.aurora_master_username
  master_password                     = var.aurora_master_password
  db_subnet_group_name                = aws_db_subnet_group.aurora.name
  vpc_security_group_ids              = [aws_security_group.aurora.id]
  db_cluster_parameter_group_name     = aws_rds_cluster_parameter_group.aurora.name
  skip_final_snapshot                 = var.aurora_skip_final_snapshot
  final_snapshot_identifier           = var.aurora_skip_final_snapshot ? null : "${var.site_prefix}-aurora-final-snapshot"
  deletion_protection                 = var.aurora_deletion_protection
  backup_retention_period             = var.aurora_backup_retention_days
  preferred_backup_window             = "03:00-04:00"
  preferred_maintenance_window        = "sun:04:00-sun:05:00"
  storage_encrypted                   = true
  enabled_cloudwatch_logs_exports     = ["postgresql"]
  iam_database_authentication_enabled = true
  copy_tags_to_snapshot               = true

  tags = {
    Name = "${var.site_prefix}-aurora"
  }

  lifecycle {
    prevent_destroy = false
  }
}

# Allows RDS's monitoring service to publish enhanced instance metrics.
resource "aws_iam_role" "aurora_enhanced_monitoring" {
  name = "${var.site_prefix}-aurora-enhanced-monitoring"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "monitoring.rds.amazonaws.com" }
    }]
  })
}

# Grants the monitoring role AWS's standard enhanced RDS monitoring permissions.
resource "aws_iam_role_policy_attachment" "aurora_enhanced_monitoring" {
  role       = aws_iam_role.aurora_enhanced_monitoring.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonRDSEnhancedMonitoringRole"
}

# Provisions Aurora database compute instances with enhanced monitoring and Performance Insights.
resource "aws_rds_cluster_instance" "aurora" {
  count = var.aurora_instance_count

  identifier                            = "${var.site_prefix}-aurora-${count.index}"
  cluster_identifier                    = aws_rds_cluster.aurora.id
  instance_class                        = var.aurora_instance_class
  engine                                = aws_rds_cluster.aurora.engine
  engine_version                        = aws_rds_cluster.aurora.engine_version
  auto_minor_version_upgrade            = true
  monitoring_interval                   = 60
  monitoring_role_arn                   = aws_iam_role.aurora_enhanced_monitoring.arn
  performance_insights_enabled          = true
  performance_insights_retention_period = 7

  lifecycle {
    prevent_destroy = false
  }

  tags = {
    Name = "${var.site_prefix}-aurora-${count.index}"
  }
}
