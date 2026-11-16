# Free Tier EC2 + ALB

Terraform for a free-tier observability EC2 instance, extended with an internet-facing Application Load Balancer.

## What It Does

- Reuses an existing EC2 instance
- Reuses an existing SSH key pair
- Creates an ALB security group
- Creates an ALB across the default VPC subnets in the selected AWS region
- Creates an HTTPS target group on backend port `443`
- Creates an HTTP listener on ALB port `80`

The target instance already serves content over HTTPS, so the ALB forwards to port `443` on the instance.

## Current Output

- ALB DNS: produced as Terraform output after apply
- URL: produced as Terraform output after apply

## Apply

```bash
terraform init
terraform plan -var 'key_name=your-existing-keypair'
terraform apply -var 'key_name=your-existing-keypair'
```

## Notes

- This repo copy intentionally excludes local `terraform.tfstate`.
- The live workspace copy used for deployment is under `infra/free-tier-ec2/`.
