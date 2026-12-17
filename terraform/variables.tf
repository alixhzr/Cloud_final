# Personal variant (values live in terraform.tfvars, no secrets).
variable "region" {
  type    = string
  default = "us-east-1" # Learner Lab allows us-east-1 / us-west-2
}

variable "theme" { type = string }
variable "app_name" { type = string }

variable "resource_prefix" {
  type = string
  validation {
    condition     = can(regex("^ci-[a-z0-9-]+$", var.resource_prefix))
    error_message = "resource_prefix must look like ci-<name>-<digits>."
  }
}

variable "vpc_cidr" { type = string }
variable "public_subnet_cidrs" { type = list(string) }
variable "app_subnet_cidrs" { type = list(string) }
variable "db_subnet_cidrs" { type = list(string) }

variable "traffic_pattern" { type = string }
variable "rpo_minutes" { type = number }
variable "rto_minutes" { type = number }
variable "monthly_budget_usd" { type = number }
variable "db_engine" { type = string }
variable "clickhouse_required" { type = bool }
variable "cluster" { type = string }
variable "hpa_cpu_target" { type = number }
variable "password_min_length" { type = number }
variable "password_require_symbol" { type = bool }
variable "alert_cpu_pct" { type = number }
variable "alert_5xx_per_min" { type = number }
variable "backup_retention_days" { type = number }

# Fixed NodePort that the ALB forwards to (the app Service must use it).
variable "app_nodeport" {
  type    = number
  default = 30080
}
