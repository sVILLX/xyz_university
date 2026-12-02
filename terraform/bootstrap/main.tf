# =============================================================================
# Bootstrap: bucket S3 del estado remoto. Se aplica UNA vez por cuenta, a mano
# y con estado local (no se sube al repo):
#
#   cd terraform/bootstrap && terraform init && terraform apply
#
# El nombre es xyz-university-tfstate-<account_id>: así es único en S3 y el
# pipeline lo calcula solo con `aws sts get-caller-identity`, sin guardar el
# ID de la cuenta en el repo (que es público).
# Bloqueo del estado: use_lockfile = true en los .tfbackend (nativo de S3).
#
# Requiere la AWS CLI con las credenciales del lab en la terminal, p. ej.:
#   export AWS_PROFILE=<perfil-del-lab>
# =============================================================================

terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0, < 7.0"
    }
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = "xyz-university"
      Component = "bootstrap"
      ManagedBy = "terraform"
    }
  }
}

data "aws_caller_identity" "current" {}

locals {
  bucket_name = "${var.bucket_prefix}-${data.aws_caller_identity.current.account_id}"
}

# El bucket se crea con la AWS CLI y no con aws_s3_bucket: ese recurso lee
# siempre la configuración de Object Lock (s3:GetBucketObjectLockConfiguration),
# y el Learner Lab la prohíbe con una SCP (AccessDenied por "explicit deny").
# El script es idempotente: si el bucket ya existe no hace nada.
#
# Al destruir NO se borra el bucket (no hay provisioner de destroy): el estado
# guarda la contraseña de RDS y todo lo que Terraform sabe.
resource "terraform_data" "bucket" {
  input = local.bucket_name

  provisioner "local-exec" {
    interpreter = ["/bin/bash", "-c"]
    environment = {
      BUCKET = local.bucket_name
      REGION = var.region
    }
    command = <<-EOT
      set -euo pipefail
      if aws s3api head-bucket --bucket "$BUCKET" --region "$REGION" 2>/dev/null; then
        echo "El bucket $BUCKET ya existe"
      else
        # us-east-1 no acepta LocationConstraint.
        if [ "$REGION" = "us-east-1" ]; then
          aws s3api create-bucket --bucket "$BUCKET" --region "$REGION"
        else
          aws s3api create-bucket --bucket "$BUCKET" --region "$REGION" \
            --create-bucket-configuration LocationConstraint="$REGION"
        fi
        aws s3api wait bucket-exists --bucket "$BUCKET" --region "$REGION"
      fi
      aws s3api put-bucket-tagging --bucket "$BUCKET" --region "$REGION" --tagging \
        'TagSet=[{Key=Name,Value='"$BUCKET"'},{Key=Project,Value=xyz-university},{Key=Component,Value=bootstrap},{Key=ManagedBy,Value=terraform}]'
    EOT
  }
}

locals {
  # Referenciar el output (y no local.bucket_name) hace que todo lo de abajo
  # espere a que el bucket exista.
  bucket     = terraform_data.bucket.output
  bucket_arn = "arn:aws:s3:::${terraform_data.bucket.output}"
}

resource "aws_s3_bucket_versioning" "state" {
  bucket = local.bucket

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "state" {
  bucket = local.bucket

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "state" {
  bucket = local.bucket

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "state" {
  bucket = local.bucket

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Rechaza cualquier acceso sin TLS.
resource "aws_s3_bucket_policy" "state" {
  bucket = local.bucket

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "DenyInsecureTransport"
      Effect    = "Deny"
      Principal = "*"
      Action    = "s3:*"
      Resource  = [local.bucket_arn, "${local.bucket_arn}/*"]
      Condition = { Bool = { "aws:SecureTransport" = "false" } }
    }]
  })

  depends_on = [aws_s3_bucket_public_access_block.state]
}

# Las versiones viejas del estado se guardan 90 días (para recuperar un estado
# roto) y luego se borran para no acumular costo.
resource "aws_s3_bucket_lifecycle_configuration" "state" {
  bucket = local.bucket

  rule {
    id     = "versiones-viejas-del-estado"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days = var.noncurrent_version_days
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }

  depends_on = [aws_s3_bucket_versioning.state]
}

# La primera versión del bootstrap usaba aws_s3_bucket (falló por la SCP del
# lab, pero alcanzó a crear el bucket). Esto lo saca del estado SIN borrarlo
# de AWS; desde ahora el bucket lo administra terraform_data.bucket.
removed {
  from = aws_s3_bucket.state

  lifecycle {
    destroy = false
  }
}
