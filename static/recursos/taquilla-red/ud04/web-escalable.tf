# UD04 · Prácticas 4.1 y 4.2: balanceador de aplicación con reglas y grupo de autoescalado.
# Va junto a main.tf y seguridad.tf de la UD01 (usa module.red, los grupos alb y web
# y data.aws_ami.debian). La capa de aplicación necesita salida por NAT (UD03).

variable "tipo_instancia" {
  description = "Tipo de los servidores web (escalado vertical: práctica 4.3)"
  type        = string
  default     = "t3.micro"
}

# --- Plantilla de lanzamiento ----------------------------------------------
resource "aws_launch_template" "web" {
  name_prefix   = "ta-${var.alumno}-web-"
  image_id      = data.aws_ami.debian.id
  instance_type = var.tipo_instancia
  user_data     = filebase64("${path.module}/web.sh")

  vpc_security_group_ids = [aws_security_group.web.id]
  iam_instance_profile {
    name = "LabInstanceProfile"
  }
  metadata_options {
    http_tokens = "required" # solo IMDSv2
  }
  tag_specifications {
    resource_type = "instance"
    tags          = { Name = "ta-${var.alumno}-web" }
  }
}

# --- Balanceador de aplicación ---------------------------------------------
resource "aws_lb" "web" {
  name               = "ta-${var.alumno}-alb"
  load_balancer_type = "application"
  internal           = false
  security_groups    = [aws_security_group.alb.id]
  subnets            = module.red.subredes["publica"]
  drop_invalid_header_fields = true
}

resource "aws_lb_target_group" "web" {
  name                 = "ta-${var.alumno}-tg-web"
  port                 = 80
  protocol             = "HTTP"
  vpc_id               = module.red.vpc_id
  deregistration_delay = 30
  health_check {
    path                = "/salud"
    matcher             = "200"
    interval            = 10
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }
  stickiness {
    type    = "lb_cookie"
    enabled = false # actívalo en el paso de sesiones persistentes
  }
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.web.arn
  port              = 80
  protocol          = "HTTP"
  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.web.arn
  }
}

# Regla 10: la zona de administración no se publica
resource "aws_lb_listener_rule" "admin" {
  listener_arn = aws_lb_listener.http.arn
  priority     = 10
  condition {
    path_pattern {
      values = ["/admin", "/admin/*"]
    }
  }
  action {
    type = "fixed-response"
    fixed_response {
      content_type = "text/plain"
      message_body = "Acceso no permitido\n"
      status_code  = "403"
    }
  }
}

# Regla 20: la ruta antigua de venta redirige a la nueva
resource "aws_lb_listener_rule" "venta_antigua" {
  listener_arn = aws_lb_listener.http.arn
  priority     = 20
  condition {
    path_pattern {
      values = ["/venta/*"]
    }
  }
  action {
    type = "redirect"
    redirect {
      path        = "/entradas/"
      status_code = "HTTP_301"
    }
  }
}

# --- Grupo de autoescalado -------------------------------------------------
resource "aws_autoscaling_group" "web" {
  name                      = "ta-${var.alumno}-asg-web"
  min_size                  = 2
  desired_capacity          = 2
  max_size                  = 4 # el laboratorio limita las instancias simultáneas
  vpc_zone_identifier       = module.red.subredes["app"]
  target_group_arns         = [aws_lb_target_group.web.arn]
  health_check_type         = "ELB"
  health_check_grace_period = 120

  launch_template {
    id      = aws_launch_template.web.id
    version = aws_launch_template.web.latest_version
  }

  instance_refresh {
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = 50
    }
  }
}

# Seguimiento de objetivo: mantener la CPU media alrededor del 50 %
resource "aws_autoscaling_policy" "cpu" {
  name                   = "ta-${var.alumno}-cpu-50"
  autoscaling_group_name = aws_autoscaling_group.web.name
  policy_type            = "TargetTrackingScaling"
  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }
    target_value = 50
  }
}

output "url_alb" {
  value = "http://${aws_lb.web.dns_name}"
}
