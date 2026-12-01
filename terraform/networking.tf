# Reuse the ALB's VPC and supplied private subnets; routes/NAT/endpoints are managed outside this module.
locals {
  vpc_id             = data.aws_lb.existing.vpc_id
  vpc_cidr           = data.aws_vpc.existing.cidr_block
  private_subnet_ids = tolist(var.existing_alb.private_subnet_ids)
  private_subnet_cidrs = [
    for subnet in data.aws_subnet.existing_private : subnet.cidr_block
  ]
}

data "aws_vpc" "existing" {
  id = local.vpc_id
}

data "aws_subnet" "existing_private" {
  count = 2
  id    = var.existing_alb.private_subnet_ids[count.index]
}

# FITS and Solr share this namespace; their DNS records stay with their service definitions.
resource "aws_service_discovery_private_dns_namespace" "internal" {
  name = "${var.site_prefix}.${var.fits_service_discovery_namespace}"
  vpc  = local.vpc_id

  tags = {
    Name = "${var.site_prefix}-internal"
  }
}

# Fails the plan when the supplied subnets cannot host the multi-AZ data stores.
resource "terraform_data" "validate_existing_network" {
  lifecycle {
    precondition {
      condition     = alltrue([for subnet in data.aws_subnet.existing_private : subnet.vpc_id == local.vpc_id])
      error_message = "existing_alb.private_subnet_ids must belong to the ALB's VPC."
    }

    precondition {
      condition     = length(distinct([for subnet in data.aws_subnet.existing_private : subnet.availability_zone])) == 2
      error_message = "existing_alb.private_subnet_ids must be in two distinct availability zones."
    }
  }
}
