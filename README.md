# Terraform Security Scanner

[![Terraform Security Scan](https://github.com/Devincollins22/terraform-security-scanner/actions/workflows/security-scan.yml/badge.svg)](https://github.com/Devincollins22/terraform-security-scanner/actions/workflows/security-scan.yml)

A simple GitHub Actions pipeline that scans Terraform code with **tfsec** and **Checkov**, saves the results as JSON files, and then uses **Claude Mythos** to review those files, find the misconfigurations and help fix them.

## How it works

```mermaid
flowchart LR
    A[Push code] --> B[GitHub Actions]
    B --> C[tfsec] --> E[tfsec.json]
    B --> D[Checkov] --> F[checkov.json]
    E & F --> G[Review with Claude Mythos]
    G --> H[Fix the Terraform]
```

1. Every push to `main` runs tfsec and Checkov on the `terraform/` folder.
2. Each scanner saves its findings as a JSON file.
3. I download the JSON files and give them to Claude Mythos to explain the risks, rank them, and suggest fixes.
4. I review the suggestions and fix the Terraform code.

## The planted mistakes

`terraform/main.tf` has three mistakes on purpose:

| # | Mistake | Why it's risky |
|---|---|---|
| 1 | SSH (port 22) open to the whole internet (`0.0.0.0/0`) | Anyone can try to break in to the server |
| 2 | S3 bucket allows public access | Private files could be exposed to the world |
| 3 | Disk (EBS volume) not encrypted | Data can be read if the disk is copied or stolen |

## Results

| Scanner | Findings | Example |
|---|---|---|
| tfsec | 11 | CRITICAL: security group allows ingress from the public internet |
| Checkov | 15 failed checks | CKV_AWS_24: SSH open to 0.0.0.0/0 |

Both scanners caught all three planted mistakes. They also flagged extra best practices, like S3 versioning and access logging.

## Getting the JSON files

Open the latest run in the **Actions** tab, scroll down to **Artifacts**, and download `scan-results-json`. It contains `tfsec.json` and `checkov.json`.

## Reviewing the results with Claude Mythos

Upload both JSON files to Claude and use a prompt like this:

> You are a cloud security analyst. These are tfsec and Checkov results from a Terraform project.
> 1. List each misconfiguration once (merge duplicates), ranked from highest to lowest risk.
> 2. For each one, explain in one sentence why it is risky.
> 3. Show the fixed Terraform code for the top issues.
> 4. Tell me what each scanner caught that the other did not.

AI can make mistakes, so I check every finding against the scanner output and the Terraform code before changing anything.

## Run it on your computer

```bash
mkdir -p results
tfsec terraform --soft-fail --format json --out results/tfsec.json
checkov -d terraform --framework terraform --output json --soft-fail --quiet > results/checkov.json
```

## What I learned

- **Two scanners are better than one.** tfsec and Checkov use different rules, so each one catches things the other misses.
- **JSON makes results easy to work with.** It can be saved, compared between runs, or given to another tool or an AI.
- **AI speeds up triage, but a person makes the call.** Claude helps explain and rank the findings quickly, but I verify every fix myself.
