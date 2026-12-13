# Terraform Security Scanning Pipeline

[![Terraform Security Scan](https://github.com/Devincollins22/terraform-security-scanner/actions/workflows/security-scan.yml/badge.svg)](https://github.com/Devincollins22/terraform-security-scanner/actions/workflows/security-scan.yml)

A DevSecOps pipeline that scans Terraform with **tfsec**, **Checkov** and **Gitleaks** on every push and pull request, so insecure infrastructure and leaked secrets are caught before anything is deployed (shift-left security).

## How it works

```mermaid
flowchart LR
    A[Push or pull request] --> B[GitHub Actions]
    B --> C[Gate: tfsec]
    B --> D[Gate: Checkov]
    B --> E[Gate: Gitleaks]
    B --> F[Demo: scan planted misconfigurations]
    C & D & E --> G{Any finding?}
    G -- yes --> H[Build fails, merge blocked]
    G -- no --> I[Build passes]
    F --> J[Results in GitHub Security tab]
```

| Job | Scans | On a finding |
|---|---|---|
| Gate: tfsec | `terraform/secure` | Fails the build |
| Gate: Checkov | `terraform/secure` | Fails the build |
| Gate: Gitleaks | Full git history | Fails the build |
| Demo | `terraform/insecure` | Reports to the job summary, and to the Security tab on `main`. Fails only if a scanner catches **nothing**, which would mean detection is broken. |

## Repository layout

```
terraform/insecure/   Intentionally insecure code with planted misconfigurations (never deploy)
terraform/secure/     The same resources, fixed
.github/workflows/    The pipeline
.gitleaks.toml        Gitleaks rules (default rules, demo folder excluded from the gate)
docs/screenshots/     Local scan output
```

## Planted misconfigurations and fixes

| # | Resource | Planted issue | Fix in `terraform/secure` | Caught by |
|---|---|---|---|---|
| 1 | Security group | SSH open to `0.0.0.0/0` | SSH only from a trusted CIDR variable | tfsec (CRITICAL), Checkov CKV_AWS_24 |
| 2 | S3 bucket | Public access block disabled, no encryption, no versioning | All public access blocked, KMS encryption, versioning, access logging | tfsec, Checkov CKV_AWS_53 to 56 |
| 3 | RDS database | Publicly accessible, unencrypted, hardcoded password | Private, KMS encrypted, password managed by AWS Secrets Manager, IAM auth, deletion protection | tfsec (CRITICAL), Checkov CKV_AWS_16, CKV_AWS_17 |
| 4 | EBS volume | Not encrypted | Encrypted with a customer-managed KMS key | tfsec, Checkov CKV_AWS_3 |
| 5 | IAM policy | `Action: *` on `Resource: *` | Read-only on one bucket | tfsec, Checkov CKV_AWS_62, CKV_AWS_63 |
| 6 | Locals | Hardcoded API key | Removed | Gitleaks `generic-api-key` |

The API key is fake and was randomly generated for this demo.

## Results

| Code | tfsec | Checkov | Gitleaks |
|---|---|---|---|
| `terraform/insecure` | 20 findings (2 critical, 11 high) | 33 failed | 1 secret |
| `terraform/secure` | 0 | 0 failed (6 documented skips) | 0 |

| Insecure | Secure |
|---|---|
| ![tfsec insecure](docs/screenshots/05-tfsec-insecure.png) | ![tfsec secure](docs/screenshots/07-tfsec-secure.png) |
| ![Checkov insecure](docs/screenshots/06-checkov-insecure.png) | ![Checkov secure](docs/screenshots/08-checkov-secure.png) |

## Design decisions

- **Two IaC scanners.** tfsec and Checkov overlap but each catches things the other misses. Checkov flagged 33 issues in the demo code to tfsec's 20, including IAM privilege escalation and data exfiltration paths. tfsec flagged the RDS backup retention period and Performance Insights, which Checkov did not. Running both is cheap and reduces blind spots.
- **Exceptions live in the code.** A few best-practice checks that are out of scope (like S3 cross-region replication and RDS Multi-AZ) are skipped inline with `#checkov:skip=<ID>:<reason>` or `#tfsec:ignore:<ID>`. Every exception has a written reason and shows up in code review, instead of being hidden in a global config.
- **Secrets need their own scanner.** Neither tfsec nor Checkov flagged the hardcoded API key, so Gitleaks scans the full git history. Pattern-based scanners also miss low-entropy passwords like the one in the demo RDS block, which is why the secure version uses `manage_master_user_password` so no password exists in code at all.
- **Pinned tool versions.** tfsec and Gitleaks versions are pinned in the workflow so results are reproducible.
- **tfsec is moving into Trivy.** Aqua Security is folding tfsec into Trivy (`trivy config`). tfsec still works, and migrating is a one-line change in the workflow.

## Run it locally

```bash
# tfsec
tfsec terraform/insecure
tfsec terraform/secure

# Checkov
pip install checkov
checkov -d terraform/insecure --framework terraform --compact --quiet
checkov -d terraform/secure --framework terraform --compact --quiet

# Gitleaks
gitleaks git .                   # full history, demo folder excluded by .gitleaks.toml
gitleaks dir terraform/insecure  # shows the planted key
```

## Ideas for next steps

- Migrate tfsec to `trivy config`.
- Add `terraform validate` and `terraform plan` stages, and scan the plan output with Checkov.
- Require the gate jobs as status checks with branch protection on `main`.
