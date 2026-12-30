"""从已核对的 2.2.0 本地发布件和独立源件组装留火渡。只写本扩展，保留原海图。"""
from pathlib import Path
import argparse, hashlib, json, shutil, sys, os
ROOT=Path(__file__).resolve().parents[1]
SOURCE=ROOT/'jobs/01_assembly/project'
PLAY=ROOT/'play'
LOCAL=ROOT.parent/'R5/release-84dbbd3/ship'
EXPECTED='01c74f8b3c67f4f60d277f3b4776192cc45f0c0bedd18705a02b6c533656c897'

def digest(path):
    with path.open('rb') as f:
        return hashlib.file_digest(f,'sha256').hexdigest()

def local_write(p:Path, data:bytes):
    if not p.resolve().is_relative_to(ROOT): raise ValueError(p)
    if p.exists() and p.read_bytes()==data: return
    p.parent.mkdir(exist_ok=True,parents=True)
    temp=p.with_name(p.name+'.assembling')
    temp.write_bytes(data)
    temp.replace(p)

def assemble(ship:Path, check:bool):
    baseline=ship/'play'
    assert digest(baseline/'ready.json')==EXPECTED, '基础清单不匹配'
    assert PLAY.resolve()==ROOT/'play' and SOURCE.resolve()==SOURCE
    manifest=json.loads((baseline/'ready.json').read_text('utf-8'))
    entries={r['path']:r for r in manifest['files']}
    assert len(entries)==len(manifest['files'])==1226
    supported={'.gd','.uid','.glb','.import','.godot','.gdshader','.json','.wav','.txt','.tscn','.tres','.png','.res','.svg'}
    changes={p.relative_to(SOURCE).as_posix():p for p in SOURCE.rglob('*') if p.is_file() and p.suffix in supported and '.godot' not in p.parts}
    assert all(rel in entries or rel.startswith('voyage/liuhuo/') for rel in changes)
    todo=[]
    added=0
    for rel in sorted(entries.keys()|changes.keys()):
        dst=PLAY/rel
        if rel.startswith('/') or '..' in Path(rel).parts or not dst.resolve().is_relative_to(PLAY): raise ValueError(rel)
        src=changes.get(rel,baseline/rel)
        if rel in changes:
            entries[rel]={'path':rel, 'owner':'01_assembly','bytes':src.stat().st_size, 'sha256':digest(src)}
        entry=entries[rel]
        if dst.is_file() and dst.stat().st_size==entry['bytes'] and digest(dst)==entry['sha256']:continue
        assert src.is_file() and src.stat().st_size==entry['bytes'] and digest(src)==entry['sha256'], '基线文件与清单冲突 '+rel
        todo.append((src,dst));added+=src.stat().st_size
    manifest['files']=[entries[k] for k in sorted(entries)]
    manifest['version']='2.2.0-liuhuo.1'
    manifest['base_snapshot']=EXPECTED
    # 原发行版的证明仅对应原内容，扩展保留原海图，不复用测试回执。
    manifest.pop('verification',None)
    manifest['edition']='liuhuo'
    doc=(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n').encode()
    if check:
        if todo:raise SystemExit('组装不一致 '+str([str(p) for _,p in todo][:12]))
        if (PLAY/'ready.json').read_bytes()!=doc:raise SystemExit('扩展清单过期')
        more={p.relative_to(PLAY).as_posix() for p in PLAY.rglob('*') if p.is_file() and '.godot' not in p.parts and p.name!='ready.json'}-entries.keys()
        assert not more, '存在未登记文件 '+str(more)
    else:
        usage=shutil.disk_usage(ROOT)
        if usage.free-added-320*1024**2<max(50*1024**3,usage.total*.15):raise SystemExit('保留空间不足')
        for src,dst in todo:local_write(dst,src.read_bytes())
        local_write(PLAY/'ready.json',doc)
        local_write(ROOT/'THIRD_PARTY.md',(ship/'THIRD_PARTY.md').read_bytes())
    print('LIUHUO', 'CHECK' if check else 'BUILD','PASS',len(entries),'files,',len(changes),'source entries,',len(todo),'changed,',added,'bytes')

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check',action='store_true')
    parser.add_argument('--base',default=LOCAL,type=Path)
    args=parser.parse_args()
    assemble(args.base,args.check)
