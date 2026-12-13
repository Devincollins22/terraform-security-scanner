# Terraform Security Scanner

[![Terraform Security Scan](https://github.com/Devincollins22/terraform-security-scanner/actions/workflows/security-scan.yml/badge.svg)](https://github.com/Devincollins22/terraform-security-scanner/actions/workflows/security-scan.yml)

A GitHub Actions pipeline that scans Terraform with **tfsec** and **Checkov**, saves the results as **JSON reports**, and uses **Claude** to turn those reports into a prioritized remediation plan.

```mermaid
flowchart LR
    A[Push code] --> B[tfsec + Checkov]
    B --> C[JSON reports]
    C --> D[Claude: remediation plan]
    D --> E[Fix highest risk first]
```

## What's in the code

[`terraform/main.tf`](terraform/main.tf) has 5 secure resources and 5 insecure ones. **The misconfigurations are intentional** so the scanners have something to find. Don't deploy this code.

| Resource | Planted mistake |
|---|---|
| Security group | SSH open to the internet (`0.0.0.0/0`) |
| IAM policy | Admin access: `*` on `*` |
| EBS volume | Not encrypted |
| Password policy | Minimum length 6 |
| KMS key | Rotation off |

## How the pipeline works

On every push, [the workflow](.github/workflows/security-scan.yml):

1. Runs **tfsec** and **Checkov** on the `terraform/` folder.
2. Saves `tfsec.json` and `checkov.json` as the `scan-results-json` artifact.

**Result:** tfsec found 6 issues and Checkov 13. Every finding was on one of the 5 insecure resources, and none were on the secure ones.

## From JSON to remediation plan

Raw scanner output is long. 19 findings from two tools are really only 5 problems. I give both JSON files to Claude to:

1. **Merge duplicates** so each problem is listed once.
2. **Score the risk** from 1 to 10, based on severity, internet exposure and blast radius.
3. **Rank what to fix first.**
4. **Suggest the fixed Terraform code** for each issue.

| Fix order | Issue | Risk |
|---|---|---|
| 1 | SSH open to the internet | 9.5 |
| 2 | Admin IAM policy | 9.0 |
| 3 | Unencrypted disk | 7.0 |
| 4 | Short passwords | 5.5 |
| 5 | No key rotation | 4.0 |

📄 **Full report:** [Terraform-Security-Scan-Report.pdf](docs/Terraform-Security-Scan-Report.pdf). It covers what each tool caught, the risk scores, the fix-first plan, and before and after code.

**Why this is faster and smarter:** the scanners find the problems, Claude turns hundreds of lines of JSON into a short, ranked to-do list with ready-to-use fixes, and I check each fix before applying it. Rescanning after the fixes proves they worked.

## Run it locally

```bash
mkdir -p results
tfsec terraform --soft-fail --exclude aws-ec2-volume-encryption-customer-key --format json --out results/tfsec.json
checkov -d terraform --framework terraform --skip-check CKV_AWS_189,CKV2_AWS_5,CKV2_AWS_64 --output json --soft-fail --quiet > results/checkov.json
```

The workflow turns off three best-practice checks that don't apply to this demo, so the results focus on the 5 planted mistakes.
