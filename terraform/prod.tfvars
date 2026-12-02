# 🔴 prod: requiere aprobación manual en el environment de GitHub.
environment = "prod"

# networking
vpc_cidr                = "10.20.0.0/16"
public_subnet_cidrs     = ["10.20.1.0/24", "10.20.2.0/24", "10.20.3.0/24"]
app_subnet_cidrs        = ["10.20.11.0/24", "10.20.12.0/24", "10.20.13.0/24"]
data_subnet_cidrs       = ["10.20.21.0/24", "10.20.22.0/24", "10.20.23.0/24"]
enable_secrets_endpoint = true

# compute: cubre 3 AZ y picos
instance_type = "t3.micro"
asg_min       = 2
asg_desired   = 3
asg_max       = 6
cpu_target    = 50

# database
db_instance_class        = "db.t3.micro"
db_backup_retention_days = 7
db_deletion_protection   = true
db_skip_final_snapshot   = false

# Temporales: nunca en prod
enable_poc         = false
enable_load_tester = false
