# The ALB/listener are externally managed; this module owns only its target group and hostname rule.
data "aws_lb" "existing" {
  arn = var.existing_alb.arn
}

data "aws_lb_listener" "existing_https" {
  arn = var.existing_alb.https_listener_arn
}

# Registers Rails web tasks as IP targets and checks their health for the shared ALB.
resource "aws_lb_target_group" "scholarspace" {
  name        = "${var.site_prefix}-tg"
  port        = 3000
  protocol    = "HTTP"
  vpc_id      = local.vpc_id
  target_type = "ip"

  health_check {
    healthy_threshold   = 2
    unhealthy_threshold = 2
    timeout             = 3
    interval            = 30
    path                = "/up"
    matcher             = "200"
  }

  tags = {
    Name = "${var.site_prefix}-target-group"
  }
}

# Routes the application hostname to Rails without changing the shared listener's default action.
resource "aws_lb_listener_rule" "scholarspace" {
  listener_arn = data.aws_lb_listener.existing_https.arn
  priority     = var.existing_alb.rule_priority

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.scholarspace.arn
  }

  condition {
    host_header {
      values = [var.existing_alb.hostname]
    }
  }
}
