"""取干净的 project 副本复跑各项原生脚本，通过后同步证据。不会读取原档。"""
from rv27_testbench import *

def main():
    require(not IN_HANDOFF,"请在独立工作副本中运行")
    base=new_local("e_"+stamp())
    logs=base/"log"
    proof=base/"results"
    for d in [logs,proof]:d.mkdir()
    final=ROOT/"proof"
    final.mkdir(exist_ok=True)
    rows=collect(ROOT,author=True)
    project=[r for r in rows if r["path"].startswith("project/")]
    inspect_bytes(ROOT,project)
    copy_rows(ROOT,base,project)
    require(not (base/"project"/".godot").exists() and not (base/"project"/".27_test").exists(),"非空的测试入口")
    version=run_local([engine(),"--headless","--version"],base).strip()
    print("无缓存副本　",len(project),"份文件　Godot",version,flush=True)
    sessions=[]
    for tag in RUNS:
        out,record=run_engine(tag,base,logs)
        write_new(proof/("27_"+tag+".log"),out)
        for ext in ([] if tag=="scene" else ["json","csv"] if tag=="walk" else ["json"]):
            f=base/"project"/".27_test"/("27_"+tag+"."+ext)
            shutil.copyfile(f,proof/f.name)
        print(tag,"　",out.strip().splitlines()[-1],flush=True)
        sessions.append(dict(case=tag,headless=True,exit=0,log_errors=0,
                             stdout_sha256=filehash(proof/("27_"+tag+".log"))))
    validate_reports(proof)
    require(not (base/"project"/".27_guest").exists(),"测试误入试玩槽")
    before=digest(project)
    require(all(row(base,base/r["path"])==r for r in project),"测试改动了源文件")
    require(all(row(ROOT,ROOT/r["path"])==r for r in project),"测试期间工程发生变动")
    # 作者侧 raw 在重建后才有。单纯使用运行包时依然可以独立跑完所有无窗口测试。
    raw=ROOT/"local"/"scratch"/"raw"
    measured=False
    if (raw/"27_walkable.rvmesh").exists():
        static=run_local([sys.executable,"-B","sources/27_review.py"],ROOT,
                         {"ROOTVAULT_STOCKTAKE_27":str(proof/"27_stocktake.json")})
        write_new(proof/"27_review.log",static)
        measured=True
        print(static.strip(),flush=True)
    else:
        print("当前是纯运行副本，几何作者侧复核需要先生成数值母件。")
    result={"owner":OWNER,"version":VERSION,"godot":version,"project_digest":before,"project_files":len(project),
            "fresh_start":True,"wrote_guest_slot":False,"import":False,"render":False,"raw_checked":measured,
            "runs":sessions,"all_passed":True}
    write_new(proof/"27_run.json",result)
    for src in proof.iterdir():
        shutil.copyfile(src,final/src.name)
        require(filehash(src)==filehash(final/src.name),"证据副本有差异")
    print("无窗口实测完成，输出记录",len(sessions),"组，工程摘要",before,flush=True)

if __name__=="__main__":
    main()
