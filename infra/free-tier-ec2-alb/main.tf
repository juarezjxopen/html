provider "aws" {
  region = var.aws_region
}

data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-kernel-6.1-x86_64"]
  }
}

data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "vpc" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

resource "aws_security_group" "instance" {
  name        = "free-tier-ec2-sg"
  description = "SSH only"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  lifecycle {
    ignore_changes = [ingress]
  }
}

resource "aws_sns_topic" "alarm_topic" {
  name = "free-tier-alarms"
}

resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alarm_topic.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

resource "aws_iam_role" "cw_agent" {
  name               = "free-tier-cw-agent-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_trust.json
}

data "aws_iam_policy_document" "ec2_trust" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role_policy_attachment" "cw_agent" {
  role       = aws_iam_role.cw_agent.name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
}

resource "aws_iam_instance_profile" "cw_agent" {
  name = "free-tier-cw-agent-profile"
  role = aws_iam_role.cw_agent.name
}

locals {
  cw_agent_config = jsonencode({
    metrics = {
      namespace = "CWAgent"
      metrics_collected = {
        cpu = {
          measurement = ["usage_active"]
          totalcpu    = true
        }
        mem = {
          measurement = ["mem_used_percent", "mem_available"]
        }
        disk = {
          resources   = ["/"]
          measurement = ["used_percent", "inodes_used_percent", "disk_used", "disk_total"]
        }
        swap = {
          measurement = ["swap_used_percent"]
        }
      }
    }
  })

  alarm_defs = [
    { name = "CPUHigh80", metric = "CPUUtilization", namespace = "AWS/EC2", threshold = 80, operator = "GreaterThanOrEqualToThreshold", statistic = "Average", period = 60 },
    { name = "CPUHigh95", metric = "CPUUtilization", namespace = "AWS/EC2", threshold = 95, operator = "GreaterThanOrEqualToThreshold", statistic = "Average", period = 60 },
    { name = "CPULow5", metric = "CPUUtilization", namespace = "AWS/EC2", threshold = 5, operator = "LessThanOrEqualToThreshold", statistic = "Average", period = 300 },
    { name = "StatusCheckFailed", metric = "StatusCheckFailed", namespace = "AWS/EC2", threshold = 1, operator = "GreaterThanOrEqualToThreshold", statistic = "Maximum", period = 60 },
    { name = "MemUsed80", metric = "mem_used_percent", namespace = "CWAgent", threshold = 80, operator = "GreaterThanOrEqualToThreshold", statistic = "Average", period = 60 },
    { name = "MemUsed90", metric = "mem_used_percent", namespace = "CWAgent", threshold = 90, operator = "GreaterThanOrEqualToThreshold", statistic = "Average", period = 60 },
    { name = "DiskUsed80", metric = "used_percent", namespace = "CWAgent", threshold = 80, operator = "GreaterThanOrEqualToThreshold", statistic = "Average", period = 300 },
    { name = "DiskUsed90", metric = "used_percent", namespace = "CWAgent", threshold = 90, operator = "GreaterThanOrEqualToThreshold", statistic = "Average", period = 300 },
    { name = "DiskInodes80", metric = "inodes_used_percent", namespace = "CWAgent", threshold = 80, operator = "GreaterThanOrEqualToThreshold", statistic = "Average", period = 300 },
    { name = "SwapUsed25", metric = "swap_used_percent", namespace = "CWAgent", threshold = 25, operator = "GreaterThanOrEqualToThreshold", statistic = "Average", period = 300 }
  ]
}

resource "aws_instance" "free_tier" {
  ami                    = data.aws_ami.al2023.id
  instance_type          = var.instance_type
  key_name               = var.key_name
  vpc_security_group_ids = [aws_security_group.instance.id]
  iam_instance_profile   = aws_iam_instance_profile.cw_agent.name

  user_data = <<-EOT
              #!/bin/bash
              dnf install -y amazon-cloudwatch-agent
              cat <<'JSON' >/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json
              ${local.cw_agent_config}
              JSON
              /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
                -a fetch-config -m ec2 -c file:/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json -s
              EOT

  root_block_device {
    volume_size = 30
    volume_type = "gp3"
  }

  tags = {
    Name = "free-tier-observability"
  }

  lifecycle {
    # The instance has been tuned out-of-band; avoid disruptive reconciliation
    # while we manage adjacent infrastructure from Terraform.
    ignore_changes = [
      ami,
      cpu_options,
      instance_type,
      security_groups,
      vpc_security_group_ids,
    ]
  }
}

locals {
  alarm_actions = [aws_sns_topic.alarm_topic.arn]
}

resource "aws_cloudwatch_metric_alarm" "alarms" {
  for_each            = { for alarm in local.alarm_defs : alarm.name => alarm }
  alarm_name          = "free-tier-${each.value.name}"
  comparison_operator = each.value.operator
  evaluation_periods  = 3
  datapoints_to_alarm = 3
  threshold           = each.value.threshold
  metric_name         = each.value.metric
  namespace           = each.value.namespace
  statistic           = each.value.statistic
  period              = each.value.period
  treat_missing_data  = "breaching"
  alarm_actions       = local.alarm_actions

  dimensions = each.value.namespace == "AWS/EC2" ? {
    InstanceId = aws_instance.free_tier.id
    } : {
    InstanceId = aws_instance.free_tier.id
    path       = "/"
  }
}

resource "aws_security_group" "alb" {
  name        = "free-tier-alb-sg"
  description = "HTTP/HTTPS access to the ALB"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_lb" "free_tier" {
  name               = "free-tier-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = data.aws_subnets.vpc.ids
}

resource "aws_lb_target_group" "free_tier_https" {
  name        = "free-tier-https"
  port        = 443
  protocol    = "HTTPS"
  target_type = "instance"
  vpc_id      = data.aws_vpc.default.id

  health_check {
    enabled             = true
    healthy_threshold   = 2
    unhealthy_threshold = 2
    interval            = 30
    timeout             = 5
    matcher             = "200"
    path                = "/"
    port                = "traffic-port"
    protocol            = "HTTPS"
  }
}

resource "aws_lb_target_group_attachment" "free_tier" {
  target_group_arn = aws_lb_target_group.free_tier_https.arn
  target_id        = aws_instance.free_tier.id
  port             = 443
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.free_tier.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.free_tier_https.arn
  }
}

output "instance_id" {
  value = aws_instance.free_tier.id
}

output "public_ip" {
  value = aws_instance.free_tier.public_ip
}

output "alb_dns_name" {
  value = aws_lb.free_tier.dns_name
}

output "alb_http_url" {
  value = "http://${aws_lb.free_tier.dns_name}"
}
