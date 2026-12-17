output "server_private_ip" {
  value = local.server_ip
}

output "node_ids" {
  value = { for k, i in aws_instance.node : k => i.id }
}
