# Terraform Security Scanner

[![Terraform Security Scan](https://github.com/Devincollins22/terraform-security-scanner/actions/workflows/security-scan.yml/badge.svg)](https://github.com/Devincollins22/terraform-security-scanner/actions/workflows/security-scan.yml)

A simple GitHub Actions pipeline that checks Terraform code for security mistakes, saves the results as JSON, and uses Claude to turn those results into an easy-to-read security report.

## How it works

```mermaid
flowchart LR
    A[Push code] --> B[tfsec]
    A --> C[Checkov]
    A --> D[Gitleaks]
    B --> E[tfsec.json]
    C --> F[checkov.json]
    D --> G[gitleaks.json]
    E & F & G --> H[Claude]
    H --> I[security-report.md]
```

1. Every push runs three free security scanners on the `terraform/` folder.
2. Each scanner saves its results as a JSON file.
3. A Python script sends the three JSON files to Claude, which writes a report that ranks the problems and explains how to fix them.

## The scanners

| Tool | What it looks for |
|---|---|
| tfsec | Cloud misconfigurations in Terraform |
| Checkov | Cloud misconfigurations in Terraform (a second opinion with different rules) |
| Gitleaks | Passwords and API keys written into the code |

## The planted mistakes

`terraform/main.tf` has four mistakes on purpose:

| # | Mistake | Why it's bad |
|---|---|---|
| 1 | SSH (port 22) open to the whole internet | Anyone can try to log in to the server |
| 2 | S3 bucket allows public access | Private files could be exposed |
| 3 | Disk (EBS volume) not encrypted | Data can be read if the disk is stolen or copied |
| 4 | API key written in the code | Anyone who can see the code can use the key (this key is fake) |

## Getting the results

Open the latest run in the **Actions** tab and scroll to **Artifacts**:

- `scan-results-json` has `tfsec.json`, `checkov.json` and `gitleaks.json`
- `security-report` has the report Claude wrote (also shown on the run's summary page)

## Setup

To turn on the Claude report, add your Anthropic API key in **Settings > Secrets and variables > Actions** as a secret named `ANTHROPIC_API_KEY`. The report uses `claude-mythos-5-2` by default. To use a different model, add a variable named `CLAUDE_MODEL`.

Without the key, the scanners still run and the JSON files are still saved.

## Run it on your computer

```bash
mkdir -p results
tfsec terraform --soft-fail --format json --out results/tfsec.json
checkov -d terraform --framework terraform --output json --soft-fail --quiet > results/checkov.json
gitleaks dir terraform --redact --exit-code 0 --report-format json --report-path results/gitleaks.json

pip install -r scripts/requirements.txt
export ANTHROPIC_API_KEY=your-key-here
python scripts/generate_report.py results security-report.md
```

## What I learned

- Two scanners catch more than one. Checkov and tfsec each found problems the other missed.
- Misconfiguration scanners don't look for secrets, so you need a tool like Gitleaks for that.
- Scanner output is long and technical. Using AI to summarize and rank it makes it much faster to know what to fix first, but every finding should still be checked by a person.
