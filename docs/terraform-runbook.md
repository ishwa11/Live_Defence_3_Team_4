# Terraform Operator Runbook

This runbook provisions ServiceDesk Pro infrastructure in an approved AWS sandbox. It is an operator procedure, not authorization. Do not run `apply` or `destroy` until the administrator has approved the account, region, network scope, IAM trust and permissions, cost, and exact saved plan. With `create_github_oidc = true`, the workload creates the account-level GitHub OIDC provider only when `existing_github_oidc_provider_arn` is empty; if the ARN is supplied it reuses that provider. It creates a narrowly trusted deployment role and inline policy in either case. It does not create IAM users.

## Architecture and invariants

- `infra/bootstrap` creates the **state bucket** first. Its own Terraform state stays local and must be retained securely.
- `infra/workload` uses the state bucket as its S3 backend with versioning and native S3 lockfiles (`use_lockfile = true`). Terraform 1.10.0 or later is required; no DynamoDB lock table is created.
- Workload creates the VPC, subnet, internet gateway, route table, security group, one administrator-approved Amazon Linux EC2/EBS host (example type `t3.medium`), the GitHub Actions deployment role/policy, and only the **releases** and **evidence** buckets. It creates the OIDC provider only if requested and no existing provider ARN is supplied. Together with bootstrap there are exactly three project buckets.
- Workload creates the EC2 role and instance profile `servicedesk-ec2-profile`, attaches `AmazonSSMManagedInstanceCore`, and grants read-only access to release artifacts in the project releases bucket. The operator IAM user (currently `participant17`) is only used to run Terraform and is never attached to EC2.
- The GitHub Actions role trust is restricted to `mk27mk27/servicedesk-pro` using immutable owner ID `196591413`, repository ID `1497563119`, branch `main`, and audience `sts.amazonaws.com`. Its policy can upload release/evidence objects and invoke the deployment SSM document only on this stack's EC2 instance; it cannot create infrastructure or pass roles.
- Nginx serves HTTP on port 80. The example currently sets `client_cidr = "0.0.0.0/0"`, which makes the demo website publicly reachable. It does not open SSH or exporter/collector ports. Restrict to a narrower approved CIDR whenever internet-wide access is not intended.
- All three buckets must remain encrypted, versioned, and blocked from public access. Bucket deletion is not force-enabled.

## 1. Confirm prerequisites and stop conditions

1. Obtain written approval for the AWS account, region, bucket suffix, client CIDR, instance type, and estimated cost.
2. Use the already-authorized AWS CLI profile/role. Do not place access keys in source, shell history, `.tfvars`, or GitHub variables.
3. Confirm local tools:

   ```sh
   terraform version
   aws --version
   aws sts get-caller-identity
   ```

   Terraform must be at least `1.10.0`; confirm the returned account is the approved one.
4. Inspect existing AWS resources, bootstrap/workload state, and bucket versions before proceeding. If state is missing, stale, locked, or disagrees with AWS, **stop** and reconcile with the administrator. Do not import, replace, unlock, or destroy resources as a guess.
5. From the repository root, confirm the worktree and formatting:

   ```sh
   git status --short
   terraform fmt -check -recursive infra
   ```

## 2. Prepare and validate the state-bucket bootstrap

1. The checked-in `infra/bootstrap/terraform.tfvars.example` is pre-populated with the project account, region and bucket prefix. You can pass it directly as `-var-file=terraform.tfvars.example`; no copy/edit step is needed when those values have been approved and the bucket name is globally available.
2. Use the same approved `bucket_prefix` and account ID in bootstrap and workload. If the example prefix is unavailable or not approved, create a private local `terraform.tfvars` override and use that instead. Never commit actual `.tfvars` files.
3. Initialize without a remote backend, validate, and create a reviewable plan:

   ```sh
   terraform -chdir=infra/bootstrap init -backend=false
   terraform -chdir=infra/bootstrap validate
   terraform -chdir=infra/bootstrap plan -input=false \
     -var-file=terraform.tfvars.example \
     -out=/tmp/servicedesk-bootstrap.tfplan
   terraform -chdir=infra/bootstrap show -no-color /tmp/servicedesk-bootstrap.tfplan
   ```

4. Confirm the plan creates only `servicedesk-tfstate-<approved-suffix>`, with versioning enabled, server-side encryption, and all four S3 public-access-block settings enabled. Confirm the AWS provider account guard matches the approved account.
5. Have the administrator/reviewer approve this exact plan. Only then apply the saved plan:

   ```sh
   terraform -chdir=infra/bootstrap apply /tmp/servicedesk-bootstrap.tfplan
   terraform -chdir=infra/bootstrap output -raw state_bucket_name
   ```

