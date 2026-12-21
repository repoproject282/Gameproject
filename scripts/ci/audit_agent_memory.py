#!/usr/bin/env python3
"""Read-only continuity audit for Invincible project memory."""
import argparse
import datetime
import json
import os
import pathlib
import re
import subprocess
import sys

MEMORY_LIMIT_BYTES = 300_000  # User-approved operating-prompt ceiling: 300 KB (300,000 UTF-8 bytes).

def git(*args):
    return subprocess.run(["git", *args], check=True, text=True, capture_output=True).stdout.strip()

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--repository", required=True)
    parser.add_argument("--branch", required=True)
    parser.add_argument("--output-dir", default="build/agent-memory")
    args = parser.parse_args()
    root = pathlib.Path.cwd()
    output = root / args.output_dir
    output.mkdir(parents=True, exist_ok=True)
    memory_file = root / "AGENT_MEMORY.md"
    memory = memory_file.read_text(encoding="utf-8") if memory_file.is_file() else ""
    branch = git("branch", "--show-current")
    head = git("rev-parse", "HEAD")
    parent = git("rev-parse", "HEAD^")
    checks = []
    warnings = []

    def add(name, ok, detail, severity="error"):
        checks.append({"name": name, "status": "pass" if ok else severity, "detail": detail})

    size = len(memory.encode("utf-8"))
    add("repository", args.repository == "repoproject282/Gameproject", args.repository)
    add("branch", branch == args.branch == "development", f"Expected development; checked out {branch}.")
    add("memory_file", bool(memory), "AGENT_MEMORY.md is readable." if memory else "Missing or empty.")
    add("memory_size", 0 < size <= MEMORY_LIMIT_BYTES, f"{size} bytes; maximum {MEMORY_LIMIT_BYTES} (200 KB).")
    required = [
        "## Coverage Board",
        "## Active State & Known Blockers",
        "## Locked Tuning & Architecture Decisions",
        "## Project Memory Agent — Operating Contract",
    ]
    missing = [section for section in required if section not in memory]
    add("required_sections", not missing, "Missing: " + ", ".join(missing) if missing else "All required sections present.")

    match = re.search(r"^- Memory checkpoint base SHA: ([0-9a-f]{40})", memory, re.MULTILINE)
    checkpoint = match.group(1) if match else None
    add("first_parent_checkpoint", checkpoint == parent, f"Memory checkpoint={checkpoint}; commit first parent={parent}.")

    shas = sorted(set(re.findall(r"\b[0-9a-f]{40}\b", memory)))
    unresolved = []
    for sha in shas:
        probe = subprocess.run(["git", "cat-file", "-e", f"{sha}^{{commit}}"], capture_output=True)
        if probe.returncode:
            unresolved.append(sha)

    legacy_heading = "## Legacy Unavailable Commit References"
    legacy_start = memory.find(legacy_heading)
    legacy_end = memory.find("\n## ", legacy_start + len(legacy_heading)) if legacy_start >= 0 else -1
    legacy_section = memory[legacy_start:legacy_end if legacy_end >= 0 else len(memory)] if legacy_start >= 0 else ""
    legacy_refs = {
        match.group(1): match.group(2).strip()
        for match in re.finditer(r"^- \`?([0-9a-f]{40})\`? — (.+)$", legacy_section, re.MULTILINE)
    }
    unacknowledged = [sha for sha in unresolved if sha not in legacy_refs]
    stale_legacy = [sha for sha in legacy_refs if sha not in unresolved]
    if unacknowledged:
        warnings.append("Unacknowledged historical commit SHAs not found in fetched history: " + ", ".join(unacknowledged))
    if stale_legacy:
        warnings.append("Previously unavailable legacy SHAs now resolve; review/remove their allowlist entries: " + ", ".join(stale_legacy))
    historical_ok = not unacknowledged and not stale_legacy
    add("historical_commit_references", historical_ok,
        f"{len(shas) - len(unresolved)} resolved; {len(unresolved) - len(unacknowledged)} acknowledged unavailable; {len(unacknowledged)} unacknowledged; {len(stale_legacy)} stale allowlist entries.",
        "warning")

    start = memory.find("## Active State & Known Blockers")
    end = memory.find("\n## ", start + 4) if start >= 0 else -1
    active = memory[start:end if end >= 0 else len(memory)]
    paths = sorted(set(re.findall(
        r"(?<![\w./-])(?:src|scripts|scenes|assets|materials|\.github)/[A-Za-z0-9_./-]+\.(?:gd|tscn|tres|gdshader|py|sh|yml|yaml|json|cfg)",
        active,
    )))
    missing_paths = [path for path in paths if not (root / path).is_file()]
    if missing_paths:
        warnings.append("Current-state paths needing review: " + ", ".join(missing_paths))
    add("active_file_references", not missing_paths,
        f"{len(paths) - len(missing_paths)}/{len(paths)} active paths exist." if not missing_paths else f"{len(missing_paths)} active paths need review.",
        "warning")

    secret_patterns = (
        r"gh[pousr]_[A-Za-z0-9]{20,}",
        r"github_pat_[A-Za-z0-9_]{20,}",
        r"-----BEGIN (?:RSA |OPENSSH )?PRIVATE KEY-----",
    )
    secret_found = any(re.search(pattern, memory) for pattern in secret_patterns)
    add("credential_safety", not secret_found,
        "No obvious GitHub token/private-key patterns found." if not secret_found else "Potential credential material detected.")

    failed = [check for check in checks if check["status"] == "error"]
    warned = [check for check in checks if check["status"] == "warning"]
    status = "FAIL" if failed else ("WARN" if warned else "PASS")
    report = {
        "schema_version": 1,
        "agent": "invincible-project-memory-auditor",
        "repository": args.repository,
        "branch": branch,
        "head_sha": head,
        "first_parent_sha": parent,
        "memory_checkpoint_sha": checkpoint,
        "memory_bytes": size,
        "checked_at_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "status": status,
        "checks": checks,
        "warnings": warnings,
        "errors": [check["detail"] for check in failed],
        "limitations": [
            "Read-only; never infers or rewrites project state.",
            "Historical SHA/path warnings require human review.",
            "A pass validates continuity metadata, not game correctness or visual quality.",
        ],
    }
    (output / "memory-audit.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    lines = [
        "# Invincible Project Memory Audit",
        "",
        f"Status: {status}",
        "",
        f"Repository: {args.repository}",
        f"Branch: {branch}",
        f"Audited HEAD: {head}",
        f"First parent: {parent}",
        f"Memory checkpoint: {checkpoint or 'missing'}",
        f"Memory size: {size} / {MEMORY_LIMIT_BYTES} bytes (200 KB maximum)",
        "",
        "## Checks",
    ]
    for check in checks:
        lines.append(f"- {check['status'].upper()} — {check['name']}: {check['detail']}")
    if warnings:
        lines.extend(["", "## Warnings", *[f"- {warning}" for warning in warnings]])
    markdown = "\n".join(lines) + "\n"
    (output / "memory-audit.md").write_text(markdown, encoding="utf-8")
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a", encoding="utf-8") as handle:
            handle.write(markdown)
    print(json.dumps(report, indent=2))
    return 1 if failed else 0

if __name__ == "__main__":
    sys.exit(main())
