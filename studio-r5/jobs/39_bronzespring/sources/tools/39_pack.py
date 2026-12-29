# -*- coding: utf-8 -*-
"""仅本组封版、逐文件与逐卷回读。在固定版中调用时只校验或还原到本组独立目录。"""
from pathlib import Path,PurePosixPath
import sys,re,os,json,hashlib,time,io,zipfile,stat

VERSION='R5.1.0'
GROUP='39_bronzespring'
CONTRACT='GT-D1.1-N'
ENTRY='res://districts/glass_deep/39_bronzespring/module.tscn'
SOURCE=Path(__file__).resolve().parents[2]
IN_PACKAGE=(SOURCE/'ready.json').is_file()
JOB=SOURCE.parents[1] if IN_PACKAGE and SOURCE.parent.name=='handoff' else SOURCE
PACKAGE=SOURCE if IN_PACKAGE else JOB/'handoff'/VERSION
VOLUME='proof/volumes/'
TABLE=VOLUME+'39_volumes.json'
PART=8*1024*1024
HEAD={'contract':CONTRACT,'owner':GROUP,'version':VERSION,'entry':ENTRY,'depends_on':[]}
ALLOW={'project','proof','licenses','sources'}
EXT={'.gd','.gdshader','.tscn','.godot','.39mesh','.39map','.39snd','.json','.md','.py','.ps1','.blend','.log','.csv'}
FORBID={'.godot','.guest39','.local39','.git','__pycache__','node_modules','thumbs.db','desktop.ini'}
ACCEPTED={
    'index':('独立运行工程轻量索引','39_index.log','loading_editor_layout'),
    'models':('高低档运行网格回读','39_models.log','高低档 98'),
    'masters':('四册可编辑母件复开','39_masters.log','工坊检查结束'),
    'contact':('十二器水线、圈足与实托','39_contact.log','39_CONTACT_PASS'),
    'verify':('接口、三口往返、接缝与坏档、双层、真实输入回放和归灯','39_verify.log','39_VERIFY_PASS'),
    'reopen':('第二次进程重进与关窗档案核验','39_reopen.log','39_REOPEN_PASS'),
    'early_exit':('无窗口主场景限帧退出','39_guest_early.log','限帧 160 返回码 0'),
    'plan':('26 个机位的坐标、站立与镜头净空，仅结构检查','39_plan.log','39_PLAN_ONLY_PASS'),
    'integrity':('原始坐标下界、原创库存与母件路径','39_evidence.log','39_EVIDENCE_PASS')}
PENDING=[
    '总控排期后用 Compatibility 实绘同机位五态、远中近、门槛转角、汤线、反射、蒸汽、远雾与高低档，留逐帧样本。',
    '接入获准的现有人物和骨骼后验证脸部、掌心、动作和端汤接触。本版没有人物资产。',
    '物理手柄、移动真机、多指、中文字体、静音与外放听感，真实窗口的系统关闭操作。',
    '重型美术导入、烘焙、GPU 长测、设备内存和显存均未排期。',
    '主机装卸、邻区实接、导出筛选、正式游戏体验、收件与发布由总控独占。']

def check(flag,msg):
    if not flag:raise ValueError(msg)

def safe(path):
    rel=PurePosixPath(path)
    check(not rel.is_absolute() and rel.as_posix()==path and '\\' not in path and ':' not in path,'非相对路径')
    check(len(rel.parts)>1 and rel.parts[0] in ALLOW and all(n and not n.startswith('.') and n.lower() not in FORBID for n in rel.parts),'目录名异常 '+path)
    check(rel.suffix.lower() in EXT or re.fullmatch(r'proof/volumes/39_R5\.1\.0\.zip\.\d{3}',path),'文件类型异常 '+path)
    return path

def regular(p):
    check(p.is_file() and not p.is_symlink() and not (getattr(p.stat(),'st_file_attributes',0)&stat.FILE_ATTRIBUTE_REPARSE_POINT),'不是普通文件 '+p.name)

def h(buf):return hashlib.sha256(buf).hexdigest()
def digest(p):
    regular(p)
    with p.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
def descriptor(name,p):
    return {'path':safe(name),'bytes':p.stat().st_size,'sha256':digest(p)}
def encode(data):return (json.dumps(data,ensure_ascii=False,indent=2)+'\n').encode('utf-8')
def write(p,data):
    p.parent.mkdir(parents=True,exist_ok=True)
    with p.open('xb') as f:
        f.write(data)
        f.flush()
        os.fsync(f.fileno())
def discard(rel):return any(x.lower() in FORBID or x.startswith('.') for x in rel.parts) or rel.suffix.lower() in ('.pyc','.blend1','.bak','.tmp','.swp')

