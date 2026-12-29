"""固定版交付工具。依次用 stage、seal、audit。只接受本组根，已封版本绝不覆盖。"""
from pathlib import Path
import json,hashlib,importlib.util,sys,shutil,io,zipfile,re
ROOT=Path(__file__).resolve().parents[1]
OWNER="38_orchidshade"
VERSION="R5.38.1.0"
ENTRY="res://districts/glass_deep/38_orchidshade/module.tscn"
CONTRACT="GT-D1.1-N"
if ROOT.name!=OWNER:raise ValueError("请在本组制作根使用封装脚本，分卷复原使用 38_restore.py。")
restore_spec=importlib.util.spec_from_file_location("restore38",ROOT/"sources/38_restore.py")
recovery=importlib.util.module_from_spec(restore_spec)
restore_spec.loader.exec_module(recovery)
digest=recovery.digest
known={"38_inventory.json","38_masters.txt","38_horticulture.txt","38_horticulture.json","38_blender.json",
       "38_mesh_audit.json","38_audio.json","38_walk_trace.f32","38_distance.json","38_验收说明.md"}
history={"38_survey_first.txt","38_round1.txt","38_round2.txt","38_clean_first.txt","38_touch_a.txt",
         "38_grade_test.txt","38_horizon_before.txt","38_horizon_before.json","38_horizon_far.txt"}
def read(path):
    return json.loads(path.read_text(encoding='utf8'))
def dump(path,value):
    path.parent.mkdir(exist_ok=True,parents=True)
    path.write_text(json.dumps(value,ensure_ascii=False,indent=2)+"\n",encoding="utf8",newline="\n")
def ensure(rel):
    resolved=(ROOT/rel).resolve()
    if not resolved.is_relative_to(ROOT) or resolved==ROOT:
        raise ValueError("目录不在制作根")
    return resolved
def items(folder):
    return sorted((f for f in folder.rglob("*") if f.is_file() and not any(x.startswith(".") or x=="__pycache__" for x in f.relative_to(folder).parts)),key=lambda p:p.relative_to(folder).as_posix())
def rec(root,f):
    return {"path":f.relative_to(root).as_posix(),"bytes":f.stat().st_size,"sha256":digest(f)}
def check_file(f,root):
    if f.is_symlink() or not f.resolve().is_relative_to(root):
        raise ValueError("禁止跟随外部链接")
    if f.suffix.lower() in {".bak",".blend1",".pfx",".exe",".dll",".zip",".pck",".pyc",".log",".pem",".key"}:
        raise ValueError("非交件类型 "+f.name)
    if f.stat().st_size==0:raise ValueError("空文件 "+f.name)
    if f.suffix in (".md",".gd",".gdshader",".tscn",".tres",".json",".godot",".import",".txt",".ps1",".py"):
        text=f.read_text(encoding="utf-8-sig")
        if re.search(r"[A-Za-z]:[\\/](?!/)",text) or any(part in text for part in ("AppData"+"/","Users"+"\\","Users"+"/")):
            raise ValueError("本机路径 "+f.name)
        if f.suffix==".gd" and ("class_name " in text or re.search(r"https?://",text)):
            raise ValueError("模块全局名或联网 "+f.name)
        if f.suffix in (".gd",".tscn",".tres",".import",".godot") and "res://districts/" in text:
            for ref in re.findall(r'res://districts/([^"\s]+)',text):
                if not ref.startswith("glass_deep/38_orchidshade/"):
                    raise ValueError("越组资源 "+ref)
def payload():
    for top in ["project","sources","proof","licenses"]:
        folder=ensure(top)
        for f in items(folder):
            rel=f.relative_to(ROOT)
            if top=="proof":
                if f.name in history:
                    rel=Path("proof","history",f.name)
                elif f.name not in known and not f.name.startswith("38_final_"):
                    continue
            check_file(f,ROOT)
            yield f,rel

