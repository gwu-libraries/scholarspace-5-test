# Allows workers to reach internal services and external integrations without accepting inbound traffic.
resource "aws_security_group" "sidekiq_tasks" {
  name        = "${var.site_prefix}-sidekiq-tasks"
  description = "Egress for Sidekiq ECS tasks"
  vpc_id      = local.vpc_id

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
    Name = "${var.site_prefix}-sidekiq-tasks"
  }
}
