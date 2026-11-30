# ─────────────────────────────────────────────────────────────
# NUMERAL 3 — Auto Scaling del servicio ECS
# ─────────────────────────────────────────────────────────────

resource "aws_appautoscaling_target" "ecs" {
  service_namespace  = "ecs"
  scalable_dimension = "ecs:service:DesiredCount"
  resource_id        = "service/${aws_ecs_cluster.main.name}/${aws_ecs_service.app.name}"
  min_capacity       = 2
  max_capacity       = 4
}

# Objetivo en 30% y no en 50% a proposito: con 2 tareas, si solo una
# se satura, el PROMEDIO del servicio ronda el 50%. Una politica en 50
# lo veria "en objetivo" y nunca escalaria durante la demostracion.
resource "aws_appautoscaling_policy" "cpu" {
  name               = "${var.project}-cpu-target"
  policy_type        = "TargetTrackingScaling"
  service_namespace  = aws_appautoscaling_target.ecs.service_namespace
  scalable_dimension = aws_appautoscaling_target.ecs.scalable_dimension
  resource_id        = aws_appautoscaling_target.ecs.resource_id

  target_tracking_scaling_policy_configuration {
    target_value = var.cpu_target

    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageCPUUtilization"
    }

    # Subir rapido, bajar despacio: evita oscilar al terminar la carga.
    scale_out_cooldown = 60
    scale_in_cooldown  = 300
  }
}
