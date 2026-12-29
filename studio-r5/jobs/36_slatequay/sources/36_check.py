"""36 组复跑入口。子进程不打开窗口，不发起网络请求，隔离本区导入和客档。"""
import argparse,sys,re,os,json,shutil,hashlib,subprocess,time
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]
PROJECT=ROOT/"project"
PROOF=ROOT/"proof"
LOG=ROOT/".local"/"36_check"
CASES=[
    ("verify","verify","总异常 0",[]),
    ("probe","36_walk_probe","降阶",[]),
    ("input","36_input_test","已由休息菜单退出，隔离档序号 4",["--load-visuals"]),
    ("reenter","36_reenter","冷启动自动恢复序号 4",["--load-visuals"]),
    ("touch","36_touch","触控异常 0",["--load-visuals"]),
    ("notes","36_notes","实读 23/23",[]),
    ("wayfinding","36_wayfinding","纯摇杆循路送笋",[]),
    ("assets","36_assets_check","解包及节点检查异常 0",[]),
    ("stream","36_stream","换景异常 0",["--load-visuals"]),
    ("ui","36_ui","布局异常 0",[]),
    ("camera","36_camera","镜头中心线",[]),
    ("soak_logic","36_soak_logic","长程导行目标 4 / 4",[])]
BAD=re.compile(r"(?i)\b(?:warning|error|traceback|leaked|fatal|orphan)\b|失配|未抵达目标|异常 [1-9][0-9]*")
EXTENSIONS={".gd",".gdshader",".json",".tscn",".godot",".w36"}

def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()

def guard():
    if (ROOT/"ready.json").is_file():raise RuntimeError("定版目录只读，请在本组解包工作副本上复跑。")
    if not PROJECT.is_dir():raise RuntimeError("缺少独立项目")
    for folder in [PROOF,LOG,ROOT/".local/tmp",ROOT/".local/home",ROOT/".local/app",ROOT/".local/cache"]:
        if not folder.resolve().is_relative_to(ROOT):raise RuntimeError("工作目录超出本组")
        folder.mkdir(exist_ok=True,parents=True)
    os.environ.update({"TEMP":str(ROOT/".local/tmp"),"TMP":str(ROOT/".local/tmp"),"APPDATA":str(ROOT/".local/app"),
        "LOCALAPPDATA":str(ROOT/".local/cache"),"HOME":str(ROOT/".local/home"),"USERPROFILE":str(ROOT/".local/home"),
        "BLENDER_USER_RESOURCES":str(ROOT/".local/app/blender"),"PYTHONDONTWRITEBYTECODE":"1","PYTHONUTF8":"1",
        "OPENBLAS_NUM_THREADS":"1","OMP_NUM_THREADS":"1"})
    os.chdir(ROOT)

def copy_project(src,target):
    # 只允许代码、原生场景、索引与自读容器。工程不放可由编辑器转换的源资产。
    kept=[]
    for path in src.rglob("*"):
        rel=path.relative_to(src)
        if any(k.startswith(".") for k in rel.parts):continue
        if path.is_dir():continue
        if path.is_symlink() or not path.resolve().is_relative_to(src):raise ValueError("外链 "+str(rel))
        if path.suffix==".uid":continue
        if path.suffix not in EXTENSIONS:raise ValueError("发现潜在转换资产，保留总控导入 "+str(rel))
        kept.append((rel,path))
    for rel,path in kept:
        dest=target/rel
        dest.parent.mkdir(parents=True,exist_ok=True)
        shutil.copyfile(path,dest)
        if sha(path)!=sha(dest):raise ValueError("副本字节不一致 "+str(rel))
    return kept

