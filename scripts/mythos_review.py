"""Send tfsec + Checkov findings and the Terraform code to Claude Mythos,
then post a ranked, plain-English review as a pull-request comment.

The scanners decide pass/fail. This script only explains, ranks and suggests fixes.
A human reviews every suggestion before it is applied.
"""
import glob
import json
import os
import re
import sys
import urllib.request

API_URL = "https://api.anthropic.com/v1/messages"


def load_json(path):
    try:
        with open(path) as f:
            return json.load(f)
    except (OSError, json.JSONDecodeError):
        return None


def tfsec_findings(data):
    out = []
    for r in (data or {}).get("results") or []:
        out.append({
            "scanner": "tfsec",
            "rule": r.get("long_id") or r.get("rule_id"),
            "severity": r.get("severity"),
            "issue": r.get("description"),
            "resource": r.get("resource"),
            "file": (r.get("location") or {}).get("filename", "").split("/")[-1],
        })
    return out


def checkov_findings(data):
    reports = data if isinstance(data, list) else [data or {}]
    out = []
    for rep in reports:
        for c in (rep.get("results") or {}).get("failed_checks") or []:
            out.append({
                "scanner": "checkov",
                "rule": c.get("check_id"),
                "severity": c.get("severity"),
                "issue": c.get("check_name"),
                "resource": c.get("resource"),
                "file": (c.get("file_path") or "").split("/")[-1],
            })
    return out


def redact(text):
    """Never send secrets to the AI, even by accident."""
    text = re.sub(r"AKIA[0-9A-Z]{16}", "[REDACTED_AWS_KEY]", text)
    text = re.sub(r'(?i)((password|secret|token|api_key)\s*=\s*)"[^"]*"', r'\1"[REDACTED]"', text)
    return text


def terraform_code():
    parts = []
    for path in sorted(glob.glob("**/*.tf", recursive=True)):
        with open(path) as f:
            parts.append(f"# file: {path}\n{f.read()}")
    return redact("\n\n".join(parts))[:20000]


def ask_mythos(findings, code):
    prompt = (
        "You are a cloud security reviewer. Below are Terraform security findings from "
        "tfsec and Checkov, plus the Terraform code.\n\n"
        "1. Group duplicate findings (both scanners often flag the same problem).\n"
        "2. Rank them from highest to lowest risk, and explain each in plain English: "
        "what is wrong and how an attacker could abuse it.\n"
        "3. For each, give the corrected Terraform code.\n"
        "4. List anything risky the scanners missed, clearly labeled as your own observation.\n"
        "Only report issues supported by the code or findings. Use short Markdown.\n\n"
        f"FINDINGS:\n{json.dumps(findings, indent=1)}\n\nCODE:\n{code}"
    )
    body = json.dumps({
        "model": os.environ["MYTHOS_MODEL"],
        "max_tokens": 3000,
        "temperature": 0,
        "messages": [{"role": "user", "content": prompt}],
    }).encode()
    req = urllib.request.Request(API_URL, data=body, headers={
        "x-api-key": os.environ["ANTHROPIC_API_KEY"],
        "anthropic-version": "2023-06-01",
        "content-type": "application/json",
    })
    with urllib.request.urlopen(req, timeout=120) as resp:
        data = json.load(resp)
    return "".join(b.get("text", "") for b in data.get("content", []))


def post_comment(text):
    url = f"https://api.github.com/repos/{os.environ['REPO']}/issues/{os.environ['PR_NUMBER']}/comments"
    body = json.dumps({"body": "## 🔍 Claude Mythos security review\n"
                       "_AI suggestions only. The scanners decide pass/fail; a human reviews every fix._\n\n"
                       + text}).encode()
    req = urllib.request.Request(url, data=body, method="POST", headers={
        "Authorization": f"Bearer {os.environ['GITHUB_TOKEN']}",
        "Accept": "application/vnd.github+json",
    })
    urllib.request.urlopen(req, timeout=30)


def main():
    if not os.environ.get("ANTHROPIC_API_KEY") or not os.environ.get("MYTHOS_MODEL"):
        print("Mythos review skipped: ANTHROPIC_API_KEY secret or MYTHOS_MODEL variable not set.")
        return 0
    findings = tfsec_findings(load_json("tfsec.json")) + checkov_findings(load_json("checkov.json"))
    print(f"Sending {len(findings)} findings to Mythos for review...")
    review = ask_mythos(findings, terraform_code())
    print(review)
    if os.environ.get("PR_NUMBER"):
        post_comment(review)
        print("Posted review to the pull request.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
