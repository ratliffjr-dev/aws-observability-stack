# Instance roles: no AWS keys on any server, and SSM Session Manager instead of SSH
data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "monitor" {
  name               = "obs-monitor"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
}

resource "aws_iam_role" "target" {
  name               = "obs-target"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
}

resource "aws_iam_role_policy_attachment" "ssm" {
  for_each   = { monitor = aws_iam_role.monitor.name, target = aws_iam_role.target.name }
  role       = each.value
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# Least privilege: the monitor may publish to this one topic and read this one parameter
data "aws_iam_policy_document" "monitor" {
  statement {
    sid       = "PublishAlerts"
    actions   = ["sns:Publish"]
    resources = [aws_sns_topic.alerts.arn]
  }
  statement {
    sid       = "ReadGrafanaPassword"
    actions   = ["ssm:GetParameter"]
    resources = [aws_ssm_parameter.grafana_admin_password.arn]
  }
}

resource "aws_iam_role_policy" "monitor" {
  name   = "obs-monitor"
  role   = aws_iam_role.monitor.id
  policy = data.aws_iam_policy_document.monitor.json
}

resource "aws_iam_instance_profile" "monitor" {
  name = "obs-monitor"
  role = aws_iam_role.monitor.name
}

resource "aws_iam_instance_profile" "target" {
  name = "obs-target"
  role = aws_iam_role.target.name
}