6. Verify bucket versioning, encryption, and public-access-block configuration through the approved AWS console or `aws s3api`. Keep the bootstrap state file, plan, and outputs private and backed up according to the sandbox procedure.

## 3. Configure the workload inputs and remote backend

1. The checked-in `infra/workload/terraform.tfvars.example` matches the bootstrap bucket prefix and repository IDs, sets the Linux/Nginx workload to `t3.medium`, and opens HTTP to `0.0.0.0/0`. Terraform creates the EC2 role and instance profile; no existing profile is needed. The workload is Linux/Nginx, so Windows Exporter is not applicable. This makes the unencrypted HTTP demo public; narrow the CIDR before apply if public access is not explicitly intended.
2. The AWS account's earlier provider list showed `arn:aws:iam::868859238853:oidc-provider/token.actions.githubusercontent.com`. Verify it again and inspect its client IDs:

   ```sh
   aws iam get-open-id-connect-provider \
     --open-id-connect-provider-arn arn:aws:iam::868859238853:oidc-provider/token.actions.githubusercontent.com \
     --query 'ClientIDList' --output json
   ```

   The list must include `sts.amazonaws.com`. If the provider exists, keep its ARN in `existing_github_oidc_provider_arn`; if it does not, set that field to `""`. Keep `create_github_oidc = true` in either case. Terraform will create only when the ARN field is empty; it always creates the scoped role.
3. Obtain the actual state bucket name from the bootstrap output. Create the ignored local `infra/workload/backend.hcl` with these values, replacing every placeholder:

   ```hcl
   bucket       = "servicedesk-tfstate-<approved-suffix>"
   key          = "workload/terraform.tfstate"
   region       = "<approved-region>"
   encrypt      = true
   use_lockfile = true
   ```

   The S3 role must be authorized for the workload state object and its `.tflock` object. Use the existing approved role; do not disable locking or create a separate lock table.
4. Validate workload configuration without connecting to the AWS backend:

   ```sh
   terraform -chdir=infra/workload init -backend=false
   terraform -chdir=infra/workload validate
   ```

5. Initialize against the bootstrapped remote backend:

   ```sh
   terraform -chdir=infra/workload init \
     -backend-config=backend.hcl
   ```

   If Terraform reports local state to migrate, stop and inspect it. Use `-migrate-state` only after the administrator has verified and approved the source state and destination bucket/key. Do not use `-reconfigure` to hide a state mismatch.
6. Confirm the remote state is readable and the state lock can be acquired by one operator. Do not run concurrent plans/applies against this stack.

## 4. Review the workload plan

1. Re-run formatting and validation after input/backend configuration:

   ```sh
   terraform fmt -check -recursive infra
   terraform -chdir=infra/workload validate
   ```

2. Create and inspect a saved plan:

   ```sh
   terraform -chdir=infra/workload plan -input=false \
     -var-file=terraform.tfvars.example \
     -out=/tmp/servicedesk-workload.tfplan
   terraform -chdir=infra/workload show -no-color /tmp/servicedesk-workload.tfplan
   ```

3. Review every resource and any data refresh. The expected workload includes:
   - one VPC, public subnet, internet gateway, route table, and route association;
   - one security group allowing HTTP only from `client_cidr`, with no SSH or telemetry ingress;
   - one Amazon Linux EC2 instance with gp3 EBS, Nginx user data, and the Terraform-created `servicedesk-ec2-profile`;
   - an EC2 IAM role trusted only by EC2, with SSM core access and read-only access to this project's release objects;
   - a GitHub Actions OIDC provider only when `create_github_oidc = true` and `existing_github_oidc_provider_arn` is empty; otherwise Terraform reuses the supplied provider ARN. In both cases, one deployment role and inline policy are restricted to this repository's `main` branch, the two buckets, and the managed instance;
   - the releases and evidence buckets only; the bootstrap state bucket makes three total.
4. For each bucket, confirm versioning, encryption, and public access blocking. Inspect the IAM trust JSON and confirm the exact immutable `sub` and `aud` values. Confirm the inline policy has no `iam:*`, `iam:PassRole`, bucket delete, arbitrary SSM document, or broad object-write permissions. Confirm there is no fourth project bucket, unexpected replacement, or destructive action. Review data-transfer and instance costs.
5. Do not upload the plan publicly; Terraform plans can contain sensitive values. Provide sanitized findings to the administrator and request approval for this exact plan.

