variable "region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "project" {
  description = "Prefijo de nombre para todos los recursos"
  type        = string
  default     = "ecs-fargate-cicd"
}

variable "image_tag" {
  description = "Tag de la imagen de ECR a desplegar"
  type        = string
  default     = "latest"
}

variable "desired_count" {
  description = "Tareas deseadas (el enunciado pide 2)"
  type        = number
  default     = 2
}
