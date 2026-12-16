# Version 2.0.0 Priority Exercise and 2.0.1 Hotfix

This case study demonstrates an isolated defect and its hotfix:

- `feature/v2.0.0` adds calculated ticket priority but intentionally reverses the
  expected priority for a High-impact ticket. Its regression scenario documents
  the defect. This branch is for the exercise only; do not merge it to `main` or
  deploy it to a shared or production environment.
- `feature/hotfix-v2.0.1` is based on the exercise branch and fixes the mapping.
  The hotfix maps High to P1, Medium to P2, and Low to P3, with regression tests
  for all three impact values.

The GitHub release workflow deploys from `main`, not feature branches. Keep both
exercise branches separate from `main`; create a reviewed production release
from the corrected 2.0.1 code only after the required approvals and validation.

To publish the branches:

```bash
git switch feature/v2.0.0
git push -u origin feature/v2.0.0

git switch feature/hotfix-v2.0.1
git push -u origin feature/hotfix-v2.0.1
```

Each release is identified by the root `VERSION` file and shown in the
application header. The v2.0.0 test intentionally verifies the defect; the
2.0.1 tests verify the corrected priority mapping.
