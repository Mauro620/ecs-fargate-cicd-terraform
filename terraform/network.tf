# ─────────────────────────────────────────────────────────────
# Red: usamos la VPC por defecto de la cuenta.
# Crear una VPC propia no lo pide el enunciado y añade superficie
# de error el día de la sustentación.
# ─────────────────────────────────────────────────────────────

data "aws_vpc" "default" {
  default = true
}

# Subredes de las DOS AZ que elegimos explícitamente.
# No usamos todas las subredes de la VPC a propósito: en us-east-1
# existe la AZ us-east-1e, que no soporta Fargate, y una tarea que
# cayera ahí fallaría al arrancar sin un mensaje claro.
data "aws_subnets" "selected" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }

  filter {
    name   = "availability-zone"
    values = var.azs
  }
}

# ── Security Group del ALB ───────────────────────────────────
# Es la única puerta abierta a Internet de toda la arquitectura.
resource "aws_security_group" "alb" {
  name        = "${var.project}-alb-sg"
  description = "Permite HTTP desde Internet hacia el ALB"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "HTTP desde Internet"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Salida libre hacia las tareas"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "${var.project}-alb-sg" }
}

# ── Security Group de las tareas ─────────────────────────────
# El origen NO es un CIDR, es el Security Group del ALB.
# Así nadie puede alcanzar una tarea saltándose el balanceador,
# aunque conozca su IP. Es segmentación por identidad, no por red.
resource "aws_security_group" "tasks" {
  name        = "${var.project}-tasks-sg"
  description = "Permite HTTP unicamente desde el ALB"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description     = "HTTP solo desde el ALB"
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }

  # La salida es obligatoria: sin ella Fargate no puede descargar
  # la imagen de ECR ni enviar logs a CloudWatch, y la tarea
  # falla con CannotPullContainerError.
  egress {
    description = "Salida a ECR y CloudWatch Logs"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "${var.project}-tasks-sg" }
}
