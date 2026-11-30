# Pruebas de integración de la raíz: los 4 módulos conectados con mocks.
# Se corren una vez por ambiente con sus valores reales:
#   terraform test -var-file=dev.tfvars
#   terraform test -var-file=prod.tfvars

mock_provider "aws" {
  source = "./tests/mocks"
}

mock_provider "random" {}

run "los_cuatro_modulos_se_conectan" {
  command = apply

  assert {
    condition     = output.vpc_id == module.networking.vpc_id
    error_message = "Todo debe quedar en la VPC de networking."
  }

  assert {
    condition     = output.secret_name == "Mydbsecret" && output.db_endpoint != null
    error_message = "database debe exponer Mydbsecret (nombre fijo en la app) y el endpoint de RDS."
  }

  assert {
    condition     = startswith(output.alb_url, "http://") && output.asg_name != null
    error_message = "compute debe crear el ALB y el ASG."
  }

  assert {
    condition     = (module.security.poc_sg_id != null) == var.enable_poc && (output.poc_public_ip != null) == var.enable_poc
    error_message = "poc-sg y la EC2 POC deben existir juntos, según enable_poc."
  }

  assert {
    condition     = (module.security.load_tester_sg_id != null) == var.enable_load_tester
    error_message = "load-tester-sg debe existir solo con enable_load_tester."
  }

  assert {
    condition     = (module.networking.secrets_endpoint_id != null) == var.enable_secrets_endpoint
    error_message = "El VPC Endpoint debe existir solo con enable_secrets_endpoint."
  }
}

run "reglas_por_ambiente" {
  command = plan

  assert {
    condition     = var.environment == "dev" || (!var.enable_poc && !var.enable_load_tester && var.db_deletion_protection && !var.db_skip_final_snapshot && var.enable_secrets_endpoint)
    error_message = "prod: sin POC ni generador de carga, con deletion protection, snapshot final y VPC Endpoint."
  }

  assert {
    condition     = var.environment == "prod" || (!var.db_deletion_protection && var.db_skip_final_snapshot)
    error_message = "dev debe poder destruirse a diario (sin deletion protection ni snapshot final)."
  }

  assert {
    condition     = var.environment == "dev" || (var.asg_min >= 2 && var.asg_desired >= length(var.azs))
    error_message = "prod debe arrancar con una instancia por AZ y nunca bajar de 2."
  }
}
