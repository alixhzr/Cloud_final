# Secrets live in SSM Parameter Store (SecureString): the documented fallback
# when Secrets Manager is blocked in the Learner Lab. The random values are
# also in the Terraform state, so keep the state out of git (see .gitignore).

locals {
  # Variant policy: length >= password_min_length, symbol NOT required.
  password_length = max(24, var.password_min_length)

  db_users = ["admin", "app_rw", "app_ro", "replication", "clickhouse"]
}

resource "random_password" "db" {
  for_each = toset(local.db_users)

  length      = local.password_length
  special     = false # symbols are optional in this variant, and this avoids quoting bugs
  min_upper   = 1
  min_lower   = 1
  min_numeric = 1
}

resource "random_password" "secret_key" {
  length  = 48 # the app needs at least 32 characters
  special = false
}

resource "random_password" "k3s_token" {
  length  = 48
  special = false
}

locals {
  secrets = merge(
    { for u in local.db_users : "db/${u}_password" => random_password.db[u].result },
    {
      "app/secret_key" = random_password.secret_key.result
      "k3s/join_token" = random_password.k3s_token.result
    }
  )
}

resource "aws_ssm_parameter" "secret" {
  for_each = nonsensitive(toset(keys(local.secrets)))

  name  = "/${var.prefix}/${each.key}"
  type  = "SecureString"
  value = local.secrets[each.key]
  tags  = { Name = "${var.prefix}-${replace(each.key, "/", "-")}" }
}
