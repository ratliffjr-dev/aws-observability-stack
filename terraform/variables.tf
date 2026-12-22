variable "aws_region" {
  description = "AWS region to deploy into"
  type        = string
  default     = "us-east-1"
}

variable "alert_email" {
  description = "Email that receives alerts (SNS asks you to confirm it once)"
  type        = string
}

variable "app_image" {
  description = "Backend image to run on target-01, e.g. eazayydev/k8s-app-backend:v1.0.6"
  type        = string
}

variable "instance_type" {
  description = "EC2 size for both servers (free-tier eligible by default)"
  type        = string
  default     = "t3.micro"
}

variable "allowed_cidr" {
  description = "CIDR allowed to open Grafana/Prometheus/Alertmanager. Empty = auto-detect your current public IP."
  type        = string
  default     = ""
}

variable "repo_url" {
  description = "Public repo the monitor clones its config from"
  type        = string
  default     = "https://github.com/ratliffjr-dev/aws-observability-stack.git"
}

variable "repo_branch" {
  description = "Branch of repo_url to deploy"
  type        = string
  default     = "main"
}