## 5. Apply only the approved plan

After explicit approval, verify no files, inputs, state, or plan changed since review, then apply the saved plan:

```sh
terraform -chdir=infra/workload apply /tmp/servicedesk-workload.tfplan
```

If Terraform asks for a new plan, the saved plan is stale: stop, produce and review a new plan, and obtain approval again. On any access, lock, drift, or bucket error, stop and escalate; do not weaken controls or run `-lock=false`.

## 6. Verify and hand off

1. Record outputs and check the returned instance, bucket, OIDC, and role values:

   ```sh
   terraform -chdir=infra/workload output
   terraform -chdir=infra/workload output -raw website_url
   terraform -chdir=infra/workload output -raw github_role_arn
   terraform -chdir=infra/workload output -raw github_repository_subject
   terraform -chdir=infra/workload output -raw github_repository_url
   ```

2. Confirm EC2 is running and Systems Manager reports the instance `Online`. Verify the attached instance profile is Terraform-managed `servicedesk-ec2-profile`. If it is offline or lacks required access, ask the administrator to resolve it; do not fall back to unapproved SSH.
3. Verify Nginx configuration/service via the approved Systems Manager operator path, then check the URL with `curl -fsSI <approved-website-url>`. HTTP readiness alone does not prove that the ticket workflow works; the release pipeline must also pass its browser smoke test.
4. Verify all three buckets' versioning, encryption, and public-access blocks. Record verified resource names and security settings in `docs/configuration-inventory.md`.
5. In GitHub repository settings, configure the protected `approved-production` environment with a required reviewer and restrict its deployment branches to `main`. Create repository **variables** from verified Terraform outputs. From the repository root, an authorized operator can run:

   ```sh
   REPO="mk27mk27/servicedesk-pro"
   gh variable set AWS_ACCOUNT_ID --repo "$REPO" --body "$(terraform -chdir=infra/workload output -raw account_id)"
   gh variable set AWS_REGION --repo "$REPO" --body "$(terraform -chdir=infra/workload output -raw aws_region)"
   gh variable set AWS_DEPLOY_ROLE_ARN --repo "$REPO" --body "$(terraform -chdir=infra/workload output -raw github_role_arn)"
   gh variable set RELEASES_BUCKET --repo "$REPO" --body "$(terraform -chdir=infra/workload output -raw releases_bucket_name)"
   gh variable set EVIDENCE_BUCKET --repo "$REPO" --body "$(terraform -chdir=infra/workload output -raw evidence_bucket_name)"
   gh variable set EC2_INSTANCE_ID --repo "$REPO" --body "$(terraform -chdir=infra/workload output -raw ec2_instance_id)"
   gh variable set WEBSITE_URL --repo "$REPO" --body "$(terraform -chdir=infra/workload output -raw website_url)"
   ```

   These are configuration values, not credentials. Review the repository's visibility and organization policy before publishing them. Never create `AWS_ACCESS_KEY_ID` or `AWS_SECRET_ACCESS_KEY` variables/secrets.
6. Confirm `main` is protected by PR review and CI. The approval-gate job uses the protected environment; only the downstream deployment job receives `id-token: write`. On `main`, verify the role trust subject exactly matches `terraform output -raw github_repository_subject`. Trigger deployment only after approval and verify S3 upload, SSM completion, HTTP smoke, and browser smoke.
7. Hand non-secret outputs to the release owner through the approved channel. Terraform apply remains separate from application deployment.

## 7. CI and ongoing changes

The GitHub infrastructure workflow runs format, initialization without a backend, and configuration validation only. It intentionally does not run an unauthenticated AWS plan or apply. Authorized operators create and review real plans using the procedure above. Every infrastructure change requires a fresh plan and human approval; no workflow automatically applies Terraform. The release workflow assumes only the Terraform-created deployment role through GitHub OIDC; it does not apply Terraform.

## 8. Cleanup and retention

Cleanup requires separate administrator approval. Preserve required evidence and known-good release artifacts first. Review a new workload destroy plan, then destroy only approved workload resources. The releases/evidence buckets are not force-destroyed; retain their data unless the owner approves a separate version-aware retention/deletion procedure. Keep the state bucket until all workloads and remote states are retired. Remove it last only if the administrator explicitly authorizes that operation and confirms state backups and lockfile use are no longer needed.

Never use `terraform destroy`, `force_destroy`, manual S3 version deletion, or state-file removal as a shortcut around a failed plan or access check.
