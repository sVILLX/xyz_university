provider "aws" {
  region = var.region

  # Llegan a todo lo que se crea, salvo instancias y volúmenes lanzados por el
  # Launch Template (compute los copia a mano).
  default_tags {
    tags = {
      Project     = "xyz-university"
      Environment = var.environment
      ManagedBy   = "terraform"
    }
  }
}
