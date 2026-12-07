variable "project_id" {
  description = "ID del proyecto de Google Cloud"
  type        = string
}

variable "region" {
  description = "Región donde se despliega todo"
  type        = string
  default     = "us-central1"
}

variable "evaluator_email" {
  description = "Cuenta del evaluador (sección 5 del enunciado)"
  type        = string
  default     = "vdrestrepot@unal.edu.co"
}

variable "secrets_version" {
  description = "Súbelo en 1 para rotar la contraseña de la base de datos y el secreto compartido"
  type        = number
  default     = 1
}
