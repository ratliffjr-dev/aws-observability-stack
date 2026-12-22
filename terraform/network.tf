# Default VPC, in an AZ that actually offers the chosen instance type
data "aws_vpc" "default" {
  default = true
}

data "aws_ec2_instance_type_offerings" "available" {
  location_type = "availability-zone"
  filter {
    name   = "instance-type"
    values = [var.instance_type]
  }
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
  filter {
    name   = "availability-zone"
    values = data.aws_ec2_instance_type_offerings.available.locations
  }
}

# Your current public IP, so the dashboards are reachable only from you
data "http" "my_ip" {
  url = "https://checkip.amazonaws.com"
}

locals {
  subnet_id = sort(data.aws_subnets.default.ids)[0]
  my_cidr   = var.allowed_cidr != "" ? var.allowed_cidr : "${chomp(data.http.my_ip.response_body)}/32"
}

resource "aws_security_group" "monitor" {
  name        = "obs-monitor"
  description = "monitor-01: dashboards reachable from the operator IP only"
  vpc_id      = data.aws_vpc.default.id

  dynamic "ingress" {
    for_each = { grafana = 3000, prometheus = 9090, alertmanager = 9093 }
    content {
      description = ingress.key
      from_port   = ingress.value
      to_port     = ingress.value
      protocol    = "tcp"
      cidr_blocks = [local.my_cidr]
    }
  }

  egress {
    description = "outbound for package installs, image pulls, SNS, SSM"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "target" {
  name        = "obs-target"
  description = "target-01: metrics reachable from monitor-01 only"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description     = "node-exporter"
    from_port       = 9100
    to_port         = 9100
    protocol        = "tcp"
    security_groups = [aws_security_group.monitor.id]
  }

  ingress {
    description     = "app /metrics"
    from_port       = 5000
    to_port         = 5000
    protocol        = "tcp"
    security_groups = [aws_security_group.monitor.id]
  }

  egress {
    description = "outbound for package installs, image pulls, SSM"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
