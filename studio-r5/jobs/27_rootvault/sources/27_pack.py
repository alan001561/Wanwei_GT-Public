"""定版、分卷、自检。只接收本组的既有原件和本机无窗口实测。不会登录或上传。"""
from rv27_testbench import *

def inventory(base,rows):
    names={r["path"]:r for r in rows}
    require(all(name in names for name in (
        "project/project.godot","project/"+ENTRY[6:],"project/tests/verify.gd",
        "sources/27_百草母本.blend","sources/27_交接与复跑.md","sources/research/27_资料取舍.md",
        "licenses/27_授权记录.md","licenses/27_原创去重.json","proof/27_复测说明.md",
        "proof/27_blend.json","proof/27_audio.json","proof/27_walk.csv","proof/27_run.json")),
        "必需的入口、授权、原件、复跑说明或证据缺失")
    inspect_bytes(base,rows)
    start=read_json(base/"proof/27_run.json")
    project=[r for r in rows if r["path"].startswith("project/")]
    require(start["project_digest"]==digest(project) and start["project_files"]==len(project),
            "当前工程与实测版本不同，请先运行 evidence")
    require(start["raw_checked"] and start["fresh_start"] and start["all_passed"] and
            not any(start[x] for x in ["wrote_guest_slot","render","import"]),"轻量验证范围不一致")
    require([r["case"] for r in start["runs"]]==list(RUNS),"用例不全")
    for run in start["runs"]:
        log="proof/27_"+run["case"]+".log"
        require(names[log]["sha256"]==run["stdout_sha256"] and run["exit"]==0 and run["log_errors"]==0,
                "实测输出与记录不一致 "+log)
    data=validate_reports(base/"proof")
    geometry=read_json(base/"proof/27_metrics.json")
    audio=read_json(base/"proof/27_audio.json")
    blend=read_json(base/"proof/27_blend.json")
    ledger=read_json(base/"licenses/27_原创去重.json")
    require(geometry["geometry"]["bad_area"]==geometry["geometry"]["wrong"]==geometry["geometry"]["uv"]==0,"网格异常")
    require(geometry["shell"]["unexpected_edges"]==0 and geometry["shell"]["allowed_gate_edges"]==40
            and geometry["hardware"]["tethers"]==10 and geometry["hardware"]["intersections"]==0,"岩层或悬索异常")
    require(geometry["transfer"]["variants"]==36 and min(geometry["transfer"]["canopy_min_m"],
            geometry["transfer"]["root_min_m"])>.02,"移栽时叶尖或根团余量不足")
    mother=names["sources/27_百草母本.blend"]
    require(blend["readback"]==blend["attributes_verified"]==60 and blend["libraries"]==blend["absolute_user_paths"]==0
            and mother["sha256"]==blend["sha256"] and mother["bytes"]==blend["bytes"] and len(audio)==14,"母本或声音缺失")
    all_resources={r["path"].rsplit("/",1)[-1]:r["sha256"] for r in project if r["path"].endswith(".res")}
    observed={}
    for group in ledger["items"].values():
        for item in group:
            require(item["file"] not in observed and item["observed"],"授权表重复或未观察到 "+item["file"])
            observed[item["file"]]=item["sha256"]
    require(ledger["authored_sets"]==ledger["observed_sets"]==len(ledger["items"]) and
            ledger["external_included"]==0 and observed==all_resources and
            len(observed)==data["stocktake"]["native_resource_count"],"授权表和运行资源不对应")
    require(len({v for v in all_resources.values()})==len(all_resources),"存在完全重复的运行原件")
    counts={"authored":ledger["authored_sets"],"instantiated_or_play_requested":ledger["observed_sets"],
            "runtime_resources":len(observed),"external_candidates":9,"external_obtained":0,
            "external_included":0,"formal_integration_verified":0,"groups":ledger["counts"]}
    return data,counts,start

def damage_test(stage,work,index):
    # 故障只写入一次性试验卷，不能修改封卷及任何已有副本。
    trouble=work/"trial"
    (trouble/PART_DIR).mkdir(parents=True,exist_ok=False)
    shutil.copyfile(stage/CATALOG,trouble/CATALOG)
    for part in index["parts"][:2]:
        dest=trouble/part["path"]
        shutil.copyfile(stage/part["path"],dest)
    damaged=index["parts"][1]["path"]
    with (trouble/damaged).open("r+b") as stream:
        stream.seek(4096)
        b=stream.read(1)
        stream.seek(4096)
        stream.write(bytes([b[0]^1]))
    try:
        restore_snapshot(trouble,trouble)
    except ValueError as error:
        require(str(error)=="分卷摘要不符 "+damaged and not any((trouble/"snapshot").iterdir()),
                "未能正确拒绝坏卷")
        print("故障注入　",str(error),"　释放的正文文件数 0",flush=True)
        return {"part":2,"offset":4096,"diagnosis":str(error),"extracted_before_abort":0}
    raise ValueError("没有拦下坏卷")

