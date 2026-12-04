# All runtime images share this repository, with distinct immutable tags per service/release.
resource "aws_ecr_repository" "app" {
  name                 = var.site_prefix
  image_tag_mutability = "IMMUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }

  tags = {
    Name = var.site_prefix
  }
}
