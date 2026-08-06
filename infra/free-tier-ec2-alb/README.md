# Free Tier EC2 + ALB

Terraform for the `free-tier-observability` EC2 instance in AWS account `664251210390` (`us-east-2`), extended with an internet-facing Application Load Balancer.

## What It Does

- Reuses the existing EC2 instance `i-0819f57cf5b6d8c85`
- Reuses the existing key pair `openclaw-mini-key`
- Creates an ALB security group
- Creates an ALB across the default VPC subnets in `us-east-2`
- Creates an HTTPS target group on backend port `443`
- Creates an HTTP listener on ALB port `80`

The target instance already serves content over HTTPS, so the ALB forwards to port `443` on the instance.

## Current Output

- ALB DNS: `free-tier-alb-1709022302.us-east-2.elb.amazonaws.com`
- URL: `http://free-tier-alb-1709022302.us-east-2.elb.amazonaws.com`

## Apply

```bash
terraform init
terraform plan -var 'key_name=openclaw-mini-key'
terraform apply -var 'key_name=openclaw-mini-key'
```

## Notes

- This repo copy intentionally excludes local `terraform.tfstate`.
- The live workspace copy used for deployment is under `infra/free-tier-ec2/`.
