# Rollback Guide

Rollback requires an authorized operator, approved AWS identity, retained artifact/checksum, running SSM-managed EC2, and explicit human approval. A workflow failure is not authorization to change or destroy infrastructure.

1. Stop promotion and preserve sanitized failure evidence. Confirm the known-good version, release bucket and EC2 instance ID from the approved inventory.
2. In an approved Git Bash/Linux terminal, run the reviewed rollback script:

   ```bash
   bash scripts/rollback.sh <previous-version> <releases-bucket> <ec2-instance-id>
   ```

3. Confirm checksum verification, SSM completion, Nginx configuration/reload, and local HTTP verification.
4. Verify the approved website and browser ticket flow:

   ```bash
   bash scripts/smoke-test.sh <approved-website-url>
   BASE_URL=<approved-website-url> npm --prefix testing run test:deployment
   ```

5. Record the restored version, commit/artifact checksum, UTC recovery time, HTTP/browser results, owner and approver. Report only checks that actually passed.
6. Preserve failed artifact and sanitized evidence for investigation. Never edit EC2 files by hand or use Terraform/IAM changes as a rollback shortcut.
