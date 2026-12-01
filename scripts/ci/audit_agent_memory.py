#!/usr/bin/env python3
"""Read-only continuity audit for Invincible project memory."""
import argparse, datetime, json, os, pathlib, re, subprocess, sys

def git(*args):
    return subprocess.run(["git", *args], check=True, text=True, capture_output=True).stdout.strip()

def main():
    p=argparse.ArgumentParser()
    p.add_argument("--repository", required=True)
    p.add_argument("--branch", required=True)
    p.add_argument("--output-dir", default="build/agent-memory")
    a=p.parse_args()
    root=pathlib.Path.cwd(); out=root/a.output_dir; out.mkdir(parents=True, exist_ok=True)
    mf=root/"AGENT_MEMORY.md"; mem=mf.read_text(encoding="utf-8") if mf.is_file() else ""
    branch=git("branch","--show-current"); head=git("rev-parse","HEAD"); parent=git("rev-parse","HEAD^")
    checks=[]; warnings=[]
    def add(n,ok,d,sev="error"): checks.append({"name":n,"status":"pass" if ok else sev,"detail":d})
    size=len(mem.encode())
    add("repository",a.repository=="repoproject282/Gameproject",a.repository)
    add("branch",branch==a.branch=="development","Expected development; checked out "+branch)
    add("memory_file",bool(mem),"AGENT_MEMORY.md readable" if mem else "Missing or empty")
    add("memory_size",0<size<=204800,f"{size} bytes; maximum 204800")
    required=["## Coverage Board","## Active State & Known Blockers","## Locked Tuning & Architecture Decisions","## Project Memory Agent — Operating Contract"]
    missing=[x for x in required if x not in mem]
    add("required_sections",not missing,"Missing: "+", ".join(missing) if missing else "All present")
    m=re.search(r"^- Memory checkpoint base SHA: ([0-9a-f]{40})",mem,re.M); checkpoint=m.group(1) if m else None
    add("first_parent_checkpoint",checkpoint==parent,f"Memory checkpoint={checkpoint}; parent={parent}")
    shas=set(re.findall(r"\\b[0-9a-f]{40}\\b",mem)); absent=[]
    for sha in shas:
        if subprocess.run(["git","cat-file","-e",sha+"^{commit}"],capture_output=True).returncode: absent.append(sha)
    if absent: warnings.append("Unresolved historical SHAs: "+", ".join(sorted(absent)))
    add("historical_shas",not absent,f"{len(shas)-len(absent)}/{len(shas)} resolve","warning")
    start=mem.find("## Active State & Known Blockers"); end=mem.find("\\n## ",start+4) if start>=0 else -1
    active=mem[start:end if end>=0 else len(mem)]
    paths=set(re.findall(r"(?<![\\w./-])(?:src|scripts|scenes|assets|materials|\\.github)/[A-Za-z0-9_./-]+\\.(?:gd|tscn|tres|gdshader|py|sh|yml|yaml|json|cfg)",active))
    missing_paths=[x for x in paths if not (root/x).is_file()]
    if missing_paths: warnings.append("Active paths missing: "+", ".join(sorted(missing_paths)))
    add("active_paths",not missing_paths,f"{len(paths)-len(missing_paths)}/{len(paths)} exist","warning")
    secret=any(re.search(x,mem) for x in [r"gh[pousr]_[A-Za-z0-9]{20,}",r"github_pat_[A-Za-z0-9_]{20,}",r"-----BEGIN (?:RSA |OPENSSH )?PRIVATE KEY-----"])
    add("credential_safety",not secret,"No obvious credential patterns" if not secret else "Potential credential found")
    failed=[x for x in checks if x["status"]=="error"]; warned=[x for x in checks if x["status"]=="warning"]
    status="FAIL" if failed else ("WARN" if warned else "PASS")
    report={"schema_version":1,"agent":"invincible-project-memory-auditor","repository":a.repository,"branch":branch,"head_sha":head,"first_parent_sha":parent,"memory_checkpoint_sha":checkpoint,"memory_bytes":size,"checked_at_utc":datetime.datetime.now(datetime.timezone.utc).isoformat(),"status":status,"checks":checks,"warnings":warnings,"errors":[x["detail"] for x in failed],"limitations":["Read-only; never infers or rewrites project state.","A pass validates continuity metadata, not game correctness or visual quality."]}
    (out/"memory-audit.json").write_text(json.dumps(report,indent=2)+"\\n",encoding="utf-8")
    lines=["# Invincible Project Memory Audit","","Status: "+status,"","Repository: "+a.repository,"Branch: "+branch,"HEAD: "+head,"Parent: "+parent,"Memory checkpoint: "+str(checkpoint),"","## Checks"]
    lines += ["- "+x["status"].upper()+" — "+x["name"]+": "+x["detail"] for x in checks]
    if warnings: lines += ["","## Warnings"]+["- "+x for x in warnings]
    md="\\n".join(lines)+"\\n"; (out/"memory-audit.md").write_text(md,encoding="utf-8")
    summary=os.environ.get("GITHUB_STEP_SUMMARY")
    if summary: open(summary,"a",encoding="utf-8").write(md)
    print(json.dumps(report,indent=2)); return 1 if failed else 0

if __name__=="__main__": sys.exit(main())
