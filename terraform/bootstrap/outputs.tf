output "bucket_name" {
  description = "Nombre del bucket del estado. Se pasa a terraform init con -backend-config=\"bucket=...\"."
  value       = aws_s3_bucket.state.id
}

output "bucket_arn" {
  description = "ARN del bucket del estado."
  value       = aws_s3_bucket.state.arn
}

output "region" {
  description = "Región del bucket."
  value       = var.region
}
