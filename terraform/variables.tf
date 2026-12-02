# =============================================================================
# Variables que cambian entre ambientes. Los valores viven en dev.tfvars y
# prod.tfvars; las validaciones finas están en cada módulo.
# =============================================================================

# --- Generales -----------------------------------------------------------------

variable "environment" {
  description = "Ambiente: dev o prod. Prefijo de nombres (xyz-<environment>-<recurso>) y tag Environment."
  type        = string

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment debe ser \"dev\" o \"prod\"."
  }
}

variable "region" {
  description = "Región de AWS. La app tiene us-east-1 fijo (config.js)."
  type        = string
  default     = "us-east-1"
}

# --- networking ------------------------------------------------------------------

variable "vpc_cidr" {
  description = "CIDR de la VPC. dev 10.10.0.0/16 · prod 10.20.0.0/16."
  type        = string
}

variable "azs" {
  description = "AZ en orden. La primera aloja el NAT, la POC, el generador de carga y RDS (private 4)."
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b", "us-east-1c"]
}

variable "public_subnet_cidrs" {
  description = "CIDRs de public 1–3."
  type        = list(string)
}

variable "app_subnet_cidrs" {
  description = "CIDRs de private 1–3 (App Server)."
  type        = list(string)
}

variable "data_subnet_cidrs" {
  description = "CIDRs de private 4–6 (RDS)."
  type        = list(string)
}

variable "enable_secrets_endpoint" {
  description = "VPC Endpoint de Secrets Manager. dev false (usa el NAT) · prod true."
  type        = bool
  default     = false
}

# --- security + compute -------------------------------------------------------------

variable "app_port" {
  description = "Puerto de la app. Se pasa igual a security (reglas) y compute (Target Group y user_data)."
  type        = number
  default     = 80
}

variable "enable_poc" {
  description = "EC2 POC de la Fase 2 + poc-sg + regla temporal hacia db-sg. Se pasa igual a security y compute."
  type        = bool
  default     = false
}

variable "poc_ssh_cidrs" {
  description = "CIDRs con SSH a la POC para la migración (tu IP/32). [] = sin SSH."
  type        = list(string)
  default     = []
}

variable "enable_load_tester" {
  description = "Generador de carga de la Fase 4 + load-tester-sg. Se pasa igual a security y compute."
  type        = bool
  default     = false
}

variable "load_tester_ssh_cidrs" {
  description = "CIDRs con SSH al generador de carga (tu IP/32). [] = sin SSH."
  type        = list(string)
  default     = []
}

variable "load_test" {
  description = "Parámetros de loadtest. Ver el README de compute."
  type = object({
    rps              = optional(number, 1000)
    concurrency      = optional(number, 500)
    duration_seconds = optional(number, 600)
    path             = optional(string, "/")
  })
  default = {}
}

# --- compute -------------------------------------------------------------------------

variable "instance_type" {
  description = "Tipo de instancia del App Server."
  type        = string
  default     = "t3.micro"
}

variable "asg_min" {
  description = "Mínimo de instancias del ASG."
  type        = number
}

variable "asg_desired" {
  description = "Instancias deseadas al crear el ASG."
  type        = number
}

variable "asg_max" {
  description = "Máximo de instancias del ASG."
  type        = number
}

variable "cpu_target" {
  description = "CPU promedio (%) del target tracking."
  type        = number
}

variable "health_check_path" {
  description = "Ruta del health check del Target Group."
  type        = string
  default     = "/"
}

# --- database ------------------------------------------------------------------------

variable "db_instance_class" {
  description = "Clase de la instancia RDS."
  type        = string
  default     = "db.t3.micro"
}

variable "db_backup_retention_days" {
  description = "Días de respaldo automático. dev 0 · prod 7."
  type        = number
}

variable "db_deletion_protection" {
  description = "Protección contra borrado de RDS. dev false · prod true."
  type        = bool
}

variable "db_skip_final_snapshot" {
  description = "Omitir el snapshot final al destruir. dev true · prod false."
  type        = bool
}
