"""仅由第 21 组工作根生成一次 R5.1.0。默认只检查输入，--build 才落盘。
分卷只含原始载荷，卷、卷索引、回读试验与最终清单各自留在外层，避免循环校验。
"""
import importlib.util
import io
import json
import os
import re
import shutil
import stat
import subprocess
import sys
import zipfile
from datetime import datetime
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]
SPEC=importlib.util.spec_from_file_location("moss21_restore",ROOT/"sources/21_restore.py")
R=importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(R)
VERSION=R.VERSION
DEST=ROOT/"handoff"/VERSION
TMP=ROOT/".run21"
MESH="project/districts/glass_deep/21_mossdelta/"
GODOT=ROOT.parents[4]/".tools/godot-4.8/Godot_v4.8-stable_win64_console.exe"
PART_SIZE=1024*1024

OLD=("walk_first","keys_first","keys_camera","keys_camera2","verify_first","verify_cycle2","verify_cycle3",
     "relay_first","ledger_first","wet_first","crossing_first","water_section")
LOGS={
    "geometry":"异常 0","probes":"命中 1600 缺失 0","assembly":"简化版在内 33  三角面 57160  结构异常 0",
    "shader":"异常 0。未做 GPU 编译或渲染","sound":"弱引用仍在 0，异常 0","smoke":"仍被引用的音频 0 / 15",
    "inputs":"五个旁支空间，异常 0","ledger":"21_LEDGER_OK","views":"实测 40，实际截图 0，异常 0",
    "bench_guard":"无窗口仅检查脚本可加载","walk":"按米格交叉复核","game":"21_GAME_OK",
    "wet":"21_GAME_OK","verify":"21_VERIFY_OK","relay":"21_RELAY_OK","suite":"21_SUITE_OK",
    "workshop":"21_WORKSHOP_OK","models":"三角面 57160","audio_build":"water"
}
PENDING=[
    "总控排期后在工作副本冷导入，检查 OpenGL 3 Compatibility 驱动编译、真实远中近、明暗、低档、丰水及转角画面。",
    "获准角色与动作接入后核肩后镜头、脚底、脸部和器物接触。当前仅有外部角色接点。",
    "总控排期后验证两档 GPU 长测、帧时间、峰值显存、实体手柄、手机与外放听感。",
    "正式字体、PCK 非资源筛选、宿主存储和总装接口联调、收件及发布尚未执行。"
]

def inside(path):
    """所有可写目标和输入必须是本组真实目录，拒绝重解析点。"""
    if ROOT.name!=R.OWNER or ROOT.parent.name!="jobs":raise RuntimeError("只允许从本组制作根打包")
    rel=path.relative_to(ROOT)
    if ".." in rel.parts or not path.resolve().is_relative_to(ROOT):raise ValueError("本组目录越界")
    cursor=ROOT
    for name in rel.parts:
        cursor=cursor/name
        if cursor.is_symlink() or (cursor.exists() and getattr(cursor.stat(follow_symlinks=False),"st_file_attributes",0)&stat.FILE_ATTRIBUTE_REPARSE_POINT):
            raise ValueError("拒绝目录链接 "+name)
    return path

def private(key,data):
    for signature in (rb"(?i)[a-z]:[\\/]Users[\\/]",rb"(?i)[a-z]:[\\/]Documents[\\/]",
                      rb"(?i)[a-z]:[\\/].{1,90}\.worktrees[\\/]",rb"(?i)(?:/home|/Users)/[^/]+/"):
        if re.search(signature,data):raise ValueError("交件含个人路径 "+key)
    for path in {str(ROOT),ROOT.as_posix()}:
        if any(path.encode(enc) in data for enc in ("utf8","utf-16le")):raise ValueError("含工作区路径 "+key)
    if key.endswith((".m21",".pcm21",".blend")):return
    text=data.decode("utf-8-sig")
    if key.startswith("project/"):
        if re.search(r"(?i)(?<![\w])[a-z]:[\\/]|user://|(?m:^\s*class_name\b)",text):
            raise ValueError("运行路径或全局类冲突 "+key)
        for match in re.findall(r'res://([^"\s]+)',text):
            if not match.startswith(("demo/","tests/","districts/glass_deep/21_mossdelta/")):
                raise ValueError("工程外引用 "+key)

def row(key,data):
    return {"path":key,"bytes":len(data),"sha256":R.sha(data)}

def encode(data):
    return (json.dumps(data,indent=2,ensure_ascii=False)+"\n").encode("utf8")

def write_once(path,blob):
    inside(path)
    path.parent.mkdir(exist_ok=True,parents=True)
    with path.open("xb") as f:f.write(blob)
    if path.read_bytes()!=blob:raise RuntimeError("写后回读不合 "+path.name)

