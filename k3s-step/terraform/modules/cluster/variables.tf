variable "prefix" {
  type = string
}

variable "region" {
  type    = string
  default = "us-east-1"
}

variable "app_subnet_ids" {
  type = list(string)
}

variable "app_subnet_cidrs" {
  type = list(string)
}

variable "app_security_group_id" {
  type = string
}

variable "instance_type" {
  type    = string
  default = "t3.small"
}
