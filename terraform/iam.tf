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
