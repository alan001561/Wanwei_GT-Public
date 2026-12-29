"""校验定版目录，或将分卷释放到本地全新隔离目录。运行过程不覆盖已有文件。"""
import argparse
from rv27_delivery import *

def main():
    cli=argparse.ArgumentParser(description="27_rootvault 固定版本还原")
    cli.add_argument("--audit",action="store_true",help="只读复核清单与各卷")
    cli.add_argument("label",nargs="?",default="",help="本地副本标签，可留空")
    args=cli.parse_args()
    package=HERE if (HERE/"ready.json").is_file() else HANDOFF
    require(package.is_dir(), "没有找到指定版本")
    if args.audit:
        audit(package)
        return
    require(package!=ROOT,"请在本组工作根使用恢复命令，或把四目录正文解到新位置")
    folder=new_local("restore_"+(args.label or stamp()))
    body,report=restore_snapshot(package,folder)
    fixed=read_json(package/RECOVERY)
    require(all(fixed.get(key)==value for key,value in report.items()),"回读与封卷记录不一致")
    write_new(folder/"27_本次回读.json",report)
    print("恢复到",body.relative_to(ROOT).as_posix(),"共",report["files"],"份正文，",report["volumes"],"卷，差异 0")
    print("重组 ZIP  SHA-256",report["archive_sha256"])

if __name__=="__main__":
    main()
