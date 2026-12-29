"""只运行本组轻量无窗口用例。所有引擎子进程使用本组的临时用户目录。"""
import subprocess
import sys
from rv27_delivery import *

def run_local(command, base, environment=None):
    env=os.environ.copy()
    for key,suffix in {
        "USERPROFILE":"home", "HOME":"home", "APPDATA":"roaming", "LOCALAPPDATA":"cache",
        "TMP":"temp","TEMP":"temp","BLENDER_USER_CONFIG":"config","BLENDER_USER_DATAFILES":"data"
    }.items():
        dest=safe_path(ROOT,LOCAL/suffix)
        dest.mkdir(exist_ok=True,parents=True)
        env[key]=str(dest)
    env.update(PYTHONUTF8="1",PYTHONDONTWRITEBYTECODE="1",OPENBLAS_NUM_THREADS="1",OMP_NUM_THREADS="1")
    if environment:env.update(environment)
    reply=subprocess.run([str(a) for a in command],cwd=base,env=env,
        stdout=subprocess.PIPE,stderr=subprocess.STDOUT,check=False,timeout=180,
        creationflags=getattr(subprocess,"CREATE_NO_WINDOW",0))
    stdout=reply.stdout.decode("utf8").replace("\r\n","\n")
    if reply.returncode or scan_errors(stdout):
        print(stdout[-2500:])
        raise RuntimeError("本组用例输出有误，退出码 "+str(reply.returncode))
    return stdout

def scan_errors(text):
    return re.search(r"^(?:\s*(?:SCRIPT |SHADER )?(?:ERROR|WARNING):|失败　|Traceback )|leaked at exit|still in use at exit",text,re.M)

def engine():
    src=Path(os.environ["ROOTVAULT_ENGINE_27"])
    require(src.is_file() and src.name=="Godot_v4.8-stable_win64_console.exe","请由 27_local.ps1 指向本轮本机引擎")
    return src

def run_engine(case, work, stage):
    require(case in RUNS,"不是无窗口测试任务")
    log=stage/("27_"+case+".log")
    args=["--quit-after","360","--","--guest","--27-smoke"] if case=="scene" else ["--script","res://tests/"+case+".gd"]
    out=run_local([engine(),"--headless","--path","project","--log-file",log]+args,work)
    require(not scan_errors(log.read_text(encoding="utf8")),"日志中出现异常 "+case)
    require("Godot Engine v4.8.stable.official.6b1d9928d" in out,"与本轮实际版本不同")
    report={"failures":0}
    if case=="scene":
        require("独立启动" in out and "试玩输入 true" in out and "(-4096.0, -228.0, 4096.0)" in out,"新档未从入口启动")
    else:
        f=work/"project"/".27_test"/("27_"+case+".json")
        report=read_json(f)
        mark="异常 0" if case in ("contract","stocktake") else "失败 0"
        require(report["failures"]==0 and mark in out and not report.get("missing",[]),"无窗口失败 "+case)
    return out,report

def validate_reports(proof):
    data={k:read_json(proof/("27_"+k+".json")) for k in RUNS if k!="scene"}
    for name in RUNS:
        text=(proof/("27_"+name+".log")).read_text(encoding="utf-8-sig")
        require(not scan_errors(text) and "Godot Engine v4.8" in text,"引擎日志不符合要求 "+name)
    require(all(d["failures"]==0 for d in data.values()),"尚有失败用例")
    require(data["verify"]["checks"]>3000 and data["walk"]["unique_m"]>=6000 and data["walk"]["gates"]==4,"核心验收不足")
    pairs=data["verify"]["pair_yields"]
    require(len(pairs)==12 and all(len(r)==12 for r in pairs) and
            all(pairs[a][b]==[pairs[a][a][0]+int(a!=b),pairs[b][b][1]+int(a!=b)]
                for a in range(12) for b in range(12)),"十二味实际入篓对照不符")
    require(data["outing"]["sites"]==85 and data["outing"]["stops"]==16,"驻点覆盖不足")
    require(data["contract"]["cells"]==256 and len(data["contract"]["rows"])==512,"地址筛选未完成")
    cavity=data["cavity"]
    require(len(cavity["samples"])==188 and cavity["checks"]==cavity["hits"]+cavity["gate_aperture"]==230112
            and cavity["uncovered"]==cavity["beyond_far"]==0 and len(cavity["quality"])==2
            and all(len(sample["directions"])==4 for sample in cavity["quality"]),"两档岩层或拱口未闭合")
    require(data["journey"]["layout_observed"] and data["journey"]["botanical_pages"]==24,"手札布局没有观测值")
    require(data["journey"]["play_targets"]>=19 and data["journey"]["min_play_button_px_at_640"]>=35.,"小屏实操按钮不足")
    require(len(data["journey"]["mix_waits_ms"])==3 and len(data["stocktake"]["releases"])==12 and
            all(r[1]>=3 and r[3]==0 for r in data["stocktake"]["releases"]),"混音播放实例仍在使用")
    lens=data["lens"]
    require(lens["stations"]>=400 and lens["cameras"]*5==lens["rays"] and len(lens["changes"])==36
            and not lens["contacts"] and all(r[1] for r in lens["changes"]),"山道镜头、终点或阴帘有穿入")
    require(data["cost"]["headless_only"] and len(data["cost"]["logic_samples"])==4 and
            all(len(r["us_as_ms"])==288 for r in data["cost"]["logic_samples"]),"逻辑耗时样本不完整")
    require(len(data["effects"]["flavor"])==12,"十二味未齐")
    require(len(data["effects"]["transfer_classes"])==36 and len(data["effects"]["transfer_curves"])==3 and
            all(len(curve)==241 for curve in data["effects"]["transfer_curves"].values()),"移栽轨迹有缺漏")
    require(data["stocktake"]["missing"]==[] and len(data["stocktake"]["observed"])==data["stocktake"]["native_resource_count"],"有资源未挂接")
    return data
