module "network" {
  source = "./modules/network"

  prefix              = var.resource_prefix
  vpc_cidr            = var.vpc_cidr
  public_subnet_cidrs = var.public_subnet_cidrs
  app_subnet_cidrs    = var.app_subnet_cidrs
  db_subnet_cidrs     = var.db_subnet_cidrs
  app_nodeport        = var.app_nodeport
}

module "storage" {
  source = "./modules/storage"

  prefix                = var.resource_prefix
  backup_retention_days = var.backup_retention_days
}

module "secrets" {
  source = "./modules/secrets"

  prefix              = var.resource_prefix
  password_min_length = var.password_min_length
}

module "database" {
  source = "./modules/database"

  prefix                  = var.resource_prefix
  region                  = var.region
  db_subnet_ids           = module.network.db_subnet_ids
  db_subnet_cidrs         = var.db_subnet_cidrs
  app_subnet_cidrs        = var.app_subnet_cidrs
  db_security_group_id    = module.network.sg_ids.db
  bucket_name             = module.storage.bucket_name
  clickhouse_required     = var.clickhouse_required
  password_min_length     = var.password_min_length
  password_require_symbol = var.password_require_symbol

  # the VMs read their passwords from SSM, so the parameters must exist first
  depends_on = [module.secrets]
}

module "cluster" {
  source                = "./modules/cluster"
  prefix                = var.resource_prefix
  app_subnet_ids        = module.network.app_subnet_ids
  app_subnet_cidrs      = var.app_subnet_cidrs
  app_security_group_id = module.network.sg_ids["app"]
  depends_on            = [module.secrets]
}
