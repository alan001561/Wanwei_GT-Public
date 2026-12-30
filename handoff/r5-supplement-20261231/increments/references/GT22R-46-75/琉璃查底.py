"""在第二台工程根读取：python -I -B 本包/琉璃查底.py . [46]。仅本地、只读、无依赖。"""
import hashlib
import json
from pathlib import Path
import sys


def scan(root, jobs, number=None):
    targets = {k:v for k,v in jobs.items() if number is None or k == number}
    if not targets:
        raise ValueError("仅接受 46 至 75 的单号")
    checked, missing, changed = {}, [], []
    root = root.resolve(strict=True)
    for num, job in targets.items():
        for name, spec in job["inputs"].items():
            if name in checked:
                continue
            path = (root / name).resolve()
            if not path.is_relative_to(root) or not path.is_file():
                missing.append(name)
                checked[name] = "未找到或越界"
                continue
            raw = path.read_bytes()
            key = hashlib.sha1(b"blob "+str(len(raw)).encode("ascii")+b"\0"+raw).hexdigest()
            if key != spec["blob"] or len(raw) != spec["bytes"]:
                changed.append(name)
                checked[name] = "与2.2.0有差异，读本机差分，不回退"
            else:
                checked[name] = "一致"
    for name, result in checked.items():
        if result != "一致":
            print(result, name)
    for n, job in targets.items():
        counts = [checked[x] for x in job["inputs"]]
        print(n, job["title"], "缺件" if any(x in missing for x in job["inputs"]) else
              ("需对照新旧接口" if set(counts) != {"一致"} else "所列输入一致"))
    print(f"本地只读：{len(targets)} 单，{len(checked)} 路径，缺 {len(missing)}，版本差异 {len(changed)}。不代表已启动、实测或验收。")
    return 2 if missing else (1 if changed else 0)


if __name__ == "__main__":
    if not 2 <= len(sys.argv) <= 3:
        raise SystemExit("用法：python -I -B 琉璃查底.py 含play的工程根 [46到75中的一项]")
    jobs = json.loads(Path(__file__).with_name("本地路径基准.json").read_text("utf-8-sig"))
    raise SystemExit(scan(Path(sys.argv[1]), jobs, sys.argv[2] if len(sys.argv)==3 else None))
