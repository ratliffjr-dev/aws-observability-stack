output "grafana_url" {
  value = "http://${aws_instance.monitor.public_ip}:3000"
}

output "prometheus_url" {
  value = "http://${aws_instance.monitor.public_ip}:9090"
}

output "alertmanager_url" {
  value = "http://${aws_instance.monitor.public_ip}:9093"
}

output "grafana_admin_password" {
  value     = random_password.grafana.result
  sensitive = true # show it with: terraform output -raw grafana_admin_password
}

output "monitor_instance_id" {
  value = aws_instance.monitor.id
}

output "target_instance_id" {
  value = aws_instance.target.id
}

output "monitor_cpu_alarm_name" {
  value = aws_cloudwatch_metric_alarm.monitor_cpu.alarm_name
}

output "shell_into_monitor" {
  value = "aws ssm start-session --region ${var.aws_region} --target ${aws_instance.monitor.id}"
}
