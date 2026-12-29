"""分卷只读核验及无覆盖还原。标准 Python 3.11 即可使用，不运行还原出的程序。"""
from pathlib import Path,PurePosixPath
from hashlib import sha256
from io import BytesIO
from zipfile import ZipFile
import json,sys,stat,os

VERSION='R5.37.1'
OWNER='37_carvedbeam'
CONTRACT='GT-D1.1-N'
FOLDERS=('project','sources','proof','licenses')
ENTRY='res://districts/glass_deep/37_carvedbeam/module.tscn'
HERE=Path(__file__).resolve().parents[2]
VOLUME_ROOT='proof/volumes'
INDEX='37_index.json'
def require(condition,note):
    if not condition:raise ValueError(note)

def digest(data):return sha256(data).hexdigest()
def js(path):return json.loads(path.read_text('utf-8-sig'))
def write(path,content):
    path.parent.mkdir(exist_ok=True,parents=True)
    with path.open('xb') as fp:fp.write(content)
def as_json(data):return (json.dumps(data,ensure_ascii=False,indent=2)+'\n').encode('utf8')
def row(path,data):return {'path':path,'bytes':len(data),'sha256':digest(data)}

def validate_path(path):
    p=PurePosixPath(path)
    require(p.as_posix()==path and ':' not in path and '\\' not in path and not p.is_absolute(),path)
    require(len(p.parts)>1 and p.parts[0] in FOLDERS,path)
    for k in p.parts:
        require(k and not k.startswith('.') and k.rstrip(' .')==k and k!='__pycache__' and not k.endswith(('.pyc','.tmp','.blend1')),path)
        require(k.split('.')[0].casefold() not in {'nul','con','aux','prn',*[f'com{j}' for j in range(10)],*[f'lpt{j}' for j in range(10)]},path)

def checked_files(records):
    result={}
    lower=set()
    for item in records:
        name=item['path']
        validate_path(name)
        require(item['bytes']>0 and len(item['sha256'])==64 and name.casefold() not in lower,name+' 重复或空项')
        result[name]=item
        lower.add(name.casefold())
    return result

def verify_directory(directory,manifest):
    require(manifest['owner']==OWNER and manifest['contract']==CONTRACT and manifest['version']==VERSION,'版本与归属不符')
    require(manifest['entry']==ENTRY and manifest['depends_on']==[],'入口或依赖不符')
    entries=checked_files(manifest['files'])
    files={}
    for obj in directory.rglob('*'):
        require(not obj.is_symlink() and obj.resolve().is_relative_to(directory.resolve()),'交付中有跨目录链接')
        if not obj.is_file() or obj==directory/'ready.json':continue
        name=obj.relative_to(directory).as_posix()
        require(name in entries,'额外文件 '+name)
        files[name]=row(name,obj.read_bytes())
        require(files[name]==entries[name],'文件不符 '+name)
    require(files==entries,'缺失清单文件')
    require(set(p.name for p in directory.iterdir())==set(FOLDERS)|{'ready.json'},'根目录多项或缺项')
    return len(entries),sum(a['bytes'] for a in entries.values())

def from_parts(parts,index,restore=None,negative=False):
    require(index['owner']==OWNER and index['version']==VERSION and index['contract']==CONTRACT,'分卷归属或版本不符')
    items=checked_files(index['payload'])
    require(not any(k.startswith(VOLUME_ROOT+'/') for k in items),'分卷中不得再次包含分卷')
    if restore:
        require(not restore.exists(),'还原路径已存在')
        restore.mkdir(parents=True)
    combined=BytesIO()
    rejected=False
    def accept(data,desc):
        require(desc==row(desc['path'],data),'分卷损坏 '+desc['path'])
    for j,part in enumerate(index['parts'],1):
        name=part['path']
        require(name==f'37_{VERSION}.zip.{j:03d}','卷序或名称不符')
        file=parts/name
        require(file.resolve().is_relative_to(parts.resolve()),'分卷链接异常')
        data=file.read_bytes()
        accept(data,part)
        if negative and j==1:
            # 只改内存副本中的一个字节，原文件保持不动。
            altered=bytearray(data)
            altered[len(altered)//2]^=1
            try:accept(altered,part)
            except ValueError:rejected=True
            require(rejected,'错误卷未被拒绝')
        combined.write(data)
    require(combined.tell()==index['zip_bytes'] and digest(combined.getbuffer())==index['zip_sha256'],'分卷合并后摘要不符')
    with ZipFile(combined,'r') as z:
        require(z.namelist()==sorted(items),'卷内文件清单或顺序不一致')
        checked=0
        for info in z.infolist():
            name=info.filename
            require(not stat.S_ISLNK(info.external_attr>>16) and info.file_size==items[name]['bytes'],name)
            # zipfile.read 在读取全部内容时同时校验 ZIP 的 CRC32。
            data=z.read(info)
            require(row(name,data)==items[name],'卷内文件摘要不符 '+name)
            checked+=len(data)
            if restore:
                dst=restore.joinpath(*PurePosixPath(name).parts)
                require(dst.resolve().is_relative_to(restore.resolve()),'越界路径 '+name)
                write(dst,data)
                require(row(name,dst.read_bytes())==items[name],'落盘后回读异常 '+name)
    return dict(pieces=len(index['parts']),archive_bytes=combined.tell(),archive_sha256=index['zip_sha256'],
                checked_files=len(items),checked_bytes=checked,crc32=True,sha256=True,
                damaged_copy_rejected=rejected if negative else None,restored_and_reread=bool(restore))

def new_restore(group,name):
    require(group.name==OWNER,'还原操作只接受当前第 37 组工作根')
    base=group/'_local'
    require(base.resolve().is_relative_to(group.resolve()),'本组临时目录越界')
    for j in range(1,1000):
        candidate=base/f'{name}_{VERSION}_{j:03d}'
        if not candidate.exists() and candidate.resolve().is_relative_to(base.resolve()):return candidate
    raise FileExistsError('还原副本编号用尽')

def main():
    require(set(sys.argv[1:])<={'--restore','--volumes-only','--negative'},'只接受 --restore、--volumes-only、--negative')
    directory=HERE/'handoff'/VERSION if HERE.name==OWNER else HERE
    require(directory.name==VERSION,'未找到固定版本')
    if '--volumes-only' not in sys.argv:
        n,total=verify_directory(directory,js(directory/'ready.json'))
        print('37 清单实读',n,'项，字节',total,'，清单自身 SHA-256',digest((directory/'ready.json').read_bytes()))
    parts=directory/VOLUME_ROOT
    restore=None
    if '--restore' in sys.argv:
        require(directory.parent.name=='handoff','还原须从本组交件路径执行')
        restore=new_restore(directory.parent.parent,'37_restored')
    result=from_parts(parts,js(parts/INDEX),restore,'--negative' in sys.argv)
    print('37 分卷重组和逐项核对',json.dumps(result,ensure_ascii=False))
    if restore:print('37 新还原副本','_local/'+restore.name)

if __name__=='__main__':main()