def records(data):
    labels={"scene":"新档启动","verify":"接口、边口、分层、存档与故障恢复","walk":"去重长路和四口往返",
            "input":"试玩事件、镜头和音路","journey":"小屏手札和两次存退","outing":"连续到访与路歇",
            "effects":"移栽、药屉和同席","contract":"地址筛选与双实例隔离","cavity":"各档在场岩壳和四口视线",
            "lens":"路缘与工位的镜头中轴、近裁四角、终点与帘面切换","cost":"无窗口 CPU 与静态内存",
            "stocktake":"资源挂接与播放请求","review":"几何、触地、布帘、水向、悬索及岩层边界","audio":"合成音频、单声道和循环端点",
            "blend":"可编辑母本回读","clean":"分卷恢复副本独立启动和接口复验","restore":"分卷回读与坏卷定位"}
    result=[]
    for k,name in labels.items():
        record=dict(id=k,name=name,failures=0,evidence="proof/27_"+k+(".log" if k=="scene" else ".json"))
        if k=="review":record["evidence"]="proof/27_metrics.json"
        if k in data and "checks" in data[k]:record["checks"]=data[k]["checks"]
        if k=="walk":record.update(unique_m=data[k]["unique_m"],gates=data[k]["gates"],physics_rays=data[k]["physics_rays"])
        if k=="cost":record.update(checks=data[k]["tests"],headless_only=True,peak_static_bytes=data[k]["peak"])
        result.append(record)
    return result

def main(dry=False):
    require(not IN_HANDOFF,"请在本组工作根封卷")
    require(ROOT.name==OWNER,"仅允许在 27_rootvault 组根封卷")
    if HANDOFF.exists():
        print("此版本已存在，仅核对，不重写。")
        audit(HANDOFF)
        return
    checkpoint=new_local("p_"+stamp())
    stage=checkpoint/"staged"
    stage.mkdir()
    rows=collect(ROOT,author=True)
    data,counts,start=inventory(ROOT,rows)
    print("正文检查　",len(rows),"文件，原创单元",counts["authored"],"无个人路径或缓存",flush=True)
    copy_rows(ROOT,stage,rows)
    index=write_archive(stage,rows,checkpoint)
    negative=damage_test(stage,checkpoint,index)
    proof_dir=checkpoint/"readback"
    proof_dir.mkdir()
    restored,report=restore_snapshot(stage,proof_dir)
    report["damaged_volume_trial"]=negative
    write_new(stage/RECOVERY,report)
    print("回读　",report["volumes"],"卷，",report["files"],"份正文，重组",report["archive_bytes"],"字节",flush=True)
    # 仅在新恢复的快照里创建隔离测试槽。交件的 project 仍然干净。
    require(not (restored/"project/.godot").exists(),"卷内混入引擎缓存")
    messages=[]
    for name in ("scene","verify"):
        output,after=run_engine(name,restored,proof_dir)
        messages.append(output)
        print("还原后",name,output.strip().splitlines()[-1],flush=True)
    require(after["checks"]==data["verify"]["checks"] and after["groups"]==data["verify"]["groups"]
            and after["pair_yields"]==data["verify"]["pair_yields"],"重组后验收或实际采收数据不同")
    require(all(row(restored,restored/r["path"])==r for r in rows),"回读演练变更了原件")
    require(not (restored/"project/.27_guest").exists(),"测试槽没有隔离")
    write_new(stage/"proof/27_clean.log","\n".join(messages))
    write_new(stage/"proof/27_clean.json",dict(owner=OWNER,version=VERSION,source="分卷校验后复原的工程",
        cold_start=True,guest_slot=False,cache_before=False,render=False,checks=after["checks"],failures=after["failures"],
        elapsed_ms=after["elapsed_ms"],project_digest=start["project_digest"],files_rechecked=len(rows),
        log_sha256=filehash(stage/"proof/27_clean.log")))
    require(collect(ROOT,author=True)==rows,"封卷期间作者副本发生变化")
    files=collect(stage)
    manifest={
        "contract":CONTRACT,"owner":OWNER,"version":VERSION,"entry":ENTRY,"depends_on":[],
        "state":"独立无窗口复测及分卷验证完成，等待主控实绘、收件与集成",
        "engine":start["godot"],"standalone":"res://demo/27_visit.tscn","files":files,
        "files_digest":digest(files),"project_digest":start["project_digest"],"assets":counts,
        "tests":records(data),"recovery":{"catalog":CATALOG,"result":RECOVERY,"volumes":report["volumes"]},
        "pending":[
            "主控错峰进行编辑器重型导入，核查引擎与目标平台的资源导入。未运行 Godot 4.7.2。",
            "排期机使用 OpenGL 兼容渲染，复拍远中近、最差转角、明暗、轻量与精细档和留席前后，实测 GPU 与帧时。",
            "本组没有取得获准的现成人体和骨骼，尚待隔离人物接触、动画、遮脸及逆光核验。",
            "实际移动设备、系统字体回退、多点触控、手柄硬件和手机外放未验。",
            "主控收件、加一次世界偏移、接入正式角色、跨区通口、总装及正式游戏体验均未验。未发布、未中转。"
        ]}
    if dry:
        audit(stage,trial=manifest)
        print("预检完成，未封版，未落 ready.json。")
        return
    # 唯一清单是定版树内最后一次写入。通过复核后仅将这棵全新目录原子改名。
    write_new(stage/"ready.json",manifest)
    audit(stage)
    target=safe_path(ROOT,HANDOFF)
    candidate=safe_path(ROOT,stage)
    require(candidate.parent==checkpoint and candidate.name=="staged" and checkpoint.parent==LOCAL.resolve(),"暂存位置有误")
    require(target.parent==ROOT/"handoff" and target.name==VERSION and not target.exists(),"已有版本或目标不合法")
    target.parent.mkdir(exist_ok=True)
    require(target.parent.resolve()==ROOT/"handoff","目标目录不允许是外部链接")
    candidate.rename(target)
    print("已定版　Wanwei_GT/jobs/"+OWNER+"/handoff/"+VERSION+"/")
    audit(target)

if __name__=="__main__":
    require(sys.argv[1:] in ([],["--preflight"]),"仅接受 --preflight 或定版")
    main("--preflight" in sys.argv)
