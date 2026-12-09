# Terraform Security Scanning Pipeline

A GitHub Actions pipeline that scans Terraform code for security misconfigurations on every push and pull request, then uses Claude Mythos 5.2 to explain and rank the findings.

## How it works

1. **tfsec** and **Checkov** scan every `.tf` file and save their findings as JSON.
2. **Claude Mythos review** (pull requests only): `scripts/mythos_review.py` sends the findings and code to Mythos, which groups duplicates, ranks issues by risk, explains them in plain English, suggests corrected code, and posts it all as a PR comment.
3. **Gate:** the build fails if either scanner finds an issue. **The scanners decide pass/fail, not the AI.** A human reviews every suggested fix before it is applied.

## Planted test issues (`main.tf`)

These are intentionally insecure so the pipeline has something to catch. This repo is scanned, never deployed.

| Issue | Why it's risky | Expected result |
|---|---|---|
| SSH (port 22) open to `0.0.0.0/0` | Anyone on the internet can try to log in | Flagged by tfsec and Checkov |
| S3 bucket with public access allowed | Data in the bucket could be exposed publicly | Flagged by tfsec and Checkov |

## Setup

1. Add your Anthropic API key as a repository **secret** named `ANTHROPIC_API_KEY` (Settings → Secrets and variables → Actions). Never put keys in code.
2. Add a repository **variable** named `MYTHOS_MODEL` with the Mythos model ID from your Claude Console.
3. Open a pull request. The scanners run, Mythos posts its review, and the build fails until the planted issues are fixed.

Without the secret and variable, the Mythos step is skipped and the scanners still run.

## Safety

- The workflow token has read-only access to code, plus permission to post PR comments.
- The review script redacts anything that looks like an access key or password before sending code to the AI.
- AI suggestions are never merged automatically.
