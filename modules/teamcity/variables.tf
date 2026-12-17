########################################
# GENERAL CONFIGURATION
########################################

variable "name" {
  type        = string
  default     = "teamcity"
  description = "The name applied to resources in the TeamCity module"
}
variable "tags" {
  type = map(any)
  default = {
    "iac-management" = "CGD-Toolkit"
    "iac-module"     = "TeamCity"
    "iac-provider"   = "Terraform"
  }
  description = "Tags to apply to resources."
}
variable "environment" {
  type        = string
  description = "The current environment (e.g. dev, prod, etc.)"
  default     = "dev"
}

variable "image" {
  type        = string
  description = "The docker image to use for the TeamCity server container."
  default     = "jetbrains/teamcity-server:latest"
}

variable "debug" {
  type        = bool
  description = "Set this flag to enable ECS execute permissions on the TeamCity server container and force new service deployments on Terraform apply."
  default     = false
}

########################################
# TeamCity SERVICE CONFIGURATION (ECS)
########################################

variable "enable_server_ecs_exec" {
  type        = bool
  description = "Enable ECS Exec for the TeamCity server service only."
  default     = false
}

variable "cluster_name" {
  type        = string
  description = "The name of the ECS cluster to deploy TeamCity to."
  default     = null

}

variable "container_cpu" {
  type        = number
  default     = 1024
  description = "The number of CPU units to allocate to the TeamCity server container"
}
variable "container_memory" {
  type        = number
  default     = 4096
  description = "The number of MB of memory to allocate to the TeamCity server container"
}

variable "container_name" {
  type        = string
  default     = "teamcity"
  description = "The name of the TeamCity server container"
}

variable "container_port" {
  type        = number
  default     = 8111
  description = "The port on which the TeamCity server container listens"
}

variable "desired_container_count" {
  type        = number
  description = "The desired number of containers running TeamCity server."
  default     = 1
  nullable    = false
}

########################################
# Networking
########################################

variable "service_subnets" {
  type        = list(string)
  description = "The subnets in which the TeamCity server service will be deployed"
}

variable "vpc_id" {
  type        = string
  description = "The ID of the VPC in which the service will be deployed"
}
# Logging
variable "teamcity_cloudwatch_log_retention_in_days" {
  type        = string
  description = "The log retention in days of the cloudwatch log group for TeamCity."
  default     = 365
}

variable "enable_server_cloudwatch_logs" {
  type        = bool
  description = "Enable CloudWatch logs for the TeamCity server container and related service logging."
  default     = true
}

variable "enable_agent_cloudwatch_logs" {
  type        = bool
  description = "Enable CloudWatch logs for TeamCity agent containers and related service logging."
  default     = true
}

########################################
# EFS Configuration
########################################

variable "efs_id" {
  type        = string
  description = "The ID of the EFS file system to use for the TeamCity service."
  default     = null
}

variable "teamcity_efs_performance_mode" {
  type        = string
  description = "The performance mode of the EFS file system used by the TeamCity service. Defaults to general purpose."
  default     = "generalPurpose"
}

variable "teamcity_efs_throughput_mode" {
  type        = string
  description = "The throughput mode of the EFS file system used by the TeamCity service. Defaults to bursting."
  default     = "bursting"
}

variable "efs_access_point_id" {
  type        = string
  description = "The ID of the EFS access point to use for the TeamCity data volume."

  validation {
    condition     = (var.efs_id == null && var.efs_access_point_id == null) || (var.efs_id != null && var.efs_access_point_id != null)
    error_message = "The efs_access_point_id variable must be set if efs_id is set."
  }
  default = null

}

variable "efs_encryption_enabled" {
  type        = bool
  description = "Set this flag to true to enable EFS encryption."
  default     = true
}

########################################
# Load Balancing
########################################
variable "alb_subnets" {
  type        = list(string)
  description = "The subnets in which the ALB will be deployed"

  validation {
    condition     = length(var.alb_subnets) > 0
    error_message = "The alb_subnets variable must be set if create_external_alb is true."
  }
  default = []
}

variable "alb_certificate_arn" {
  type        = string
  description = "The ARN of the SSL certificate to use for the ALB"

  validation {
    condition     = var.alb_certificate_arn != null
    error_message = "The alb_certificate_arn variable must be set if create_external_alb is true."
  }
  default = null
}

variable "enable_teamcity_alb_access_logs" {
  type        = bool
  description = "Enables access logging for the TeamCity ALB. Defaults to true."
  default     = true
}

variable "teamcity_alb_access_logs_bucket" {
  type        = string
  description = "ID of the S3 bucket for TeamCity ALB access log storage. If access logging is enabled and this is null the module creates a bucket."
  default     = null
}

variable "teamcity_alb_access_logs_prefix" {
  type        = string
  description = "Log prefix for TeamCity ALB access logs. If null the project prefix and module name are used."
  default     = null
}

variable "enable_teamcity_alb_deletion_protection" {
  type        = bool
  description = "Enables deletion protection for the TeamCity ALB. Defaults to true."
  default     = false
}

