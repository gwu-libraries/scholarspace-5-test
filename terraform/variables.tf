# Deployment identity
variable "aws_region" {
  description = "AWS region containing the existing network and the application resources"
  type        = string
}

variable "site_prefix" {
  description = "Shared resource-name prefix identifying this application deployment"
  type        = string
}

# Existing network and shared private DNS
variable "existing_alb" {
  description = "Existing ALB and HTTPS listener; the VPC, certificates, ALB security-group egress, and WAF remain externally managed."
  type = object({
    arn                = string
    https_listener_arn = string
    hostname           = string
    rule_priority      = number
  })
  nullable = false

  validation {
    condition     = var.existing_alb.rule_priority >= 1 && var.existing_alb.rule_priority <= 50000
    error_message = "existing_alb.rule_priority must be between 1 and 50000 and unused on the listener."
  }

}

variable "application_subnets" {
  description = "Two approved, non-overlapping subnet CIDRs and availability zones in the ALB's VPC"
  type = tuple([
    object({ cidr_block = string, availability_zone = string }),
    object({ cidr_block = string, availability_zone = string }),
  ])

  validation {
    condition     = var.application_subnets[0].availability_zone != var.application_subnets[1].availability_zone
    error_message = "application_subnets must be in two distinct availability zones."
  }
}

variable "fits_service_discovery_namespace" {
  description = "Shared private DNS suffix for FITS and Solr; the full namespace is <site_prefix>.<suffix>"
  type        = string
  default     = "internal"
}

# Runtime environment and secrets
variable "ssm_env_parameter_name" {
  description = "SSM Parameter Store path prefix for individual runtime environment SecureStrings"
  type        = string
}

variable "ssm_env_file_path" {
  description = "Path to the production env file; nonempty values become individual SSM SecureStrings. Relative paths resolve from the Terraform working directory."
  type        = string
  default     = "../prod.env"
}

# S3 object storage (repository binaries are on EFS)
variable "s3_bucket_name" {
  description = "Application S3 bucket retained independently of repository binaries, which are stored on EFS."
  type        = string
}

variable "s3_derivative_cache_bucket_name" {
  description = "Bucket holding in-progress derivative cache objects, whose contents expire."
  type        = string
}

# Sidekiq: always-on default pool and controller-managed on-demand pools
variable "sidekiq_image" {
  description = "Full image URI shared by all Sidekiq worker pools. Must be explicitly set."
  type        = string
}

variable "sidekiq_pools" {
  description = "Resources per pool: cpu uses ECS units (1024 = 1 vCPU), memory uses MiB. Default is required and always runs; other pools scale between 0 and 1 task."
  type = map(object({
    cpu    = number
    memory = number
  }))

  validation {
    condition     = contains(keys(var.sidekiq_pools), "default")
    error_message = "sidekiq_pools must include the always-running default controller pool."
  }
}

variable "sidekiq_container_stop_timeout_seconds" {
  description = "ECS stop timeout in seconds (Fargate max 120). Keep above sidekiq_shutdown_timeout_seconds so Sidekiq can shut down before ECS kills it."
  type        = number
  default     = 120
}

variable "sidekiq_shutdown_timeout_seconds" {
  description = "Sidekiq shutdown timeout in seconds passed via -t"
  type        = number
  default     = 90
}

variable "sidekiq_assign_public_ip" {
  description = "Assign public IPs to Sidekiq tasks. Keep false when using private subnets with NAT."
  type        = bool
  default     = false
}

variable "sidekiq_log_retention_days" {
  description = "CloudWatch log retention in days for Sidekiq ECS services"
  type        = number
  default     = 90
}

# Rails web: AWS Application Auto Scaling owns the live task count
variable "web_image" {
  description = "Full image URI used by ECS web tasks. Must be explicitly set."
  type        = string
}

variable "web_task_cpu" {
  description = "CPU units for Rails web ECS tasks"
  type        = number
  default     = 2048
}

variable "web_task_memory" {
  description = "Memory (MiB) for Rails web ECS tasks"
  type        = number
  default     = 4096
}

variable "web_desired_count" {
  description = "Initial Rails web task count; AWS Application Auto Scaling manages the live count after creation"
  type        = number
  default     = 2
}

variable "web_min_capacity" {
  description = "Minimum autoscaling capacity for Rails web ECS service"
  type        = number
  default     = 2
}

variable "web_max_capacity" {
  description = "Maximum autoscaling capacity for Rails web ECS service"
  type        = number
  default     = 6
}

variable "web_target_cpu_utilization" {
  description = "Target average CPU utilization percent for Rails web autoscaling"
  type        = number
  default     = 60
}

variable "web_target_memory_utilization" {
  description = "Target average memory utilization percent for Rails web autoscaling"
  type        = number
  default     = 75
}

variable "web_assign_public_ip" {
  description = "Assign public IPs to Rails web tasks. Keep false when using private subnets with NAT."
  type        = bool
  default     = false
}

variable "web_log_retention_days" {
  description = "CloudWatch log retention in days for Rails web ECS service"
  type        = number
  default     = 90
}

# FITS: fixed Terraform-managed task count
variable "fits_image" {
  description = "Full image URI used by ECS FITS tasks. Must be explicitly set."
  type        = string
}

