resource "aws_security_group" "vpc_endpoints" {
  name        = "${var.site_prefix}-vpc-endpoints"
  description = "HTTPS access from ECS tasks to AWS service endpoints"
  vpc_id      = local.vpc_id
}

resource "aws_security_group_rule" "endpoint_https_from_tasks" {
  for_each = {
    sidekiq = aws_security_group.sidekiq_tasks.id
    web     = aws_security_group.web_tasks.id
    fits    = aws_security_group.fits_tasks.id
    solr    = aws_security_group.solr_tasks.id
  }

  type                     = "ingress"
  security_group_id        = aws_security_group.vpc_endpoints.id
  source_security_group_id = each.value
  protocol                 = "tcp"
  from_port                = 443
  to_port                  = 443
}

resource "aws_vpc_endpoint" "interface" {
  for_each = toset(["ssm", "ecr.api", "ecr.dkr", "logs", "ecs", "ssmmessages"])

  vpc_id              = local.vpc_id
  service_name        = "com.amazonaws.${var.aws_region}.${each.key}"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = local.private_subnet_ids
  security_group_ids  = [aws_security_group.vpc_endpoints.id]
  private_dns_enabled = true
}

resource "aws_vpc_endpoint" "s3" {
  vpc_id            = local.vpc_id
  service_name      = "com.amazonaws.${var.aws_region}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [aws_route_table.application.id]
}