def release_status(staged):
    p=staged/"proof"
    test=read(p/"38_final_verify.json")
    audit=read(p/"38_final_structure.json")
    views=read(p/"38_final_views.json")
    ground=read(p/"38_final_ground.json")
    horizon=read(p/"38_final_horizon.json")
    touch=read(p/"38_final_touch.json")
    trace=read(p/"38_distance.json")
    inv=read(p/"38_inventory.json")
    mesh=read(p/"38_mesh_audit.json")
    assert not any((test["失败"],audit["失败"],views["失败"],mesh["异常"],ground["失败"],horizon["失败"],touch["失败"]))
    assert all(r["通过"] for r in test["测试"]) and len(test["测试"])>=76
    assert trace["独立复算米"]>=6000 and trace["文件摘要"]==digest(p/"38_walk_trace.f32")
    assert len(views["机位"])==28 and not any(r["shutter"] for r in views["机位"])
    assert len(read(p/"38_blender.json")["母件"])==24 and len(read(p/"38_horticulture.json")["园艺册"])==24
    assert inv["本组"]["合计"]==60 and inv["本组"]["QA网格数"]==mesh["网格数"]==300
    assert ground["树台与母树"]["实查"]==43 and ground["园路"]["树位"]==1024
    assert horizon["镜头范围内未命中"]==0 and not horizon["净高异常"] and len(horizon["断面"])==12
    assert touch["结束确认"] and len(touch["机位"])==11 and not any(r["快门"] for r in touch["机位"])
    assert touch["最多同屏手指数"]>=2 and sum(r["移动中"] for r in touch["机位"])>=2
    for f in p.glob("38_final_*.txt"):
        text=f.read_text(encoding="utf8")
        if "Godot Engine v4.8.stable" not in text or re.search(r"^失败|ERROR:|WARNING:",text,re.M):
            raise ValueError(f.name+" 含告警或未运行")
    assert "失败 0" in (p/"38_final_survey.txt").read_text(encoding="utf8")
    for i in [1,2,3]:
        assert "本进程批次判定失败 0" in (p/f"38_final_cycle_{i}.txt").read_text(encoding="utf8")
    tests=[
        ("本区导入与短启动","headless","38_final_import.txt"),
        ("九接口、真实输入、主支路、逆走、反例与重试","headless","38_final_verify.json"),
        ("移动坐标独立复算","local","38_distance.json"),
        ("巡园、触控、十二封信和六种尝鲜","headless","38_final_survey.txt"),
        ("落点、视线、视口、相机、逐件实例化与音频参数","headless","38_final_structure.json"),
        ("真实地貌三角面与布设点、案上手书、双股水道","headless","38_final_ground.json"),
        ("地貌视线、净高及高低档寻址，保留三百六十米初筛结果","headless","38_final_horizon.json"),
        ("触控事件从开场到翻看蜜脯包、回读与退出，未取图","headless","38_final_touch.json"),
        ("机位预检，无真绘","headless","38_final_views.json"),
        ("重启一，先梨后桃","headless","38_final_cycle_1.txt"),
        ("重启二，收脯留档","headless","38_final_cycle_2.txt"),
        ("重启三，成品重载与防重","headless","38_final_cycle_3.txt"),
        ("Blender 母件回读","background","38_blender.json"),
        ("园艺册回读","background","38_horticulture.json"),
        ("网格逐件审计","local","38_mesh_audit.json"),
        ("隔离缺卷、卷序和单字节错卷反例","local","38_clean/counterexamples.json"),
        ("分卷复原、无缓存重新导入与独立复测","headless","38_clean/check.json")]
    return {"contract":CONTRACT,"owner":OWNER,"version":VERSION,"entry":ENTRY,"depends_on":[],
            "engine":"4.8.stable.official.6b1d9928d","renderer":"gl_compatibility","coordinates":"glass_deep/local_island_m",
            "tests":[{"name":name,"mode":mode,"status":"passed","proof":"proof/"+file} for name,mode,file in tests],
            "pending":["外来授权成树原件及原始实拍叶纹未取得，随件为本组可编辑树与参数叶纹。",
                       "缺获准人物和骨骼，角色接触、表演、镜头与面部实际观感待总控。",
                       "Compatibility 真绘、晴雨暮色同机位、手柄实机、风和叶幕、真实 GPU 帧间隔与长测未排期。",
                       "图形驱动着色器编译、必要时的烘焙、真机小屏、外放与实际听感待验。",
                       "无窗口驱动未返回路树 MultiMesh 变换。已核布设点与实际坡面，画面和实例变换待图形会话复验。",
                       "4.7.2 未在本机验证。邻区收件、合口、正式集成和发布未执行。"],
            "evidence":{"verified_checks":len(test["测试"]),"unique_metres":trace["独立复算米"],
                        "walk_metres":test["实际累计米含往返"],"camera_positions_only":len(views["机位"]),
                        "touch_positions_only":len(touch["机位"]),"touch_events":touch["触摸与拖动事件数"],
                        "horizon_first_pass_over_360m":sum(r["穿出数"] for r in horizon["断面"]),
                        "horizon_out_of_camera_range":horizon["镜头范围内未命中"],"clearance_samples":horizon["净高样本"],
                        "originals":inv["本组"],"external":inv["外部素材"]}}

