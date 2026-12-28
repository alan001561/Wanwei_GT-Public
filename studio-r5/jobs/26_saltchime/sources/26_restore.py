"""只读核验固定版交件，或在本组临时目录新建一份复原工作副本。仅需 Python 标准库。"""
from pathlib import Path,PurePosixPath
import argparse,hashlib,io,json,tempfile,zipfile

VERSION='R5.1.0'
GROUP='26_saltchime'
ENTRY='res://districts/glass_deep/26_saltchime/module.tscn'
ROOT=Path(__file__).resolve().parent.parent
PATHS={'project','sources','proof','licenses'}
INDEX='proof/分卷/26_parts.json'

def require(ok,description):
    if not ok: raise ValueError(description)

def digest(data):
    return hashlib.sha256(data).hexdigest()

def safe(name):
    p=PurePosixPath(name)
    require(name==p.as_posix() and not p.is_absolute() and p.parts and p.parts[0] in PATHS,'目录越界')
    require(all(s and s==s.strip() and not s.startswith('.') and not s.endswith('.') for s in p.parts),'路径含隐藏或父级目录')
    require(':' not in name and '\\' not in name and '\0' not in name,'异常路径')
    return p

def collect(root,core=False):
    result=[]
    for path in sorted(root.rglob('*')):
        require(not path.is_symlink() and path.resolve().is_relative_to(root.resolve()),'链接或越界')
        if not path.is_file(): continue
        name=path.relative_to(root).as_posix()
        if name=='ready.json':continue
        if core and name.startswith(('proof/分卷/','proof/复原实测/')):continue
        safe(name)
        result.append({'path':name,'bytes':path.stat().st_size,'sha256':digest(path.read_bytes())})
    return sorted(result,key=lambda r:r['path'])

def validate_tree(root):
    ready=json.loads((root/'ready.json').read_text(encoding='utf-8'))
    for field,expected in [('contract','GT-D1.0'),('owner',GROUP),('version',VERSION),('entry',ENTRY),('depends_on',[])]:
        require(ready[field]==expected,field+' 不匹配')
    require(bool(ready['tests']) and bool(ready['pending']),'缺验证或待验项')
    rows=collect(root)
    require(rows==ready['files'],'交件文件数量、路径、字节或摘要不符')
    require(len({r['path'].casefold() for r in rows})==len(rows),'文件名忽略大小写后冲突')
    require({p.name for p in root.iterdir()}==PATHS|{'ready.json'},'交件根项目不符')
    return {'交件清单文件数':len(rows),'清单计量字节':sum(r['bytes'] for r in rows),'清单自身SHA256':digest((root/'ready.json').read_bytes())}

def verify_volumes(root,dst=None,compare=False):
    manifest=json.loads((root/INDEX).read_text(encoding='utf-8'))
    require(manifest['version']==VERSION and manifest['owner']==GROUP and manifest['contract']=='GT-D1.0','版本、归属或契约有误')
    full=io.BytesIO()
    for i,ref in enumerate(manifest['parts'],1):
        path=ref['path']
        require(path=='proof/分卷/26_'+VERSION+'.zip.%03d'%i,'卷号不连续')
        file=root/safe(path)
        require(file.resolve().is_relative_to(root.resolve()) and not file.is_symlink(),'分卷路径异常')
        data=file.read_bytes()
        require(len(data)==ref['bytes'] and digest(data)==ref['sha256'],path+' 分卷损坏')
        full.write(data)
    require(full.tell()==manifest['bytes'] and digest(full.getbuffer())==manifest['sha256'],'合卷摘要错误')
    index=manifest['payload']
    names=[r['path'] for r in index]
    require(len({n.casefold() for n in names})==len(names) and len(names)>0,'分卷索引重复或为空')
    require('project/project.godot' in names and 'project/'+ENTRY[6:] in names,'缺项目或运行入口')
    with zipfile.ZipFile(full) as z:
        require(z.namelist()==names and z.testzip() is None,'压缩包索引或完整性错误')
        for entry in index:
            name=entry['path']
            p=safe(name)
            require(z.getinfo(name).file_size==entry['bytes'],name+' 声明大小不符')
            data=z.read(name)
            require(digest(data)==entry['sha256'],name+' 解包摘要错误')
            if dst is not None:
                out=dst/p
                require(out.resolve().is_relative_to(dst.resolve()),'复原路径越界')
                out.parent.mkdir(exist_ok=True,parents=True)
                with out.open('xb') as f:f.write(data)
    if compare:require(collect(root,True)==index,'现物与分卷不一致')
    if dst is not None:require(collect(dst)==index,'复原落盘回读不符')
    return {'版本':VERSION,'分卷数':len(manifest['parts']),'合卷字节':manifest['bytes'],'合卷SHA256':manifest['sha256'],
            '核心文件数':len(names),'核心文件总字节':sum(r['bytes'] for r in index),'逐卷校验':True,
            '合卷校验':True,'逐成员校验':True,'原树比对':compare,'新副本落盘回读':dst is not None}

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--recover',action='store_true',help='复原到新的本组临时工作目录')
    parser.add_argument('--check',action='store_true',help='核验完整交件和各分卷')
    args=parser.parse_args()
    info={}
    if args.check or not args.recover: info.update(validate_tree(ROOT))
    dest=None
    if args.recover:
        scope=ROOT.parent.parent if ROOT.parent.name=='handoff' and ROOT.parent.parent.name==GROUP else ROOT
        target=scope/'.local'/'validation'
        require(target.resolve().is_relative_to(scope.resolve()),'复原暂存目录越界')
        target.mkdir(parents=True,exist_ok=True)
        dest=Path(tempfile.mkdtemp(prefix='restored26_',dir=target))
    info.update(verify_volumes(ROOT,dest,args.check or not args.recover))
    if dest is not None: info['本组内新目录']=dest.relative_to(scope).as_posix()
    print(json.dumps(info,ensure_ascii=False,indent=2))

if __name__=='__main__': main()
