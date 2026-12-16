# ServiceDesk Pro Architecture

The browser owns the application UI and browser-local ticket data. AWS EC2/Nginx serves static release directories. GitHub Actions creates and reviews release artifacts. Terraform manages infrastructure, private S3 buckets, the GitHub Actions OIDC provider/deployment role, and the EC2 instance role/profile. The GitHub role trust is constrained to [the project GitHub repository](https://github.com/mk27mk27/servicedesk-pro), immutable owner/repository IDs, and the `main` branch. Its permissions are limited to release/evidence S3 uploads and deployment commands to the managed EC2 instance. The EC2 profile grants Systems Manager core access and read-only access to release artifacts.

Prometheus scrapes node and blackbox targets through restricted connectivity. Alloy forwards Nginx logs to Loki. Browser traces reach Tempo through an authorized collector. Grafana queries the three local backends. Grafana does not collect metrics directly from the website.
