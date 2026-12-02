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

resource "aws_s3_bucket" "state" {
  #checkov:skip=CKV_AWS_144:Sin replicación entre regiones: costo extra y el SPECS es de una sola región
  #checkov:skip=CKV_AWS_145:SSE-S3 (AES256) basta para la POC; una llave KMS propia cuesta extra
  #checkov:skip=CKV_AWS_18:Sin access logs: necesitarían otro bucket y no hay requisito
  #checkov:skip=CKV2_AWS_62:Sin notificaciones de eventos: nadie las consume
  bucket = local.bucket_name

  # El estado guarda la contraseña de RDS y todo lo que Terraform sabe:
  # nunca se borra por accidente (ni con terraform destroy).
  force_destroy = false

  lifecycle {
    prevent_destroy = true
  }

  tags = {
    Name = local.bucket_name
  }
}

resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "state" {
  bucket = aws_s3_bucket.state.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "state" {
  bucket = aws_s3_bucket.state.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "state" {
  bucket = aws_s3_bucket.state.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Rechaza cualquier acceso sin TLS.
resource "aws_s3_bucket_policy" "state" {
  bucket = aws_s3_bucket.state.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "DenyInsecureTransport"
      Effect    = "Deny"
      Principal = "*"
      Action    = "s3:*"
      Resource  = [aws_s3_bucket.state.arn, "${aws_s3_bucket.state.arn}/*"]
      Condition = { Bool = { "aws:SecureTransport" = "false" } }
    }]
  })

  depends_on = [aws_s3_bucket_public_access_block.state]
}

# Las versiones viejas del estado se guardan 90 días (para recuperar un estado
# roto) y luego se borran para no acumular costo.
resource "aws_s3_bucket_lifecycle_configuration" "state" {
  bucket = aws_s3_bucket.state.id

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
