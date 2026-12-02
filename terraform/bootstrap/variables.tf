variable "region" {
  description = "Región del bucket. La misma que la de la infraestructura (la app tiene us-east-1 fijo)."
  type        = string
  default     = "us-east-1"
}

variable "bucket_prefix" {
  description = "Prefijo del bucket. El nombre final es <bucket_prefix>-<account_id>; el pipeline usa el mismo valor."
  type        = string
  default     = "xyz-university-tfstate"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{2,49}$", var.bucket_prefix))
    error_message = "bucket_prefix debe tener de 3 a 50 caracteres: minúsculas, números y guiones."
  }
}

variable "noncurrent_version_days" {
  description = "Días que se guardan las versiones anteriores del estado antes de borrarse."
  type        = number
  default     = 90

  validation {
    condition     = var.noncurrent_version_days >= 1
    error_message = "noncurrent_version_days debe ser al menos 1."
  }
}
