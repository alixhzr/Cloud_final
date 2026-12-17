output "private_ips" {
  value = { for k, i in aws_instance.node : k => i.private_ip }
}

output "instance_ids" {
  value = { for k, i in aws_instance.node : k => i.id }
}
