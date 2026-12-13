# Terraform Security Scanner

[![Terraform Security Scan](https://github.com/Devincollins22/terraform-security-scanner/actions/workflows/security-scan.yml/badge.svg)](https://github.com/Devincollins22/terraform-security-scanner/actions/workflows/security-scan.yml)

A simple GitHub Actions pipeline that scans Terraform code with **tfsec** and **Checkov**, saves the results as JSON, and uses **Claude Mythos** to explain the findings and help fix them.

## The project in one picture

```mermaid
flowchart LR
    A[Push code] --> B[tfsec + Checkov]
    B --> C[JSON results]
    C --> D[Claude Mythos review]
    D --> E[Fix the code]
    E --> A
```

## What's in the code

[`terraform/main.tf`](terraform/main.tf) started with **5 secure resources** and **5 insecure resources**. Each insecure resource had one planted mistake, and all 5 are now fixed.

| # | Resource | Secure version | Planted mistake |
|---|---|---|---|
| 1 | Firewall (security group) | SSH only from the office network `10.0.0.0/16` | SSH open to the whole internet `0.0.0.0/0` |
| 2 | Disk (EBS volume) | Encrypted | Not encrypted |
| 3 | Permissions (IAM policy) | Read files from one bucket only | Every action on every resource (`*`) |
| 4 | Password rules | Minimum 14 characters | Minimum 6 characters |
| 5 | Encryption key (KMS) | Key rotation on | Key rotation off |

## Step 1: Scan (before)

Every push runs the workflow. Download the JSON files from the run's **Artifacts** (`scan-results-json`).

| Scanner | Findings | Resources flagged |
|---|---|---|
| tfsec | 6 | All 5 insecure resources, none of the secure ones |
| Checkov | 13 failed checks | All 5 insecure resources, none of the secure ones |

Checkov reports more because it has 9 separate checks for the admin IAM policy (privilege escalation, data exfiltration, and so on).

A few extra best-practice checks are turned off in the workflow so the results focus on the 5 planted mistakes. Each one is listed with a comment in [the workflow](.github/workflows/security-scan.yml).

## Step 2: Review with Claude Mythos

I uploaded `tfsec.json` and `checkov.json` to Claude Mythos with this prompt:

> You are a cloud security analyst. These are tfsec and Checkov results from a Terraform project.
> 1. List each misconfiguration once (merge duplicates), ranked from highest to lowest risk.
> 2. Explain in one sentence why each one is risky.
> 3. Show the fixed Terraform code for each one.

_Screenshot of the Claude Mythos findings goes here._

## Step 3: Fix

I fixed all 5 mistakes using the suggestions, after checking each one against the scanner output.

See [PR 5](https://github.com/Devincollins22/terraform-security-scanner/pull/5). Each fix is marked with a `FIXED` comment in [`terraform/main.tf`](terraform/main.tf).

## Step 4: Rescan (after)

| Scanner | Before | After |
|---|---|---|
| tfsec | 6 | 0 |
| Checkov | 13 failed | 0 failed (55 passed) |

_Screenshot of the clean rescan goes here._

## Step 5: Final report

_Link to the Claude Mythos PDF report goes here._

## Run it on your computer

```bash
mkdir -p results
tfsec terraform --soft-fail --exclude aws-ec2-volume-encryption-customer-key --format json --out results/tfsec.json
checkov -d terraform --framework terraform --skip-check CKV_AWS_189,CKV2_AWS_5,CKV2_AWS_64 --output json --soft-fail --quiet > results/checkov.json
```

## What I learned

- **Two scanners are better than one.** They use different rules, so together they give a fuller picture.
- **Tune out the noise.** Turning off checks that don't apply keeps the important findings easy to see.
- **AI speeds up triage, but a person makes the call.** Claude explains and ranks the findings fast, but I verify every fix and prove it with a rescan.
