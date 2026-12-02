# --- Aplicación ----------------------------------------------------------------------

output "alb_url" {
  description = "URL de la aplicación. La usa smoke-test.sh."
  value       = module.compute.alb_url
}

output "alb_dns_name" {
  description = "DNS del ALB."
  value       = module.compute.alb_dns_name
}

output "asg_name" {
  description = "Auto Scaling Group (evidencias de escalado)."
  value       = module.compute.asg_name
}

output "target_group_arn" {
  description = "Target Group (aws elbv2 describe-target-health)."
  value       = module.compute.target_group_arn
}

# --- Base de datos ---------------------------------------------------------------

output "db_endpoint" {
  description = "Endpoint de RDS (migración)."
  value       = module.database.db_endpoint
}

output "db_name" {
  description = "Nombre de la base."
  value       = module.database.db_name
}

output "secret_name" {
  description = "Secreto con las credenciales de RDS."
  value       = module.database.secret_name
}

# --- Red ----------------------------------------------------------------------------

output "vpc_id" {
  description = "VPC del ambiente."
  value       = module.networking.vpc_id
}

output "nat_public_ip" {
  description = "IP con la que salen a internet las instancias privadas."
  value       = module.networking.nat_public_ip
}

# --- Temporales (null si están desactivados) ---------------------------------------

output "poc_public_ip" {
  description = "IP pública de la POC (Fase 2): http://<ip>."
  value       = module.compute.poc_public_ip
}

output "load_tester_public_ip" {
  description = "IP pública del generador de carga (SSH)."
  value       = module.compute.load_tester_public_ip
}
