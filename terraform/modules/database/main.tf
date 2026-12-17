data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}

locals {
  # Fixed private IPs so the scripts know where the primary is.
  primary_ip = cidrhost(var.db_subnet_cidrs[0], 10)

  all_nodes = {
    pg_primary = { subnet = 0, host = 10, type = var.pg_instance_type, kind = "postgres", role = "primary" }
    pg_replica = { subnet = 1, host = 10, type = var.pg_instance_type, kind = "postgres", role = "replica" }
    clickhouse = { subnet = 0, host = 20, type = var.clickhouse_instance_type, kind = "clickhouse", role = "analytics" }
  }

  # ClickHouse only exists when the variant requires it.
  nodes = { for k, n in local.all_nodes : k => n if k != "clickhouse" || var.clickhouse_required }

  user_data = {
    for k, n in local.nodes : k => (
      n.kind == "postgres" ? templatefile("${path.module}/scripts/postgres.sh.tftpl", {
        prefix               = var.prefix
        region               = var.region
        role                 = n.role
        primary_ip           = local.primary_ip
        app_cidrs            = var.app_subnet_cidrs
        db_cidrs             = var.db_subnet_cidrs
        bucket               = var.bucket_name
        password_min_length  = var.password_min_length
        password_min_special = var.password_require_symbol ? 1 : 0
        }) : templatefile("${path.module}/scripts/clickhouse.sh.tftpl", {
        prefix    = var.prefix
        region    = var.region
        app_cidrs = var.app_subnet_cidrs
      })
    )
  }
}

# One launch template per VM role (startup script included, no secrets in it).
resource "aws_launch_template" "node" {
  for_each = local.nodes

  name          = "${var.prefix}-lt-${replace(each.key, "_", "-")}"
  image_id      = data.aws_ami.ubuntu.id
  instance_type = each.value.type
  user_data     = base64encode(local.user_data[each.key])

  iam_instance_profile {
    name = var.instance_profile_name
  }


  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required" # IMDSv2 only
    http_put_response_hop_limit = 1
  }

  block_device_mappings {
    device_name = data.aws_ami.ubuntu.root_device_name
    ebs {
      volume_size           = 20
      volume_type           = "gp3"
      encrypted             = true
      delete_on_termination = true
    }
  }

  # Separate persistent data disk (not the OS disk), encrypted at rest.
  block_device_mappings {
    device_name = "/dev/sdf"
    ebs {
      volume_size           = var.data_disk_gb
      volume_type           = "gp3"
      encrypted             = true
      delete_on_termination = true
    }
  }

  tag_specifications {
    resource_type = "volume"
    tags          = { Name = "${var.prefix}-${replace(each.key, "_", "-")}-vol", Role = each.key }
  }

  tags = { Name = "${var.prefix}-lt-${replace(each.key, "_", "-")}" }
}

resource "aws_instance" "node" {
  for_each = local.nodes

  subnet_id  = var.db_subnet_ids[each.value.subnet]
  private_ip = cidrhost(var.db_subnet_cidrs[each.value.subnet], each.value.host)

  vpc_security_group_ids = [var.db_security_group_id]

  launch_template {
    id      = aws_launch_template.node[each.key].id
    version = aws_launch_template.node[each.key].latest_version
  }

  # The replica waits for the primary so its base backup finds a server.
  depends_on = [aws_launch_template.node]

  tags = { Name = "${var.prefix}-${replace(each.key, "_", "-")}", Role = each.key }
}
