# Backend parcial: la ubicación del estado se completa en `terraform init`.
#   - key, region, encrypt, use_lockfile → dev.s3.tfbackend / prod.s3.tfbackend
#   - bucket → -backend-config="bucket=xyz-university-tfstate-<account_id>"
#     (lo crea bootstrap/; el pipeline calcula el nombre con sts).
terraform {
  backend "s3" {}
}