def inspect_text(p):
    if p.suffix.lower() in ('.blend','.39mesh','.39map','.39snd'):return
    s=p.read_text(encoding='utf-8-sig')
    check(not re.search(r'(?i)(?:[A-Z]:[\\/](?:users|program files|windows|temp)[\\/]|/(?:home|Users)/[^/]+/)',s),'本机路径 '+p.name)
    check(str(JOB) not in s and str(JOB.as_posix()) not in s,'个人工作路径 '+p.name)
    if p.suffix in ('.gd','.tscn','.gdshader','.godot'):
        check(not re.search(r'(?mi)(^class_name\s|^\[autoload\]|https?://|\bOS\.execute\(|\bOS\.create_process\(|[A-Za-z]:\\)',s),'运行层引用异常 '+p.name)
        for sub in re.findall(r'res://([^"\'\s]*)',s):
            check(sub.startswith(('districts/glass_deep/39_bronzespring/','tests/','demo39/','.guest39')),'跨域引用 '+sub)

def collect():
    files={}
    for base in ('project','sources','licenses','proof/39_accept'):
        for src in sorted((JOB/base).rglob('*')):
            rel=src.relative_to(JOB)
            if discard(rel) or src.is_dir():continue
            regular(src)
            check(src.resolve().is_relative_to(JOB),'来源越过本组')
            inspect_text(src)
            files[safe(rel.as_posix())]=src
    for doc in ('R5_START.md','R5_IMPROVEMENT.md','R5_HANDOFF.md'):
        original=JOB/doc
        target='sources/design/'+doc
        regular(original)
        inspect_text(original)
        files[target]=original
    check(len([k for k in files if k.endswith('.39mesh')])==98,'运行网格不足')
    check(len([k for k in files if k.endswith('.blend')])==4,'母件不足')
    check('project/'+ENTRY[6:] in files and 'project/project.godot' in files,'工程入口缺失')
    for kind,(_,proof,mark) in ACCEPTED.items():
        txt=files['proof/39_accept/'+proof].read_text(encoding='utf-8')
        check(mark in txt and not re.search(r'(?m)^(?:ERROR|SCRIPT ERROR|WARNING|失败 · )',txt),'验收未满足 '+kind)
    inv=json.loads(files['licenses/39_inventory.json'].read_text(encoding='utf-8'))
    check(len(inv['原件'])==75 and inv['version']==VERSION,'原件台账版本或数量不符')
    for record in inv['原件']:
        for inp in record['母件或生成器']+record['运行件']:
            check(descriptor(inp['path'],files[inp['path']])==inp,'台账资源已变化 '+inp['path'])
    return dict(sorted(files.items()))

def listing(root):
    entries={}
    for p in root.rglob('*'):
        if p.is_dir():continue
        key=p.relative_to(root).as_posix()
        if key!='ready.json':entries[key]=descriptor(key,p)
    return dict(sorted(entries.items()))

def decode(record):
    check(all(record.get(k)==v for k,v in HEAD.items()),'委托或入口字段不符')
    out={safe(d['path']):d for d in record['files']}
    check(len(out)==len(record['files']) and {p.split('/')[0] for p in out}==ALLOW,'文件重复或目录缺失')
    return out

def make_volumes(root):
    payload=listing(root)
    raw=io.BytesIO()
    with zipfile.ZipFile(raw,'w',compression=zipfile.ZIP_DEFLATED,compresslevel=6) as z:
        for name in payload:
            e=zipfile.ZipInfo(name,(2026,12,26,0,0,0))
            e.compress_type=zipfile.ZIP_DEFLATED
            e.external_attr=0o100644<<16
            z.writestr(e,(root/name).read_bytes())
    data=raw.getbuffer()
    parts=[]
    for idx,offset in enumerate(range(0,len(data),PART),1):
        name=VOLUME+'39_'+VERSION+'.zip.%03d'%idx
        part=data[offset:offset+PART]
        write(root/name,part)
        actual=descriptor(name,root/name)
        check(actual['sha256']==h(part),'写后分卷摘要不一致')
        parts.append(actual)
    record={'version':VERSION,'archive_bytes':len(data),'archive_sha256':h(data),'members':len(payload),'volumes':parts,
            'coverage':'压缩包包含四目录的内容文件。排除 ready.json 和 proof/volumes 以免清单递归。'}
    write(root/TABLE,encode(record))
    print('已写分卷',len(parts),'压缩字节',len(data),'成员',len(payload),'整体 SHA-256',record['archive_sha256'])

def read_volumes(root,expected,to=None):
    check(descriptor(TABLE,root/TABLE)==expected[TABLE],'分卷表与清单不符')
    record=json.loads((root/TABLE).read_text(encoding='utf-8'))
    raw=io.BytesIO()
    for index,desc in enumerate(record['volumes'],1):
        name=safe(desc['path'])
        check(name==VOLUME+'39_'+VERSION+'.zip.%03d'%index and desc==expected[name],'分卷次序或摘要不符')
        chunk=(root/name).read_bytes()
        check(len(chunk)==desc['bytes'] and h(chunk)==desc['sha256'],'分卷数据异常 '+name)
        raw.write(chunk)
    check(raw.tell()==record['archive_bytes'] and h(raw.getbuffer())==record['archive_sha256'],'重组摘要不符')
    actual=[k for k in expected if not k.startswith(VOLUME)]
    with zipfile.ZipFile(raw,'r') as z:
        check(sorted(z.namelist())==sorted(actual) and len(actual)==record['members'],'卷内成员与清单不一致')
        for name in actual:
            safe(name)
            check(z.getinfo(name).file_size==expected[name]['bytes'],'成员大小异常 '+name)
            buf=z.read(name)
            check(h(buf)==expected[name]['sha256'],'重组后内容不符 '+name)
            if to is not None:write(to/name,buf)
    print('按序拼接及成员回读通过',len(actual),'项，分卷',len(record['volumes']),'份')
    return record

