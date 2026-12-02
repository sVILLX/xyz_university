output "bucket_name" {
  description = "Nombre del bucket del estado. Se pasa a terraform init con -backend-config=\"bucket=...\"."
  value       = terraform_data.bucket.output
}

output "bucket_arn" {
  description = "ARN del bucket del estado."
  value       = "arn:aws:s3:::${terraform_data.bucket.output}"
}

output "region" {
  description = "Región del bucket."
  value       = var.region
}
