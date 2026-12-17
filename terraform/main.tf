module "network" {
  source = "./modules/network"

  prefix              = var.resource_prefix
  vpc_cidr            = var.vpc_cidr
  public_subnet_cidrs = var.public_subnet_cidrs
  app_subnet_cidrs    = var.app_subnet_cidrs
  db_subnet_cidrs     = var.db_subnet_cidrs
  app_nodeport        = var.app_nodeport
}
