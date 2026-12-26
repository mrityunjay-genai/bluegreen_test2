# ALB Module Outputs

output "alb_dns_name" {
  value       = aws_lb.main.dns_name
  description = "ALB DNS name"
}

output "alb_name" {
  value       = aws_lb.main.name
  description = "ALB name"
}

output "blue_target_group_arn" {
  value       = aws_lb_target_group.blue.arn
  description = "Blue target group ARN (production)"
}

output "green_target_group_arn" {
  value       = aws_lb_target_group.green.arn
  description = "Green target group ARN (test)"
}

output "prod_listener_arn" {
  value       = aws_lb_listener.prod.arn
  description = "Production listener ARN"
}

output "test_listener_arn" {
  value       = aws_lb_listener.test.arn
  description = "Test listener ARN"
}
