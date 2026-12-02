# 🟢 dev: efímero, se destruye al cerrar cada sesión del lab (destroy.yml).
environment = "dev"

# networking
vpc_cidr                = "10.10.0.0/16"
public_subnet_cidrs     = ["10.10.1.0/24", "10.10.2.0/24", "10.10.3.0/24"]
app_subnet_cidrs        = ["10.10.11.0/24", "10.10.12.0/24", "10.10.13.0/24"]
data_subnet_cidrs       = ["10.10.21.0/24", "10.10.22.0/24", "10.10.23.0/24"]
enable_secrets_endpoint = false # el endpoint cobra por hora; dev lee el secreto por el NAT

# compute
instance_type = "t3.micro"
asg_min       = 1
asg_desired   = 1
asg_max       = 4  # temporal para la demo de escalado (antes 2)
cpu_target    = 40 # temporal para la demo: escala antes (antes 70)

# database
db_instance_class        = "db.t3.micro"
db_backup_retention_days = 0
db_deletion_protection   = false
db_skip_final_snapshot   = true

# Temporales (se pasan igual a security y compute)
enable_poc         = true # Fase 2 y migración; false al terminar
poc_ssh_cidrs      = []   # ["<tu-ip>/32"] para el mysqldump
enable_load_tester = false