def collect():
    inside(DEST)
    inside(TMP)
    files={}
    def put(src,target=None):
        name=target or src
        R.member(name)
        if name in files:raise ValueError("重复输入 "+name)
        data=inside(ROOT/src).read_bytes()
        if not data:raise ValueError("空文件 "+name)
        private(name,data)
        files[name]=data
    put("project/project.godot")
    for key in ("audio.gd","files.gd","guest.gd","guest.tscn","hud.gd"):
        put("project/demo/21_"+key)
    put(MESH+"module.tscn")
    for stem in ("catch","court","delta","land","mesh","shoal","watershed"):
        put(MESH+"21_"+stem+".gd")
    for stem in ("craft","current","veil"):put(MESH+"21_"+stem+".gdshader")
    for stem in ("21_routes","21_shallows","assembly","contact","game","geometry","inputs","ledger","perf",
                 "probes","relay","shader","sound","verify","walk","wet"):
        put("project/tests/"+stem+".gd")
    for file in ("audio.json","headless.ps1","models.json","pack.py","relay.ps1","restore.py","river_sound.py",
                 "sculpt.py","suite.ps1","workshop.blend","workshop.ps1","workshop.py","资料核对.md","试玩与复测.md"):
        put("sources/21_"+file)
    for doc in ("R5_START.md","R5_IMPROVE.md"):put(doc,"sources/"+doc)
    put("proof/21_验收说明.md")
    put("licenses/21_来源与授权.md")
    for stem in OLD:put(f"proof/21_{stem}.log",f"proof/history/21_{stem}.log")
    for stem,marker in LOGS.items():
        name="proof/21_"+stem+".log"
        put(name)
        log=files[name].decode("utf-8-sig")
        if marker not in log or re.search("SCRIPT ERROR|ERROR:|leaked at exit|_FAILED",log):
            raise ValueError("证据缺失或未通过 "+name)
    if files["proof/21_suite.log"].decode("utf-8-sig").count("通过  ")!=15:raise ValueError("轻测数量不合")
    if files["proof/21_relay.log"].count(b"21_RELAY_LEG_OK")!=4:raise ValueError("跨进程记录不完整")
    assets=set()
    for stem,prefix,field,ext,count in (("models",MESH+"craft/","key",".m21",33),("audio","project/demo/audio/","name",".pcm21",15)):
        index=json.loads(files["sources/21_"+stem+".json"])
        if len(index)!=count:raise ValueError("原件索引数量异常 "+stem)
        if stem=="models" and len({k["key"].removesuffix("_lo") for k in index})!=23:raise ValueError("模型去重错误")
        for item in index:
            key=prefix+"21_"+item[field]+ext
            put(key)
            h=R.sha(files[key])
            if h!=item["sha256"] or h in assets:raise ValueError("重复或原件摘要不匹配 "+key)
            assets.add(h)
    # 防止工程新增依赖后白名单漏收。测试档、引擎缓存与 UID 一律排除。
    expected={key for key in files if key.startswith("project/")}
    actual={f.relative_to(ROOT).as_posix() for f in (ROOT/"project").rglob("*") if f.is_file()
            and not any(k.startswith(".") for k in f.relative_to(ROOT).parts) and f.suffix not in (".uid",".import")}
    if expected!=actual:raise ValueError("运行依赖清单有偏差 "+str(expected^actual))
    return dict(sorted(files.items()))

def archive(files):
    target=io.BytesIO()
    with zipfile.ZipFile(target,"w") as z:
        for key,content in files.items():
            info=zipfile.ZipInfo(key,(2000,1,1,0,0,0))
            info.create_system=3
            info.external_attr=0o100644<<16
            z.writestr(info,content,compress_type=zipfile.ZIP_DEFLATED,compresslevel=6)
    return target.getvalue()

def fresh_tests(base):
    if not GODOT.is_file():raise FileNotFoundError("缺少本机专用 Godot 控制台程序")
    shell=shutil.which("pwsh")
    if not shell:raise FileNotFoundError("缺少 PowerShell 7")
    home=inside(base/".run21")
    home.mkdir()
    env=os.environ.copy()
    for k in ("APPDATA","LOCALAPPDATA","XDG_DATA_HOME","XDG_CONFIG_HOME","XDG_CACHE_HOME","TEMP","TMP","HOME","USERPROFILE"):
        env[k]=str(home)
    result=[]
    for case,mark in (("smoke","仍被引用的音频 0 / 15"),("verify","21_VERIFY_OK"),("relay","21_RELAY_OK")):
        script="21_relay.ps1" if case=="relay" else "21_headless.ps1"
        args=[shell,"-NoProfile","-NonInteractive","-File","sources/"+script,"-Godot",str(GODOT)]
        if case!="relay":args+=["-Test",case,"-Timeout","240"]
        p=subprocess.run(args,cwd=base,env=env,capture_output=True,creationflags=getattr(subprocess,"CREATE_NO_WINDOW",0))
        out=(p.stdout+p.stderr).decode("utf-8-sig")
        if p.returncode or mark not in out or "SCRIPT ERROR" in out or "leaked at exit" in out:
            print(out,flush=True)
            raise RuntimeError("还原副本自测失败 "+case)
        result+=["\n回读副本实际运行 | "+case+" | 退出码 "+str(p.returncode),out.rstrip()]
        print("还原副本通过",case,flush=True)
    return "\n".join(result)+"\n"