def negatives(candidate,table):
    # 只有负例目录包含改坏的卷。恢复、交件与候选上的原卷始终只读。
    case=ensure("work/38_bad_part_"+candidate.name.split("_")[-1])
    case.mkdir(parents=True,exist_ok=False)
    parts=case/"proof/38_volumes/38_parts.json"
    first=table["parts"][0]
    src=candidate/first["path"]
    out=case/first["path"]
    checkpoint=case/"38_不应落盘"
    record=[]
    def reject(message):
        try:recovery.unpack(case,checkpoint)
        except ValueError as exc:
            assert message in str(exc) and not checkpoint.exists(),str(exc)
            record.append(str(exc))
        else:raise ValueError("恢复工具误收异常卷")
    bad=dict(table,parts=list(reversed(table["parts"])))
    dump(parts,bad)
    reject("分卷次序不符")
    dump(parts,table)
    reject("分卷缺失")
    altered=bytearray(src.read_bytes())
    at=len(altered)//2
    altered[at]^=1
    out.write_bytes(altered)
    reject("分卷不符")
    assert digest(src)==first["sha256"] and digest(out)!=first["sha256"]
    dump(candidate/"proof/38_clean/counterexamples.json",{"独立副本":True,"卷序缺卷错卷定位":record,"修改字节偏移":at,
         "原卷摘要":digest(src),"错卷摘要":digest(out),"异常未写入恢复件":not checkpoint.exists(),"候选未变":True})
    print("隔离分卷反例",record)

def stage(candidate,restored):
    if candidate.exists() or restored.exists():
        raise ValueError("该工作批号已有候选或复原件，请使用新的核验批号。")
    candidate.mkdir(parents=True)
    source=[]
    for f,rel in payload():
        target=candidate/rel
        target.parent.mkdir(exist_ok=True,parents=True)
        shutil.copyfile(f,target)
        assert digest(f)==digest(target)
        source.append(rec(candidate,target))
    source.sort(key=lambda x:x['path'])
    assert all((candidate/"proof"/s).is_file() for s in known)
    release_status(candidate)
    buf=io.BytesIO()
    with zipfile.ZipFile(buf,'w',compression=zipfile.ZIP_DEFLATED,compresslevel=5,allowZip64=True) as z:
        for item in source:z.write(candidate/item['path'],item['path'])
    block_size=12*1024*1024
    table={"version":VERSION,"owner":OWNER,"format":"ZIP 按字节顺序切片","bytes":buf.tell(),"sha256":hashlib.sha256(buf.getbuffer()).hexdigest(),"source":source,"parts":[]}
    folder=candidate/"proof/38_volumes"
    folder.mkdir()
    buf.seek(0)
    i=0
    while True:
        data=buf.read(block_size)
        if not data:break
        i+=1
        dest=folder/("38_"+VERSION+".zip.%03d"%i)
        dest.write_bytes(data)
        table["parts"].append(rec(candidate,dest))
    dump(folder/"38_parts.json",table)
    negatives(candidate,table)
    check=recovery.unpack(candidate,restored)
    dump(candidate/"proof/38_clean/reassembled.json",check)
    print("候选分卷重读完成",check)

