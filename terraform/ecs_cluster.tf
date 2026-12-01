# Shared application cluster for web, Sidekiq, FITS, and Solr.
resource "aws_ecs_cluster" "app" {
  name = "${var.site_prefix}-app"

  setting {
    name  = "containerInsights"
    value = "enabled"
  }

  tags = {
    Name = "${var.site_prefix}-app"
  }
}
