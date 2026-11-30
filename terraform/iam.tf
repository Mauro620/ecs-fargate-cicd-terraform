# ─────────────────────────────────────────────────────────────
# Execution role: NO lo usa tu aplicación.
# Lo usa el agente de ECS para dos cosas concretas:
#   1. descargar la imagen desde ECR
#   2. escribir los logs en CloudWatch
# Si tu app llamara a servicios de AWS, eso seria un task_role
# distinto. Aqui no hace falta.
# ─────────────────────────────────────────────────────────────

data "aws_iam_policy_document" "ecs_tasks_assume" {
  statement {
    sid     = "ECSTasksAssumeRole"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "task_execution" {
  name               = "${var.project}-task-execution"
  description        = "Permite a ECS descargar de ECR y escribir logs"
  assume_role_policy = data.aws_iam_policy_document.ecs_tasks_assume.json
}

resource "aws_iam_role_policy_attachment" "task_execution" {
  role       = aws_iam_role.task_execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}


# ─────────────────────────────────────────────────────────────
# Task role — necesario para ECS Exec
# Lo asume el PROCESO dentro del contenedor. Es distinto del
# execution role, que lo usa el agente de ECS para descargar la
# imagen y escribir logs. Reutilizamos el mismo documento de
# assume role porque el principal de confianza es el mismo.
# ─────────────────────────────────────────────────────────────

resource "aws_iam_role" "task" {
  name               = "${var.project}-task"
  description        = "Rol que asume el proceso dentro del contenedor"
  assume_role_policy = data.aws_iam_policy_document.ecs_tasks_assume.json
}

# Permisos minimos de ECS Exec: abrir el canal de Session Manager.
# No conceden acceso a ningun otro servicio de AWS.
data "aws_iam_policy_document" "ecs_exec" {
  statement {
    sid = "ECSExecSSMChannel"
    actions = [
      "ssmmessages:CreateControlChannel",
      "ssmmessages:CreateDataChannel",
      "ssmmessages:OpenControlChannel",
      "ssmmessages:OpenDataChannel",
    ]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "ecs_exec" {
  name   = "${var.project}-ecs-exec"
  role   = aws_iam_role.task.id
  policy = data.aws_iam_policy_document.ecs_exec.json
}