def seal(candidate,restored,version):
    if version.exists():raise ValueError("已封版本不可覆盖")
    if any(x.startswith(".") for x in [p.name for p in candidate.rglob("*")]):raise ValueError("候选存在隐藏项")
    table=read(candidate/"proof/38_volumes/38_parts.json")
    recovery.check_files(candidate,table["source"])
    for f,rel in payload():
        assert (candidate/rel).exists() and digest(f)==digest(candidate/rel),"候选后文件变化 "+str(rel)
    report=recovery.unpack(candidate)
    status=release_status(candidate)
    clean=candidate/"proof/38_clean"
    records=[]
    for name in ["import","verify","ground","horizon","touch","start"]:
        path=clean/("38_clean_"+name+".txt")
        text=path.read_text(encoding='utf8')
        assert "Godot Engine v4.8.stable" in text and not re.search(r"^失败|ERROR:|WARNING:",text,re.M),name
        records.append(rec(candidate,path))
    regenerated=read(clean/"38_clean_import.json")
    assert regenerated["无旧缓存"] and regenerated["纹理"]==28 and regenerated["音频"]==15 and regenerated["首次导入参数"]==["--import"]
    assert len(read(clean/"counterexamples.json")["卷序缺卷错卷定位"])==3
    for name in ["verify","ground","horizon","touch"]:
        record=clean/("38_clean_"+name+".json")
        actual=restored/("project/.38_isolated/38_last_"+name+".json")
        assert digest(record)==digest(actual) and not read(actual)["失败"]
    assert read(clean/"38_clean_touch.json")["结束确认"]
    assert read(clean/"38_clean_horizon.json")["镜头范围内未命中"]==0
    rerun=read(restored/"project/.38_isolated/38_last_verify.json")
    assert not rerun["失败"] and len(rerun["测试"])==status["evidence"]["verified_checks"]
    assert abs(rerun["单向去重米"]-status["evidence"]["unique_metres"])<.04
    assert rerun["原始轨迹"]["摘要"]==digest(candidate/"proof/38_walk_trace.f32")
    assert digest(restored/"project/.38_isolated/38_walk_trace.f32")==rerun["原始轨迹"]["摘要"]
    dump(clean/"check.json",{"复原":report,"独立重导入":"无缓存从分卷恢复，命令行重导入、主验、接地、地貌、触控和短启动","日志":records,
        "纹理音频重新生成":regenerated,"两次独立实走原始轨迹一致":True,"触控回读退出":True,"错卷拒收":True,
        "主验项":len(rerun["测试"]),"复原主验去重米":rerun["单向去重米"],"失败":rerun["失败"]})
    for f in items(candidate):check_file(f,candidate)
    version.mkdir(parents=True,exist_ok=False)
    actual=[]
    for f in items(candidate):
        dest=version/f.relative_to(candidate)
        dest.parent.mkdir(exist_ok=True,parents=True)
        shutil.copyfile(f,dest)
        assert digest(dest)==digest(f),f
        actual.append(rec(version,dest))
    status["files"]=actual
    recovery.check_files(version,status["files"])
    status["volumes"]=recovery.unpack(version)
    # 版本目录的最后一次写入。
    dump(version/"ready.json",status)
    print("固定版已封",VERSION,"文件",len(actual),"字节",sum(i["bytes"] for i in actual))
    audit(version)

def audit(version):
    info=read(version/"ready.json")
    assert [info[k] for k in ("contract","owner","version","entry","depends_on")]==[CONTRACT,OWNER,VERSION,ENTRY,[]]
    assert {str(f.relative_to(version).as_posix()) for f in version.rglob("*") if f.is_file()}==set(["ready.json"]+[i["path"] for i in info["files"]])
    assert len(info["files"])==len({i["path"] for i in info["files"]})
    recovery.check_files(version,info["files"])
    assert info["volumes"]==recovery.unpack(version)
    print("回读成功",len(info["files"]),"项，分卷",info["volumes"]["分卷数"],"清单摘要",digest(version/"ready.json"))

if __name__=="__main__":
    action=sys.argv[1]
    batch=sys.argv[2] if len(sys.argv)==3 else "01"
    if not re.fullmatch(r"[0-9]{2,4}",batch):raise ValueError("仅接受数字批号")
    staging=ensure("work/38_candidate_"+batch)
    restored=ensure("work/38_restored_"+batch)
    version=ensure("handoff/"+VERSION)
    if action=="stage":stage(staging,restored)
    elif action=="seal":seal(staging,restored,version)
    elif action=="audit":audit(version)
    else:raise ValueError("未知封装操作")
