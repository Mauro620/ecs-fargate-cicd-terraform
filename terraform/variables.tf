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

variable "azs" {
  description = "Las dos zonas de disponibilidad del despliegue"
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b"]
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

variable "cpu_target" {
  description = "CPU promedio objetivo (%) del Auto Scaling"
  type        = number
  default     = 30
}

variable "domain_name" {
  description = "Dominio externo (CNAME creado a mano en el proveedor DNS)"
  type        = string
  default     = "finalcomputacion.kiboagenda.com"
}

variable "github_repository" {
  description = "Repositorio de GitHub en formato owner/repo"
  type        = string
  default     = "Mauro620/ecs-fargate-cicd-terraform"
}

variable "github_branch" {
  description = "Rama que dispara el pipeline"
  type        = string
  default     = "main"
}