def verify(root):
    raw=(root/'ready.json').read_bytes()
    info=json.loads(raw)
    expected=decode(info)
    check(listing(root)==expected,'文件清单、字节数或摘要不同')
    read_volumes(root,expected)
    check(all(t.get('evidence') in expected for t in info['tests']),'验收凭据缺失')
    print('固定版核对通过',VERSION,len(expected),'个文件，合计',sum(d['bytes'] for d in expected.values()),'字节')
    print('ready.json SHA-256',h(raw))

def staging(label):
    base=JOB/'.local39'/(label+'_'+str(time.time_ns()))
    check(base.resolve().is_relative_to(JOB) and not base.exists(),'复验目标不可用')
    base.mkdir(parents=True)
    return base

def restore():
    raw=(PACKAGE/'ready.json').read_bytes()
    expected=decode(json.loads(raw))
    target=staging('recovered_'+VERSION)
    read_volumes(PACKAGE,expected,target)
    for name,item in expected.items():
        if not name.startswith(VOLUME):continue
        check(descriptor(name,PACKAGE/name)==item,'卷目录中有缺失或破损')
        write(target/name,(PACKAGE/name).read_bytes())
    check(listing(target)==expected,'还原目录回读失败')
    write(target/'ready.json',raw)
    check(digest(target/'ready.json')==h(raw),'还原清单异常')
    print('原样还原目录',target.relative_to(JOB).as_posix(),'清单和全部',len(expected),'项复核一致')

def assemble(dry=False):
    check(not IN_PACKAGE and JOB.name==GROUP,'只能在本组工作根封版')
    check(not PACKAGE.exists() and PACKAGE.resolve().is_relative_to(JOB),'固定版本已存在或路径越界，保持原件不动')
    source=collect()
    print('目录与授权预检通过',len(source),'个内容文件')
    if dry:return
    stage=staging('seal_'+VERSION)
    for name,p in source.items():
        write(stage/name,p.read_bytes())
        check(digest(p)==digest(stage/name),'复制后回读失败 '+name)
    make_volumes(stage)
    expected=listing(stage)
    show=read_volumes(stage,expected)
    first=(stage/show['volumes'][0]['path']).read_bytes()
    damaged=bytearray(first)
    damaged[0]^=1
    check(h(damaged)!=show['volumes'][0]['sha256'],'测试破损副本未检出')
    receipt={'version':VERSION,'全部分卷重新拼接':True,'成员字节数及摘要一致':show['members'],'压缩包摘要':show['archive_sha256'],
             '破损检验':'在内存副本中翻转首卷首字节后不再匹配。原卷和母件不动。'}
    write(stage/(VOLUME+'39_recovery.json'),encode(receipt))
    expected=listing(stage)
    tests=[{'id':key,'name':title,'status':'passed','evidence':'proof/39_accept/'+file} for key,(title,file,_) in ACCEPTED.items()]
    tests.append({'id':'volumes','name':'分卷重组、成员校验与破损副本反例','status':'passed','evidence':VOLUME+'39_recovery.json'})
    ready={**HEAD,'files':list(expected.values()),'tests':tests,'pending':PENDING,
           'engine':'4.8.stable.official.6b1d9928d','renderer':'gl_compatibility','status':'独立制作与无窗口验收完成，图形与总装待验',
           'readme':'sources/design/R5_HANDOFF.md','inventory':'licenses/39_inventory.json','volume_index':TABLE}
    check(decode(ready)==expected,'清单回读不符')
    # 先完成全部文件的回读，再让唯一的固定版本可见。元清单是最后写入的一项。
    PACKAGE.parent.mkdir(parents=True,exist_ok=True)
    check(stage.resolve().parent==(JOB/'.local39').resolve() and stage.resolve().is_relative_to(JOB),'暂存目录越界')
    check(not PACKAGE.exists() and PACKAGE.resolve()==JOB/'handoff'/VERSION,'同版已存在或封版目标越界')
    stage.rename(PACKAGE)
    check(listing(PACKAGE)==expected,'固定版目录回读失败')
    write(PACKAGE/'ready.json',encode(ready))
    verify(PACKAGE)

if __name__=='__main__':
    mode=sys.argv[1] if len(sys.argv)>1 else 'verify'
    if mode=='assemble':assemble()
    elif mode=='preflight':assemble(True)
    elif mode=='verify':verify(PACKAGE)
    elif mode=='restore':restore()
    else:raise SystemExit('选择 preflight、assemble、verify 或 restore')
