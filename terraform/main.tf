# =============================================================================
# Configuración raíz: conecta los 4 módulos. Dependencias en un solo sentido:
#   networking → security → database → compute
#   (security.endpoint_sg_id → networking es valor por valor, no hay ciclo)
#
#   cd terraform
#   terraform init -backend-config=dev.s3.tfbackend -backend-config="bucket=<bucket>"
#   terraform plan -var-file=dev.tfvars
# =============================================================================

module "networking" {
  source = "./networking"

  environment             = var.environment
  vpc_cidr                = var.vpc_cidr
  azs                     = var.azs
  public_subnet_cidrs     = var.public_subnet_cidrs
  app_subnet_cidrs        = var.app_subnet_cidrs
  data_subnet_cidrs       = var.data_subnet_cidrs
  enable_secrets_endpoint = var.enable_secrets_endpoint
  endpoint_sg_id          = module.security.endpoint_sg_id
}

module "security" {
  source = "./security"

  environment           = var.environment
  vpc_id                = module.networking.vpc_id
  app_port              = var.app_port
  enable_poc            = var.enable_poc
  poc_ssh_cidrs         = var.poc_ssh_cidrs
  enable_load_tester    = var.enable_load_tester
  load_tester_ssh_cidrs = var.load_tester_ssh_cidrs
}

module "database" {
  source = "./database"

  environment              = var.environment
  data_subnet_ids          = module.networking.data_subnet_ids
  db_sg_id                 = module.security.db_sg_id
  db_availability_zone     = var.azs[0] # private 4
  db_instance_class        = var.db_instance_class
  db_backup_retention_days = var.db_backup_retention_days
  db_deletion_protection   = var.db_deletion_protection
  db_skip_final_snapshot   = var.db_skip_final_snapshot
}

module "compute" {
  source = "./compute"

  environment = var.environment
  region      = var.region

  # networking
  vpc_id            = module.networking.vpc_id
  public_subnet_ids = module.networking.public_subnet_ids
  app_subnet_ids    = module.networking.app_subnet_ids

  # security
  alb_sg_id             = module.security.alb_sg_id
  app_sg_id             = module.security.app_sg_id
  poc_sg_id             = module.security.poc_sg_id
  load_tester_sg_id     = module.security.load_tester_sg_id
  instance_profile_name = module.security.instance_profile_name

  # database. El valor siempre es el nombre del secreto, pero la condición lo
  # hace depender de db_endpoint: el Launch Template (y por lo tanto el ASG) se
  # crea cuando RDS ya existe. Si no, en el primer apply las instancias
  # arrancarían ~10 min antes que la base, no pasarían el health check y el
  # ASG las reciclaría. Sin depends_on en el módulo, para no diferir sus data
  # sources (AMI) al apply.
  secret_name = module.database.db_endpoint != null ? module.database.secret_name : module.database.secret_name

  # Valores compartidos con security
  app_port           = var.app_port
  enable_poc         = var.enable_poc
  enable_load_tester = var.enable_load_tester

  # App Server y ASG
  instance_type     = var.instance_type
  health_check_path = var.health_check_path
  asg_min           = var.asg_min
  asg_desired       = var.asg_desired
  asg_max           = var.asg_max
  cpu_target        = var.cpu_target
  load_test         = var.load_test
}
