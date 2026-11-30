output "ecr_repository_url" {
  description = "URL del repositorio de ECR"
  value       = aws_ecr_repository.app.repository_url
}

output "alb_dns_name" {
  description = "DNS publico del ALB. Es el valor del CNAME del dominio externo"
  value       = aws_lb.app.dns_name
}

output "app_url" {
  description = "URL directa para probar la aplicacion"
  value       = "http://${aws_lb.app.dns_name}"
}

output "cluster_name" {
  description = "Nombre del cluster ECS"
  value       = aws_ecs_cluster.main.name
}

output "service_name" {
  description = "Nombre del servicio ECS"
  value       = aws_ecs_service.app.name
}

output "dns_cname_target" {
  description = "Valor del CNAME a crear en el proveedor del dominio"
  value       = aws_lb.app.dns_name
}

output "app_domain_url" {
  description = "URL final de la aplicacion una vez creado el CNAME"
  value       = "http://${var.domain_name}"
}

output "codeconnections_arn" {
  description = "Conexion a GitHub. Nace PENDING: autorizar en la consola"
  value       = aws_codestarconnections_connection.github.arn
}

output "pipeline_name" {
  description = "Nombre del pipeline"
  value       = aws_codepipeline.app.name
}
