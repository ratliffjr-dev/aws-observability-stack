data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

# Grafana admin password: generated, stored encrypted in SSM, fetched by the monitor at boot
resource "random_password" "grafana" {
  length  = 24
  special = false
}

resource "aws_ssm_parameter" "grafana_admin_password" {
  name  = "/aws-observability-stack/grafana-admin-password"
  type  = "SecureString"
  value = random_password.grafana.result
}

resource "aws_instance" "target" {
  ami                         = data.aws_ssm_parameter.al2023.value
  instance_type               = var.instance_type
  subnet_id                   = local.subnet_id
  vpc_security_group_ids      = [aws_security_group.target.id]
  iam_instance_profile        = aws_iam_instance_profile.target.name
  associate_public_ip_address = true # outbound internet in the default VPC; no inbound from the internet

  metadata_options {
    http_tokens                 = "required" # IMDSv2 only
    http_put_response_hop_limit = 2
  }

  root_block_device {
    volume_size = 8
    volume_type = "gp3"
    encrypted   = true
  }

  user_data                   = templatefile("${path.module}/templates/target.sh.tftpl", { app_image = var.app_image })
  user_data_replace_on_change = true

  tags = { Name = "target-01", Role = "app-server" }
}

resource "aws_instance" "monitor" {
  ami                         = data.aws_ssm_parameter.al2023.value
  instance_type               = var.instance_type
  subnet_id                   = local.subnet_id
  vpc_security_group_ids      = [aws_security_group.monitor.id]
  iam_instance_profile        = aws_iam_instance_profile.monitor.name
  associate_public_ip_address = true

  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 2 # lets containers (Alertmanager) use the instance role
  }

  root_block_device {
    volume_size = 10
    volume_type = "gp3"
    encrypted   = true
  }

  user_data = templatefile("${path.module}/templates/monitor.sh.tftpl", {
    repo_url      = var.repo_url
    repo_branch   = var.repo_branch
    target_ip     = aws_instance.target.private_ip
    sns_topic_arn = aws_sns_topic.alerts.arn
    aws_region    = var.aws_region
    grafana_param = aws_ssm_parameter.grafana_admin_password.name
  })
  user_data_replace_on_change = true

  tags = { Name = "monitor-01", Role = "monitoring" }
}
