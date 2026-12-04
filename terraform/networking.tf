# Reuse the ALB's VPC and create private application subnets.
locals {
  vpc_id               = data.aws_lb.existing.vpc_id
  vpc_cidr             = data.aws_vpc.existing.cidr_block
  private_subnet_ids   = aws_subnet.application[*].id
  private_subnet_cidrs = aws_subnet.application[*].cidr_block
}

data "aws_vpc" "existing" {
  id = local.vpc_id
}

resource "aws_subnet" "application" {
  count = 2

  vpc_id                  = local.vpc_id
  cidr_block              = var.application_subnets[count.index].cidr_block
  availability_zone       = var.application_subnets[count.index].availability_zone
  map_public_ip_on_launch = false

  tags = {
    Name = "${var.site_prefix}-application-${count.index + 1}"
  }
}

resource "aws_route_table" "application" {
  vpc_id = local.vpc_id

  tags = {
    Name = "${var.site_prefix}-application"
  }
}

resource "aws_route_table_association" "application" {
  count = 2

  subnet_id      = aws_subnet.application[count.index].id
  route_table_id = aws_route_table.application.id
}

# FITS and Solr share this namespace; their DNS records stay with their service definitions.
resource "aws_service_discovery_private_dns_namespace" "internal" {
  name = "${var.site_prefix}.${var.fits_service_discovery_namespace}"
  vpc  = local.vpc_id

  tags = {
    Name = "${var.site_prefix}-internal"
  }
}
