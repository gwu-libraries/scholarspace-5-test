# Read literal KEY=value entries; formatting rules are in example.prod.env.
locals {
  ssm_env_assignments = [
    for line in split("\n", file(var.ssm_env_file_path)) : split("=", line)
    if line != "" && !startswith(line, "#")
  ]
  ssm_env_values = {
    for parts in local.ssm_env_assignments :
    parts[0] => join("=", slice(parts, 1, length(parts)))
  }
  ssm_env_values_nonempty = {
    for key, value in local.ssm_env_values :
    key => value
    if value != ""
  }
}

# Terraform-managed endpoints/settings take precedence over matching env-file keys.
locals {
  ecs_managed_env = {
    APP_NAME                  = var.site_prefix
    RAILS_ENV                 = "production"
    PUMA_ENV                  = "production"
    HOST_NAME                 = var.existing_alb.hostname
    DB_HOST                   = aws_rds_cluster.aurora.endpoint
    DB_NAME                   = var.aurora_database_name
    DB_PORT                   = "5432"
    DB_USERNAME               = var.aurora_master_username
    VALKYRIE_METADATA_ADAPTER = "pg_metadata"
    VALKYRIE_STORAGE_ADAPTER  = "versioned_disk_storage"
    HYRAX_STORAGE_PATH        = local.ecs_repository_files_mount_point.containerPath
    HYRAX_UPLOAD_PATH         = local.ecs_uploads_mount_point.containerPath
    CH12N_TOOL                = "fits_servlet"
    REDIS_HOST                = aws_elasticache_replication_group.redis.primary_endpoint_address
    REDIS_PORT                = "6379"
    SOLR_PROD_URL             = "http://${aws_service_discovery_service.solr.name}.${aws_service_discovery_private_dns_namespace.internal.name}:8983/solr/${var.solr_core_name}"
    FITS_SERVLET_URL          = "http://${aws_service_discovery_service.fits.name}.${aws_service_discovery_private_dns_namespace.internal.name}:8080/fits"

    S3_BUCKET_NAME             = aws_s3_bucket.app_bucket.bucket
    S3_DERIVATIVE_CACHE_BUCKET = aws_s3_bucket.derivative_cache_bucket.bucket
  }

  ecs_common_container_environment = [
    for key, value in local.ecs_managed_env :
    { name = key, value = value }
  ]

  ecs_secret_values = merge(local.ssm_env_values_nonempty, {
    DB_PASSWORD    = var.aurora_master_password
    REDIS_PASSWORD = var.elasticache_auth_token
    REDIS_URL      = "rediss://:${urlencode(var.elasticache_auth_token)}@${aws_elasticache_replication_group.redis.primary_endpoint_address}:6379/0"
  })

  ecs_common_container_secrets = [
    for key, parameter in aws_ssm_parameter.app_env_var :
    { name = key, valueFrom = parameter.arn }
    if !contains(keys(local.ecs_managed_env), key)
  ]
}

resource "terraform_data" "validate_production_secrets" {
  lifecycle {
    precondition {
      condition = alltrue([
        for parts in local.ssm_env_assignments :
        can(regex("^[A-Za-z_][A-Za-z0-9_]*=[^\\r\\n]*$", join("=", parts)))
      ])
      error_message = "Production env entries must use KEY=value with LF line endings. Comments must start with # in column 1. See example.prod.env."
    }
  }
}

# Application secrets come from the env file; service credentials come from Terraform inputs.
# SecureString encrypts values in SSM, but Terraform state still contains them.
resource "aws_ssm_parameter" "app_env_var" {
  # Keep resource keys independent of sensitive credential values.
  for_each = toset(concat(keys(local.ssm_env_values_nonempty), ["DB_PASSWORD", "REDIS_PASSWORD", "REDIS_URL"]))

  name      = "${trimsuffix(var.ssm_env_parameter_name, "/")}/${each.key}"
  type      = "SecureString"
  value     = local.ecs_secret_values[each.key]
  overwrite = true
}
