# TFLint para todo terraform/ (ci.yml: tflint --recursive --config .tflint.hcl).
config {
  # Revisa también lo que la raíz pasa a los módulos locales.
  call_module_type = "local"
}

plugin "terraform" {
  enabled = true
  preset  = "recommended"
}

plugin "aws" {
  enabled = true
  version = "0.50.0"
  source  = "github.com/terraform-linters/tflint-ruleset-aws"
}