def run(label,args,marker="",cwd=ROOT,limit=120):
    timer=time.monotonic()
    print("开始",label,flush=True)
    r=subprocess.run([str(v) for v in args],cwd=cwd,capture_output=False,stdout=subprocess.PIPE,
                     stderr=subprocess.STDOUT,timeout=limit,creationflags=getattr(subprocess,"CREATE_NO_WINDOW",0))
    data=r.stdout.decode('utf-8',errors="replace").replace("\r\n","\n")
    # 工具有时打印完整工作路径。交件只保留相对名，诊断原输出在本地保留。
    (LOG/(label+".txt")).write_bytes(r.stdout)
    text=data.replace(str(ROOT)+"\\","").replace(ROOT.as_posix()+"/","").replace(str(ROOT),".")
    trouble=BAD.search(text)
    if r.returncode or trouble or marker not in text:
        print(text[-3500:])
        raise RuntimeError(label+" 未通过，退出码 "+str(r.returncode)+"，"+(trouble.group(0) if trouble else "未见标记 "+marker))
    if re.search(r"(?i)[a-z]:[\\/](?!/)",text):raise RuntimeError("诊断包含本机路径 "+label)
    path=PROOF/("36_"+label+".log")
    path.write_text(text,encoding="utf-8",newline="\n")
    print("通过",label,"，%.2f 秒"%(time.monotonic()-timer),flush=True)
    return {"name":label,"exit":r.returncode,"elapsed_s":round(time.monotonic()-timer,3),
            "log":"proof/"+path.name,"log_sha256":sha(path),"verdict":"通过"}

def reproduction(work):
    # 独立 Python 工坊不读取已生成的模型、铺装、图片场或波形。验证生成源与运行包确为同一版。
    src=work/"sources"
    src.mkdir(parents=True,exist_ok=False)
    prefix=Path("project/districts/glass_deep/36_slatequay/data")
    for py in (ROOT/"sources").glob("*.py"):shutil.copyfile(py,src/py.name)
    report={"scope":"四个本地生成器在空数据目录重建。相对路径与字节逐件核对，Blender 母件另行回读。","files":[]}
    for target in ("quay36_masters.py","quay36_materials.py","36_district.py","36_sound.py"):
        print("复建",target,flush=True)
        subprocess.run([sys.executable,"-B","sources/"+target],check=True,cwd=work,timeout=160,
                       creationflags=getattr(subprocess,"CREATE_NO_WINDOW",0))
    left={p.name:sha(p) for p in (ROOT/prefix).glob("36_*") if p.is_file()}
    right={p.name:sha(p) for p in (work/prefix).glob("36_*") if p.is_file()}
    if left!=right:raise RuntimeError("复建不一致 "+str([k for k in set(left)|set(right) if left.get(k)!=right.get(k)]))
    for key in sorted(left):report["files"].append({"file":key,"bytes":(work/prefix/key).stat().st_size,"sha256":left[key]})
    name=PROOF/"36_rebuild.json"
    name.write_text(json.dumps(report,indent=2,ensure_ascii=False)+"\n",encoding="utf-8")
    print("独立复建字节相同",len(left),"份")
    return {"name":"rebuild","exit":0,"log":"proof/"+name.name,"log_sha256":sha(name),"verdict":"通过"}

def edit_replay(blender,godot):
    tag=str(time.time_ns())
    start=ROOT/".local"/("36_edit_"+tag)
    p=Path("project/districts/glass_deep/36_slatequay/data")
    old={path.name:sha(path) for path in (ROOT/p).glob("36_*") if path.is_file()}
    b=sha(next((ROOT/"sources").glob("36_*_米制母件.blend")))
    results=[run("edit",[blender,"--background","--factory-startup","--disable-autoexec","--threads","2",
        "--python-exit-code","1","--python","sources/36_to_game.py","--","--session",tag,"--verify"],"高低档 6")]
    tip=json.loads((ROOT/p/"36_catalog.json").read_text(encoding="utf-8"))["creel"]["bounds_m"][1][1]
    results.append(run("port",[godot,"--headless","--path","project","--log-file",LOG/"gd_port.log",
        "--script","res://tests/36_port_read.gd","--","--tip36="+str(tip)],"三类母件回送 6 个网格，异常 0",start))
    after={path.name:sha(path) for path in (ROOT/p).glob("36_*") if path.is_file()}
    if old!=after or b!=sha(next((ROOT/"sources").glob("36_*_米制母件.blend"))):
        raise RuntimeError("试编污染工作工程")
    results[-1]["isolated_changes"]=[k for k in sorted(old) if old[k]!=sha(start/p/k)]
    if results[-1]["isolated_changes"]!=["36_catalog.json","36_kit.json","36_kit.w36"]:
        raise RuntimeError("试编文件范围异常")
    return results

