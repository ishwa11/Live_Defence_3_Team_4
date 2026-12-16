# v1.0.0 Deployment Guide

Deployment is performed only by authorized operators in the approved AWS account. This document describes the workflow; it does not authorize an apply or release.

## Prerequisites

- Confirm AWS account `868859238853`, approved region and administrator-authorized access. The current Terraform operator is IAM user `participant17`; this is not an EC2 role/profile.
- Terraform state, workload resources and current state are reconciled. The EC2 instance is running, SSM is Online, Nginx is configured, and the Terraform-created `servicedesk-ec2-profile` is attached.
- Bootstrap and workload produce three private, encrypted S3 buckets: state, releases and evidence.
- The workload reuses the supplied GitHub OIDC provider ARN when one exists, or creates the provider when the ARN input is empty and `create_github_oidc = true`. The deployment role trust is restricted to the exact repository and protected `main` branch. The repository is `https://github.com/mk27mk27/servicedesk-pro`; immutable owner/repository IDs are `196591413` / `1497563119`.
- The EC2 profile uses `AmazonSSMManagedInstanceCore` and a narrowly scoped release-object read policy. The example security group exposes HTTP port 80 to `0.0.0.0/0`; restrict this to an approved client CIDR if the demo should not be public.
- GitHub Actions uses `approved-production` with an authorized reviewer and repository variables populated from verified Terraform outputs. Do not configure long-lived AWS access keys.
- The package version comes from root `VERSION` and is `1.0.0`.

## Release workflow

1. Members create feature branches, run the tests from `testing/`, and merge reviewed pull requests through the protected branch process.
2. The pull-request workflow installs `testing/package-lock.json`, validates HTML/CSS/JavaScript/JSON, confirms exactly three browser spec files, and runs Playwright.
3. The release workflow validates and tests the source, then packages root app files and `VERSION` into `servicedesk-pro-1.0.0.zip` with a SHA-256 checksum and pending manifest.
4. A protected environment approval is required before the OIDC-enabled job receives an identity token. AWS STS must match the configured role, approved account and `main`-branch subject.
5. The workflow verifies account/region/instance/SSM state, uploads the immutable artifact to the private releases bucket, and deploys through Systems Manager with checksum verification.
6. It runs HTTP and browser ticket-workflow checks against `WEBSITE_URL`, records pass/fail, and uploads sanitized release/test evidence to the evidence bucket.
7. If any verification fails, do not report success. Preserve sanitized failure evidence and follow [rollback-guide.md](rollback-guide.md) with an approved retained artifact.

## Separate infrastructure approval

Terraform format, validation, planning and applying are separate from release. Bootstrap the state bucket first, initialize the S3 backend with locking, review the complete workload plan, and obtain explicit approval before applying that exact saved plan. The release workflow never runs Terraform apply or destroy. See the [Terraform runbook](terraform-runbook.md) and [Nisha's step-by-step guide](../members/nisha-terraform-deployment.html).

Do not put real ticket data, AWS credentials, `.tfvars`, backend configuration, state, saved plans or sensitive outputs in GitHub or evidence artifacts. Never edit the deployed EC2 files manually.
