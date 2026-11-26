output "ecr_repository_url" {
  description = "URL del repositorio de ECR"
  value       = aws_ecr_repository.app.repository_url
}