def module_only(root,godot):
    host=root/"mount"
    target=host/"project"
    module=Path("districts/glass_deep/36_slatequay")
    kept=copy_project(PROJECT/module,target/module)
    (target/"tests").mkdir()
    shutil.copyfile(PROJECT/"tests/36_mount.gd",target/"tests/36_mount.gd")
    (target/"project.godot").write_text('config_version=5\n[application]\nconfig/name="36_mount"\n[debug]\nfile_logging/enable_file_logging=false\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n',encoding="utf-8")
    result=run("mount",[godot,"--headless","--path","project","--log-file",LOG/"gd_mount.log",
               "--script","res://tests/36_mount.gd","--","--load-visuals"],"独立挂载异常 0",host)
    result["module_files"]=len(kept)
    return result

def main():
    a=argparse.ArgumentParser()
    a.add_argument("--godot",required=True,type=Path)
    a.add_argument("--blender",type=Path)
    a.add_argument("--import-only",action="store_true")
    a.add_argument("--rebuild",action="store_true")
    opts=a.parse_args()
    guard()
    godot=opts.godot.resolve(strict=True)
    root=LOG/("light_"+str(time.time_ns()))
    clean=root/"project"
    kept=copy_project(PROJECT,clean)
    results=[]
    # 无可导入模型、音图或动画源件，--import 仅扫描脚本与原生工程。真实图形及重型任务不在此脚本内。
    report=run("import",[godot,"--headless","--path","project","--import","--log-file",LOG/"gd_import.log"],"Godot Engine",root)
    imported=list((clean/".godot/imported").glob("*"))
    if imported:raise RuntimeError("导入缓存有转换资产，保留检查")
    report.update({"input_files":len(kept),"converted":len(imported),"scan_scope":"临时轻量副本，无通用模型或图像音频导入器输入"})
    results.append(report)
    if opts.import_only:
        print("导入扫描工程文件",len(kept),"转换资产",len(imported))
        return
    if opts.rebuild:results.append(reproduction(root/"rebuild"))
    if opts.blender:
        results.append(run("blender",[opts.blender.resolve(strict=True),"--background","--factory-startup","--disable-autoexec","--threads","2",
                "--python-exit-code","1","--python","sources/36_blender.py","--","--only-check"],"回读母件"))
        if opts.rebuild:results.extend(edit_replay(opts.blender.resolve(strict=True),godot))
    for test,marker in [("inspect","非街面实体支承复核"),("fit","装配异常 0"),("sight","饭堂→热碗"),("clearance","低档 拦路实物 0"),("channels","通道异常 0")]:
        results.append(run(test,[sys.executable,"-B","sources/36_"+test+".py"],marker))
    results.append(module_only(root,godot))
    cycle="--cycle36="+str(time.time_ns())
    for label,script,marker,extra in CASES:
        args=[godot,"--headless","--path","project","--log-file",LOG/("gd_"+label+".log"),"--script","res://tests/"+script+".gd"]
        if extra:args+=["--",*extra]
        if label in ("input","reenter"):args+=[cycle]
        results.append(run(label,args,marker,root))
    trace=clean/".slatequay36/test36_trace/36_travel.csv"
    if not trace.exists() or len(trace.read_text(encoding="utf-8").splitlines())<3000:raise RuntimeError("缺少实际轨迹")
    shutil.copyfile(trace,PROOF/trace.name)
    # 独立项目默认主场景的常规启动路径，使用独立访客槽；不运行图形模式。
    results.append(run("guest",[godot,"--headless","--path","project","--log-file",LOG/"gd_guest.log",
                         "--quit-after","90","--","--guest","--load-visuals","--check-entry36"],"独立试玩入口就绪",root))
    if any((clean/".slatequay36"/s).exists() for s in ("local","guest")):raise RuntimeError("预期不写演示槽")
    output={"contract":"GT-D1.1-N","owner":"36_slatequay","scope":"无窗口、静态网格和离线源件。无显卡帧率与手机数据。",
            "python":sys.version.split()[0],"numpy":__import__("numpy").__version__,
            "project":{rel.as_posix():sha(path) for rel,path in kept},"tests":results,"travel_sha256":sha(trace)}
    (PROOF/"36_run.json").write_text(json.dumps(output,indent=2,ensure_ascii=False)+"\n",encoding="utf-8")
    print("轻量独立复核完成",len(results),"项，原始输出在 proof。")

if __name__=="__main__":main()