def pack(files):
    if DEST.exists():raise FileExistsError("固定版本已存在，不重写")
    stamp=datetime.now().strftime("%Y%m%d_%H%M%S_%f")
    trial=inside(TMP/("package_"+stamp))
    stage=inside(trial/"stage")
    restore=inside(trial/"restore")
    fault=inside(trial/"fault")
    stage.mkdir(parents=True,exist_ok=False)
    for key,data in files.items():write_once(stage/key,data)
    content=archive(files)
    manifest={"owner":R.OWNER,"version":VERSION,"bytes":len(content),"sha256":R.sha(content),
              "parts":[],"contents":[row(key,data) for key,data in files.items()],
              "excluded":["proof/volumes/","proof/21_bundle.json","proof/21_roundtrip.log","ready.json"]}
    for n,offset in enumerate(range(0,len(content),PART_SIZE),1):
        key=f"proof/volumes/21_{VERSION}.zip.{n:03d}"
        blob=content[offset:offset+PART_SIZE]
        manifest["parts"].append(row(key,blob))
        write_once(stage/key,blob)
        # 注错只针对一次性试验目录里的副本。
        write_once(fault/key,(bytes([blob[0]^1])+blob[1:]) if n==1 else blob)
    for target in [stage,fault]:write_once(target/"proof/21_bundle.json",encode(manifest))
    try:R.read_volumes(fault,inside(trial/"refused"))
    except ValueError as e:
        if not str(e).endswith(".zip.001") or (trial/"refused").exists():raise
        rejected="第 1 卷另存副本翻转一个位，解卷前已拦下。"+str(e)
    else:raise RuntimeError("坏卷检查未拦截")
    R.read_volumes(stage,restore)
    if any(restore.joinpath(k).read_bytes()!=v for k,v in files.items()):raise ValueError("还原后载荷差异")
    verified=[f"21 · {VERSION} 独立回读与重建",rejected,
        f"分卷 {len(manifest['parts'])}，有效载荷 {len(files)}，压缩包字节数 {len(content)}，SHA-256 {manifest['sha256']}。",
        "各卷长度、SHA-256、重组摘要、ZIP 目录与 CRC 及逐文件落盘回读均已核对。以下为新目录里的独立执行。"]
    proof="\n".join(verified)+"\n"+fresh_tests(restore)+"21_ROUNDTRIP_OK\n"
    private("proof/21_roundtrip.log",proof.encode("utf8"))
    write_once(stage/"proof/21_roundtrip.log",proof.encode("utf8"))
    if collect()!=files:raise ValueError("封装期间原件发生变化，保留暂存件，未交接")
    records=[row(f.relative_to(stage).as_posix(),f.read_bytes()) for f in sorted(stage.rglob("*")) if f.is_file()]
    tests=[]
    for case,code in (("suite","15 项本机串行轻测"),("verify","九接口、跨层、实走、交互和故障恢复"),
            ("walk","三条岔路去重与双季回程"),("game","枯水短线模拟按键"),("wet","测水庐实走及丰水精简夜间短线"),
            ("relay","四个独立进程存退续行"),("ledger","双代损坏与字段验证"),("smoke","实际主场景启动与退出"),
            ("views","固定机位与三瀑空间检查，零截图"),("sound","无窗口音频格式与释放"),
            ("workshop","后台校核与重新打开母件"),("roundtrip","分卷重组、新目录复跑与坏卷拦截")):
        tests.append({"name":code,"status":"passed","proof":"proof/21_"+case+".log"})
    ready={"contract":"GT-D1.0","owner":R.OWNER,"version":VERSION,"entry":R.ENTRY,"depends_on":[],
           "files":records,"tests":tests,"pending":PENDING}
    # 同级其余文件、卷、校验原始输出全部封定后才写主清单。
    write_once(stage/"ready.json",encode(ready))
    R.verify_ready(stage)
    R.read_volumes(stage)
    inside(DEST.parent).mkdir(exist_ok=True)
    if inside(DEST).exists() or inside(stage).resolve().parent!=inside(trial).resolve():raise RuntimeError("版本位置冲突")
    stage.rename(DEST)
    R.verify_ready(DEST)
    R.read_volumes(DEST)
    print("21_HANDOFF_READY",DEST.relative_to(ROOT).as_posix())

if __name__=="__main__":
    if sys.argv[1:] not in ([],["--build"]):raise SystemExit("仅支持只读检查或 --build")
    blobs=collect()
    print("21_INPUT_OK | 文件",len(blobs),"| 原始字节",sum(map(len,blobs.values())),flush=True)
    if sys.argv[1:]:pack(blobs)
