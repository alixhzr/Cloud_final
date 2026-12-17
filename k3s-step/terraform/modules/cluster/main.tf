data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd*/ubuntu-noble-24.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

locals {
  # Fixed private IPs: agents join the server by a known address.
  nodes = {
    k3s_server  = { role = "server", subnet = 0, host = 10 }
    k3s_agent_1 = { role = "agent", subnet = 0, host = 20 }
    k3s_agent_2 = { role = "agent", subnet = 1, host = 20 }
  }
  server_ip = cidrhost(var.app_subnet_cidrs[0], 10)
}

resource "aws_launch_template" "node" {
  for_each = local.nodes

  name          = "${var.prefix}-lt-${replace(each.key, "_", "-")}"
  image_id      = data.aws_ami.ubuntu.id
  instance_type = var.instance_type

  iam_instance_profile {
    name = "LabInstanceProfile"
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  block_device_mappings {
    device_name = "/dev/sda1"
    ebs {
      volume_size           = 20
      volume_type           = "gp3"
      encrypted             = true
      delete_on_termination = true
    }
  }

  # Contains no secrets: the join token is read from SSM Parameter Store at boot.
  user_data = base64encode(templatefile("${path.module}/scripts/k3s.sh.tftpl", {
    prefix        = var.prefix
    region        = var.region
    role          = each.value.role
    server_ip     = local.server_ip
    demo_manifest = file("${path.module}/../../../k8s/demo.yaml")
  }))

  tag_specifications {
    resource_type = "volume"
    tags          = { Name = "${var.prefix}-${replace(each.key, "_", "-")}-vol", Role = each.key }
  }

  tags = { Name = "${var.prefix}-lt-${replace(each.key, "_", "-")}" }
}

resource "aws_instance" "node" {
  for_each = local.nodes

  subnet_id              = var.app_subnet_ids[each.value.subnet]
  private_ip             = cidrhost(var.app_subnet_cidrs[each.value.subnet], each.value.host)
  vpc_security_group_ids = [var.app_security_group_id]

  launch_template {
    id      = aws_launch_template.node[each.key].id
    version = aws_launch_template.node[each.key].latest_version
  }

  tags = { Name = "${var.prefix}-${replace(each.key, "_", "-")}", Role = each.key }
}
