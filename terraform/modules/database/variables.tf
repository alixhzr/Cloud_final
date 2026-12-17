variable "prefix" { type = string }
variable "region" { type = string }
variable "db_subnet_ids" { type = list(string) }
variable "db_subnet_cidrs" { type = list(string) }
variable "app_subnet_cidrs" { type = list(string) }
variable "db_security_group_id" { type = string }
variable "bucket_name" { type = string }
variable "clickhouse_required" { type = bool }
variable "password_min_length" { type = number }
variable "password_require_symbol" { type = bool }

variable "instance_profile_name" {
  type    = string
  default = "LabInstanceProfile" # Learner Lab: the only profile we may use
}

variable "pg_instance_type" {
  type    = string
  default = "t3.small"
}

variable "clickhouse_instance_type" {
  type    = string
  default = "t3.medium"
}

variable "data_disk_gb" {
  type    = number
  default = 10
}