variable "fits_task_cpu" {
  description = "CPU units for FITS ECS tasks"
  type        = number
  default     = 1024
}

variable "fits_task_memory" {
  description = "Memory (MiB) for FITS ECS tasks"
  type        = number
  default     = 2048
}

variable "fits_desired_count" {
  description = "Fixed task count for FITS ECS service, managed by Terraform"
  type        = number
  default     = 2
}

variable "fits_assign_public_ip" {
  description = "Assign public IPs to FITS tasks. Keep false when using private subnets with NAT."
  type        = bool
  default     = false
}

variable "fits_log_retention_days" {
  description = "CloudWatch log retention in days for FITS ECS service"
  type        = number
  default     = 90
}

# Solr: one task to avoid concurrent writers to its EFS index
variable "solr_image" {
  description = "Full image URI used by ECS Solr tasks. Must be built from Dockerfile-solr so the hyraxconf configset and OCR highlighting plugin are present."
  type        = string
}

variable "solr_core_name" {
  description = "Solr core backing the production index. Used to precreate the core and to build SOLR_PROD_URL."
  type        = string
}

variable "solr_heap_mb" {
  description = "Heap size in MiB passed to SOLR_HEAP for the Solr JVM"
  type        = number
  default     = 4096
}

variable "solr_task_cpu" {
  description = "CPU units for Solr ECS tasks"
  type        = number
  default     = 2048
}

variable "solr_task_memory" {
  description = "Memory (MiB) for Solr ECS tasks"
  type        = number
  default     = 8192
}

variable "solr_assign_public_ip" {
  description = "Assign public IPs to Solr tasks. Keep false when using private subnets with NAT."
  type        = bool
  default     = false
}

variable "solr_log_retention_days" {
  description = "CloudWatch log retention in days for Solr ECS service"
  type        = number
  default     = 90
}

# Aurora PostgreSQL: application metadata
variable "aurora_engine_version" {
  description = "Aurora PostgreSQL engine version"
  type        = string
  default     = "16.9"
}

variable "aurora_database_name" {
  description = "Name of the initial database created in Aurora"
  type        = string
}

variable "aurora_master_username" {
  description = "Master username for the Aurora cluster"
  type        = string
}

variable "aurora_master_password" {
  description = "Aurora master password, also injected into the application as DB_PASSWORD"
  type        = string
  sensitive   = true
  nullable    = false

  validation {
    condition     = length(var.aurora_master_password) >= 8 && length(var.aurora_master_password) <= 128
    error_message = "aurora_master_password must contain 8-128 characters."
  }
}

variable "aurora_instance_class" {
  description = "Instance class for Aurora cluster members"
  type        = string
  default     = "db.t4g.medium"
}

variable "aurora_instance_count" {
  description = "Number of Aurora cluster instances (1 = writer only; 2+ adds readers)"
  type        = number
  default     = 1
}

variable "aurora_backup_retention_days" {
  description = "Number of days to retain automated Aurora backups"
  type        = number
  default     = 7
}

variable "aurora_skip_final_snapshot" {
  description = "Skip final snapshot on cluster deletion. Set false in production."
  type        = bool
  default     = false
}

variable "aurora_deletion_protection" {
  description = "Enable deletion protection on the Aurora cluster."
  type        = bool
  default     = true
}

# ElastiCache Redis: Sidekiq job store and operational alarms
variable "elasticache_auth_token" {
  description = "Redis authentication token, also injected into the application as REDIS_PASSWORD and used to build REDIS_URL"
  type        = string
  sensitive   = true
  nullable    = false

  validation {
    condition     = length(var.elasticache_auth_token) >= 16 && length(var.elasticache_auth_token) <= 128
    error_message = "elasticache_auth_token must contain 16-128 characters."
  }
}

variable "elasticache_node_type" {
  description = "ElastiCache node type for the managed Redis cluster"
  type        = string
  default     = "cache.t4g.micro"
}

variable "elasticache_num_cache_clusters" {
  description = "Number of cache nodes in the Redis replication group (set >1 for failover/read replica)"
  type        = number
  default     = 1
}

variable "elasticache_parameter_group_family" {
  description = "ElastiCache Redis parameter group family"
  type        = string
  default     = "redis7"
}

variable "elasticache_maxmemory_policy" {
  description = "Redis maxmemory-policy; noeviction prevents queue-key eviction but rejects writes when memory is exhausted"
  type        = string
  default     = "noeviction"
}

variable "elasticache_alarm_period_seconds" {
  description = "CloudWatch period for ElastiCache alarms"
  type        = number
  default     = 60
}

variable "elasticache_alarm_evaluation_periods" {
  description = "CloudWatch evaluation periods for ElastiCache alarms"
  type        = number
  default     = 5
}

variable "elasticache_evictions_alarm_threshold" {
  description = "Alarm when Redis evictions over the period are >= this value"
  type        = number
  default     = 1
}

variable "elasticache_memory_usage_alarm_threshold" {
  description = "Alarm when Redis memory usage percentage exceeds this threshold"
  type        = number
  default     = 80
}

variable "elasticache_alarm_actions" {
  description = "SNS topic ARNs or other alarm actions for ElastiCache alarms"
  type        = list(string)
  default     = []
}
