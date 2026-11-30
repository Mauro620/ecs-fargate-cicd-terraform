# ─────────────────────────────────────────────────────────────
# NUMERAL 1 — Cluster, Task Definition y Service
# ─────────────────────────────────────────────────────────────

resource "aws_cloudwatch_log_group" "app" {
  name              = "/ecs/${var.project}"
  retention_in_days = 7
}

# Con Fargate el cluster NO contiene maquinas: es una agrupacion
# logica de servicios y tareas. Por eso son cuatro lineas.
resource "aws_ecs_cluster" "main" {
  name = "${var.project}-cluster"

  setting {
    name  = "containerInsights"
    value = "disabled" # Container Insights tiene costo
  }

  tags = { Name = "${var.project}-cluster" }
}

resource "aws_ecs_cluster_capacity_providers" "main" {
  cluster_name       = aws_ecs_cluster.main.name
  capacity_providers = ["FARGATE"]

  default_capacity_provider_strategy {
    capacity_provider = "FARGATE"
    weight            = 1
  }
}

# La receta de la que salen las tareas. Cada cambio genera una
# REVISION nueva (:1, :2, :3). El pipeline del numeral 4 registra
# una revision por despliegue.
resource "aws_ecs_task_definition" "app" {
  family                   = "${var.project}-task"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc" # obligatorio en Fargate
  cpu                      = "256"    # 0.25 vCPU
  memory                   = "512"    # 512 MB
  execution_role_arn       = aws_iam_role.task_execution.arn

  # Task role: lo asume el PROCESO dentro del contenedor.
  # Es distinto del execution role, que lo usa el agente de ECS.
  # Aqui solo habilita ECS Exec (abrir el canal con SSM).
  task_role_arn = aws_iam_role.task.arn

  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = "X86_64"
  }

  container_definitions = jsonencode([
    {
      name      = "web"
      image     = "${aws_ecr_repository.app.repository_url}:${var.image_tag}"
      essential = true

      portMappings = [{
        containerPort = 80
        protocol      = "tcp"
      }]

      environment = [
        { name = "BUILD_TAG", value = var.image_tag }
      ]

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.app.name
          "awslogs-region"        = var.region
          "awslogs-stream-prefix" = "ecs"
        }
      }
    }
  ])
}

resource "aws_ecs_service" "app" {
  name            = "${var.project}-service"
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.app.arn
  desired_count   = var.desired_count
  launch_type     = "FARGATE"

  # Permite 'aws ecs execute-command' para entrar al contenedor y
  # generar carga real de CPU, que es lo que pide el enunciado.
  # Requiere platform version 1.4.0 o superior (LATEST ya lo es).
  enable_execute_command = true

  # Rolling deployment, requerido por el numeral 4.
  # 100/200 significa: nunca bajar de 2 tareas sanas, y poder
  # subir hasta 4 mientras dura el despliegue.
  deployment_controller { type = "ECS" }
  deployment_minimum_healthy_percent = 100
  deployment_maximum_percent         = 200

  # Tiempo de cortesia antes de evaluar la salud de una tarea
  # recien lanzada. Si fuera menor que el arranque de Apache,
  # el ASG entraria en un ciclo de crear y matar tareas.
  health_check_grace_period_seconds = 60

  network_configuration {
    subnets         = data.aws_subnets.selected.ids
    security_groups = [aws_security_group.tasks.id]

    # Necesario para alcanzar ECR sin NAT Gateway.
    # El SG de arriba impide que nadie llegue a la tarea salvo el ALB.
    assign_public_ip = true
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.app.arn
    container_name   = "web"
    container_port   = 80
  }

  # El listener debe existir antes de que el servicio intente
  # registrar tareas en el target group.
  depends_on = [aws_lb_listener.http]

  # El Auto Scaling del numeral 3 modifica desired_count en vivo.
  # Sin esto, el siguiente apply lo forzaria de vuelta a 2 y
  # desharia el escalado: Terraform y el autoscaler pelearian
  # por la misma perilla.
  # task_definition tambien se ignora: el pipeline (numeral 4) registra
  # una revision nueva en cada despliegue. Sin esto, el siguiente apply
  # volveria a la revision de Terraform y desharia el despliegue.
  lifecycle {
    ignore_changes = [desired_count, task_definition]
  }

  tags = { Name = "${var.project}-service" }
}
