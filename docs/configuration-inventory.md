# Configuration Inventory

All unavailable values are pending configuration.

| Item | Status |
|---|---|
| AWS region | Pending administrator-approved configuration |
| AWS account ID | `868859238853` (provided for the approved sandbox; verify before applying) |
| Authorized participant | `participant17` (operator IAM user; confirm provisioning permissions) |
| GitHub repository | mk27mk27/servicedesk-pro |
| Bucket prefix | Pending globally unique approved suffix |
| HTTP client CIDR | `0.0.0.0/0` example (public HTTP); narrow if not intended |
| EC2 instance profile | Terraform creates `servicedesk-ec2-profile` with SSM and release-read permissions |
| Terraform version | 1.17.0 verified locally; CI pins 1.17.3 |
| Terraform state locking | Native S3 lockfile configured; backend initialization pending approved bucket/role |
| EC2 root volume | gp3, 20 GiB, encrypted, delete-on-termination |
| Website ingress | TCP 80 from `0.0.0.0/0` in the current example; no SSH/exporter ingress |
| GitHub OIDC provider | Terraform-managed at `token.actions.githubusercontent.com`; account-level singleton |
| GitHub deployment role | Terraform-managed; trust restricted to `mk27mk27/servicedesk-pro` immutable repository/owner IDs on `main` |
| GitHub repository IDs | Owner `196591413`; repository `1497563119` |
| GitHub repository URL | https://github.com/mk27mk27/servicedesk-pro |
| VPC | Pending |
| Subnet | Pending |
| Route table | Pending |
| Internet gateway | Pending |
| Security group | Pending |
| EC2 instance ID | Pending |
| EC2 instance type | Pending/t3.medium example; administrator approval required |
| Operating system | Amazon Linux 2023 |
| EBS | Pending |
| Nginx | Pending |
| State bucket | Pending |
| Releases bucket | Pending |
| Evidence bucket | Pending |
| Application version | 1.0.0 (source); deployment not verified |
| Node Exporter | Pending |
| Alloy | Pending |
| Prometheus | Prepared locally |
| Loki | Prepared locally |
| Tempo | Prepared locally |
| Grafana | Prepared locally |
| Blackbox Exporter | Prepared locally |
| Telemetry collector | Pending |
| Monitoring connectivity | Pending approved tunnel/VPN/SSM |
