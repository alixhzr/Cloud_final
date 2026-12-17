output "vpc_id" { value = module.network.vpc_id }
output "public_subnet_ids" { value = module.network.public_subnet_ids }
output "app_subnet_ids" { value = module.network.app_subnet_ids }
output "db_subnet_ids" { value = module.network.db_subnet_ids }
output "sg_ids" { value = module.network.sg_ids }
output "bucket_name" { value = module.storage.bucket_name }
output "secret_parameter_names" { value = module.secrets.parameter_names }
output "db_private_ips" { value = module.database.private_ips }
