"""Content-bound release evidence. Only a freshly recovered project can issue it."""
import hashlib
import json
import os
import re
import sys
import uuid
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "jobs/15_audit"))
import acceptance_runner as audit
from delivery_io import read_ready

PROBES = audit.VOYAGE_PROBES
REQUIRED = {"ready_manifest","independent_read_only_copy","terrain","waterways","entry_scene",
            "godot_headless_smoke", *("marker_"+n for n in audit.REQUIRED_MARKERS),
            *("method_"+n for n in audit.REQUIRED_METHODS)}


def binding(doc):
    content = {k:v for k,v in doc.items() if k not in ("pending","verification")}
    verifiers = [Path(__file__),Path(__file__).with_name("assemble.py"),Path(audit.__file__)]
    verifiers.extend(audit.MODULE_DIR/name for name in
                     ("waterways.py","delivery_io.py","audit_tool.py","terrain_seams.py","world_spec.json"))
    content["verifier"] = {p.name:hashlib.sha256(p.read_bytes().replace(b"\r\n",b"\n")).hexdigest()
                           for p in verifiers}
    raw = json.dumps(content,sort_keys=True,separators=(",",":"),allow_nan=False).encode()
    return hashlib.sha256(raw).hexdigest()


def receipt(doc,report):
    checks = report["checks"]
    names = {c["name"] for c in checks}
    if len(names)!=len(checks) or not REQUIRED.issubset(names) or report.get("status")=="fail":
        raise ValueError("验收步骤重复或不完整")
    if bool(doc.get("pending")) != ("declared_pending" in names):
        raise ValueError("验收待办与候选清单不同")
    if doc.get("pending") and doc["pending"] != pending(doc,None):
        raise ValueError("还有其它待办，不得自动清除")
    for c in checks:
        if c["name"]=="declared_pending" and c["status"]=="pending":
            continue  # Provisional manifest: this is exactly what the audit must discharge.
        if c["status"]!="pass":
            raise ValueError("独立验收未通过 "+c["name"])
    smoke = next(c for c in checks if c["name"]=="godot_headless_smoke")
    results = smoke.get("probes",[])
    if [p["name"] for p in results]!=list(PROBES):
        raise ValueError("回归脚本不齐")
    for p in [smoke,*results]:
        if p.get("returncode")!=0 or p.get("engine_errors")!=[] or p.get("status")!="pass" or p.get("timed_out"):
            raise ValueError("引擎异常 "+p["name"])
    for p in results:
        marker=PROBES[p["name"]]
        if not re.match(re.escape(marker)+r"(?:\s|$)",p.get("pass_line") or ""):
            raise ValueError("缺少通过记录 "+p["name"])
    # No personal paths, process IDs, machine profiles or timestamps in play/.
    return {"schema":1,"binding":binding(doc),"mode":"cold-recovery-headless",
            "passed":dict(PROBES)}


def pending(doc,evidence):
    expected={"schema":1,"binding":binding(doc),"mode":"cold-recovery-headless","passed":dict(PROBES)}
    if evidence==expected:
        return []
    return ["需要重新冷导入与独立回归："+", ".join(PROBES)]


def certify(root,doc,executable):
    if "verification" in doc or doc.get("pending")!=pending(doc,None) or read_ready(root)!=doc:
        raise ValueError("验收必须使用不含旧回执的完整候选")
    before=binding(doc)
    evidence=Path(os.environ.get("WANWEI_EVIDENCE",root.parent/"build")).resolve()
    output = evidence/("certify-"+uuid.uuid4().hex[:10])
    output.mkdir(parents=True)
    print("独立验收目录",output.name,flush=True)
    report = audit.run_acceptance(root,output,str(executable))
    (output/"report.json").write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding="utf-8")
    for item in report["checks"]:
        print(item["name"],item["status"],item.get("message",""),flush=True)
        for result in item.get("probes",[]):
            print(result["name"],result["status"],result.get("pass_line",""),flush=True)
    if read_ready(root)!=doc or binding(doc)!=before:
        raise ValueError("验收期间清单或文件已变化")
    return receipt(doc,report)
