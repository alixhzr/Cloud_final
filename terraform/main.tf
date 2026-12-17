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