########################################
# Aurora Cluster
########################################

variable "database_connection_string" {
  type        = string
  description = "The database connection string for TeamCity"
  default     = null
}

variable "database_master_username" {
  type        = string
  description = "The master username for the database"

  validation {
    condition     = (var.database_connection_string == null && var.database_master_username == null) || (var.database_connection_string != null && var.database_master_username != null)
    error_message = "The database_master_username variable must be set."
  }
  default = null
}
variable "database_master_password" {
  type        = string
  description = "The master password for the database"
  validation {
    condition     = (var.database_connection_string == null && var.database_master_password == null) || (var.database_connection_string != null && var.database_master_password != null)
    error_message = "The database_master_password variable must be set."
  }
  default = null
}

variable "aurora_skip_final_snapshot" {
  type        = bool
  description = "Flag for whether a final snapshot should be created when the cluster is destroyed."
  default     = true
}

variable "aurora_engine_version" {
  type        = string
  description = "Aurora PostgreSQL engine version for the TeamCity-managed cluster."
  default     = "16.13"
}

variable "aurora_instance_count" {
  type        = number
  description = "Number of instances to provision for the Aurora cluster"
  default     = 2
}

##########################################
### Build Farm Configuration Variables ###
##########################################

variable "build_farm_config" {
  type = map(object({
    image                 = string
    desired_count         = number
    cpu                   = number
    memory                = number
    steam_auth            = optional(bool, true)
    plastic_auth          = optional(bool, true)
    create_task_role      = optional(bool, false)
    task_role_arn         = optional(string)
    task_role_policy_arns = optional(map(string), {})
  }))
  description = <<EOT
Map of TeamCity agent definitions, keyed by ECS task family name.
`steam_auth` injects `STEAM_SSFN_CONTENT` and `plastic_auth` injects `PLASTIC_USER`/`PLASTIC_PASS` into the agent container. Both default to `true` for backward compatibility; set them to `false` on agents that do not need those credentials, and keep Steam publishing on a dedicated agent definition.
`create_task_role` gives the agent its own task role (named `teamcity-agent-<key>-task-role`) with the default agent policy plus `task_role_policy_arns` (a map of stable attachment names to policy ARNs). `task_role_arn` uses an existing role instead. Otherwise the shared `teamcity-agent-default-role` is used.
EOT
  default     = {}

  validation {
    condition     = alltrue([for v in values(var.build_farm_config) : !(v.create_task_role && v.task_role_arn != null)])
    error_message = "Set either create_task_role or task_role_arn on a build_farm_config entry, not both."
  }

  validation {
    condition     = alltrue([for v in values(var.build_farm_config) : v.create_task_role || length(v.task_role_policy_arns) == 0])
    error_message = "task_role_policy_arns requires create_task_role = true."
  }

  validation {
    condition     = alltrue([for v in values(var.build_farm_config) : length(distinct(values(v.task_role_policy_arns))) == length(v.task_role_policy_arns)])
    error_message = "task_role_policy_arns must not attach the same policy ARN twice."
  }

  validation {
    condition     = alltrue([for k, v in var.build_farm_config : !v.create_task_role || length("teamcity-agent-${k}-task-role") <= 64])
    error_message = "build_farm_config keys with create_task_role = true must be 39 characters or fewer (IAM role name limit)."
  }
}

variable "server_steam_auth" {
  type        = bool
  description = "Inject STEAM_SSFN_CONTENT into the TeamCity server container. Set to false when the server does not run steamcmd."
  default     = true
}

variable "agent_log_group_retention_in_days" {
  type    = number
  default = 7
}

variable "create_aws_connection_role" {
  type        = bool
  description = "Set to true to create a dedicated IAM role for the TeamCity AWS connection. This role will have permissions to manage ECS tasks."
  default     = true
}

variable "health_check_grace_period" {
  default = "0"
}

########################################
### PlasticSCM Configuration
########################################
variable "plastic_user_secret_id" {
  type        = string
  description = "AWS Secrets Manager secret ID for PlasticSCM username and password"
  default     = "UPDATE_IN_SECRETS_MANAGER"
}

variable "plastic_server_url" {
  type        = string
  description = "PlasticSCM server URL"
}

########################################
### Steam Content Builder Configuration
########################################
variable "steam_ssfn_secret_id" {
  type        = string
  description = "AWS Secrets Manager secret ID or ARN containing the Steam config.vdf content to expose as STEAM_SSFN_CONTENT. If null, no env var will be set."
  default     = null
}

variable "create_steam_auth" {
  description = "Set to true to create a new (empty) Secrets Manager secret for Steam SSFN authentication. The secret's value must be manually set after creation."
  type        = bool
  default     = false
}

variable "steam_secret_name" {
  description = "The name for the newly created Steam SSFN secret if `create_steam_auth` is true. Defaults to '<name_prefix>-steam-ssfn-secret'."
  type        = string
  default     = null
}