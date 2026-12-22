# One SNS topic for everything: Alertmanager (Prometheus alerts) and CloudWatch both publish here
resource "aws_sns_topic" "alerts" {
  name = "obs-alerts"
}

resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

# "Monitor the monitor": CloudWatch watches monitor-01 from outside, so you hear about it
# even when Prometheus itself is the thing that's down.
resource "aws_cloudwatch_metric_alarm" "monitor_cpu" {
  alarm_name          = "obs-monitor-01-high-cpu"
  alarm_description   = "monitor-01 CPU above 90% for 5 minutes. Runbook: docs/runbooks.md#cloudwatch-monitor-01-high-cpu"
  namespace           = "AWS/EC2"
  metric_name         = "CPUUtilization"
  dimensions          = { InstanceId = aws_instance.monitor.id }
  statistic           = "Average"
  period              = 300
  evaluation_periods  = 1
  threshold           = 90
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]
}

resource "aws_cloudwatch_metric_alarm" "status_check" {
  for_each = { "monitor-01" = aws_instance.monitor.id, "target-01" = aws_instance.target.id }

  alarm_name          = "obs-${each.key}-status-check-failed"
  alarm_description   = "${each.key} failed its EC2 status checks for 2 minutes. Runbook: docs/runbooks.md#cloudwatch-status-check-failed"
  namespace           = "AWS/EC2"
  metric_name         = "StatusCheckFailed"
  dimensions          = { InstanceId = each.value }
  statistic           = "Maximum"
  period              = 60
  evaluation_periods  = 2
  threshold           = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "missing"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]
}
