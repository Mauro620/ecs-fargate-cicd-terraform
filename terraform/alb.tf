# ─────────────────────────────────────────────────────────────
# NUMERAL 2 — Application Load Balancer
# ─────────────────────────────────────────────────────────────

resource "aws_lb" "app" {
  name               = "${var.project}-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = data.aws_subnets.selected.ids

  # En produccion iria true. Lo dejamos en false para poder
  # destruir la infraestructura sin pasos manuales.
  enable_deletion_protection = false

  tags = { Name = "${var.project}-alb" }
}

# target_type = "ip" es OBLIGATORIO con Fargate.
# Cada tarea tiene su propia ENI con IP propia (network_mode awsvpc),
# asi que no hay instancia EC2 que registrar.
resource "aws_lb_target_group" "app" {
  name        = "${var.project}-tg"
  port        = 80
  protocol    = "HTTP"
  vpc_id      = data.aws_vpc.default.id
  target_type = "ip"

  health_check {
    enabled             = true
    path                = "/health"
    protocol            = "HTTP"
    matcher             = "200"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }

  # Tiempo que espera a que terminen las conexiones abiertas antes
  # de retirar una tarea. El valor por defecto son 300 s, que hacen
  # el escalado hacia abajo innecesariamente lento en una demo.
  deregistration_delay = 30

  tags = { Name = "${var.project}-tg" }
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.app.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }
}
