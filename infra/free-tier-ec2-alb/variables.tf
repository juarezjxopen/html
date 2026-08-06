variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-2"
}

variable "instance_type" {
  description = "EC2 instance type (free-tier eligible)"
  type        = string
  default     = "t2.micro"
}

variable "key_name" {
  description = "Existing EC2 key pair name"
  type        = string
}

variable "alert_email" {
  description = "Email address to subscribe to the alarm SNS topic"
  type        = string
  default     = "juarezjxopen@gmail.com"
}
