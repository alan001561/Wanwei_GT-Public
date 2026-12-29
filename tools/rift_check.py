"""从交付副本冷导入荒潮禁区；独立用户目录，支持兼容渲染后端与实际音频。"""
import argparse
from pathlib import Path
import shutil
import uuid

from playtest import ROOT, GODOT, EVIDENCE, run


def verify(source, output, engine, gpu=False, realtime=False):
    output.mkdir(parents=True,exist_ok=False)
    print(output,flush=True)
    project=output/"rift"
    if not (source/"project.godot").is_file() or output.is_relative_to(source):
        raise ValueError("需要独立的荒潮禁区目录")
    shutil.copytree(source,project,ignore=shutil.ignore_patterns(".godot","*.log","__pycache__"))
    command=[str(engine),"--path",str(project)]
    run(output,"import",command+["--headless","--import"])
    display=["--position","-1800,-1400","--resolution","1280x720"] if gpu else ["--headless"]
    for label,script,marker in [("smoke","smoke_test","RIFT PASS"),("input","input_test","RIFT INPUT PASS failures=0"),
                                ("repair","input_test","RIFT INPUT PASS failures=0")]:
        flags=["--","--repair-route"] if label=="repair" else []
        run(output,label,command+display+["--fixed-fps","60","--quit-after","9000",
            "--script","res://tools/"+script+".gd",*flags],marker)
    if realtime:
        probe=command+display+["--script","res://tools/input_test.gd"]
        run(output,"timing",probe+["--","--measure-frames"],"RIFT INPUT PASS failures=0")
        run(output,"review",probe+["--fixed-fps","60","--","--review-frames"],"RIFT INPUT PASS failures=0")
        frames,=(output/"isolated_user").rglob("rift-frame-us.csv")
        times=sorted(int(v) for v in frames.read_text().splitlines()[1:])
        if len(times)<600 or times[0]<=0 or sum(times)<10_000_000:
            raise ValueError("真实帧数、时间或间隔无效")
        print("实际帧数、毫秒中位/P95/P99/峰值",len(times),[times[(len(times)*p-1)//100]/1000 for p in (50,95,99,100)])
        for label in ("wave-1","wave-2","wave-3","extract","escaped","lost"):
            img=frames.with_name("rift-"+label+".png")
            if img.stat().st_size<10000:
                raise ValueError(label+" 未生成可复核的图像")
            shutil.copyfile(img,output/img.name)
    print("RIFT COLD PASS",output.name)


if __name__=="__main__":
    cli=argparse.ArgumentParser()
    cli.add_argument("--godot",type=Path,default=GODOT)
    cli.add_argument("--source",type=Path,default=ROOT/"jobs/16_rift_salvager/project")
    cli.add_argument("--gpu",action="store_true")
    cli.add_argument("--realtime",action="store_true",help="真实GPU三波计时并另跑六组画面")
    args=cli.parse_args()
    verify(args.source.resolve(),EVIDENCE/("rift-"+uuid.uuid4().hex[:10]),args.godot.resolve(),args.gpu or args.realtime,args.realtime)
