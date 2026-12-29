"""45 独立版本封存、按卷回读与流式重组。标准库，无网络、导入、渲染或用户档访问。"""
from pathlib import Path, PurePosixPath
from copy import deepcopy
import argparse, hashlib, json, os, re, stat

ROOT=Path(__file__).resolve().parents[2]
VERSION='R5.1.0'
OWNER='45_banquetware'
ENTRY='res://districts/glass_deep/45_banquetware/module.tscn'
CONTRACT='GT-D1.1-N'
TOP=('project','sources','licenses','proof')
INDEX='proof/45_volume_index.json'
RECEIPT='proof/45_volume_readback.json'
CAP=4*1024*1024
BINARY={'.bin','.png'}
ACCEPT={'project':{'.gd','.tscn','.bin','.json','.godot'},'sources':{'.ps1','.py','.gd','.md','.json','.gltf','.bin','.png'},
        'licenses':{'.md'},'proof':{'.json','.log','.csv','.md'}}
TESTS=('light','module','fixtures','seams','budget','detail','input','walk','verify','default')
EVIDENCE={'45_contacts.json','45_portable.json','45_steps.csv','45_clearance.json','45_revisit_before.log',
          '45_district_audit.json','45_mileage.json','45_实测与待验.md'}|{'45_R5_'+s+'.log' for s in TESTS}
PENDING=[
    '总控错峰执行完整导入及 Compatibility 图形窗口试玩。未验 Godot 4.7.2、导出与目标机兼容性。',
    '约 1.5 米同地点的正逆光、晴雨和傍晚，远中近、最差转角、舆图与食物三态的真实画面、阴影和反射。',
    '真实驱动的合批变换、活动剔除、显存、长时内存、逐帧时长、实测性能与烘焙。',
    '由总控提供已获准的角色、手部挂点及动作，验第三人称跟随、遮挡、面部与器具接触。',
    '实体手柄、触控手机、小屏和实际音频输出、外放听感及文字可读性。',
    '可选的完整 Blender 工坊在新工作副本重建和复核。旧工作文件含机器路径，未列入交件。',
    '主机收件、相邻两区真接缝、游戏总装、最终验收和发布。']

def require(ok,message):
    if not ok:raise ValueError(message)

def encode(d):return (json.dumps(d,ensure_ascii=False,indent=2,allow_nan=False)+'\n').encode('utf-8')

def read(p):return json.loads(p.read_text('utf-8'))

def digest(b):return hashlib.sha256(b).hexdigest()

def safe(p):
    require(isinstance(p,str) and p and '\\' not in p and ':' not in p and '\0' not in p,'路径格式错误')
    q=PurePosixPath(p)
    require(q.as_posix()==p and not q.is_absolute() and q.parts[0] in TOP and len(q.parts)>1,'非法顶层 '+p)
    require(not any(s.startswith('.') or s in ('_local','__pycache__') or s.endswith((' ','.')) for s in q.parts),'隐藏目录 '+p)
    require(q.suffix in ACCEPT[q.parts[0]],'不允许的文件类型 '+p)
    return p

def regular(p):
    st=p.lstat()
    require(not stat.S_ISLNK(st.st_mode) and not (getattr(st,'st_file_attributes',0)&0x400),'拒绝链接目录或重解析点 '+p.name)
    require(stat.S_ISDIR(st.st_mode) or stat.S_ISREG(st.st_mode),'非普通文件 '+p.name)

def file(root,p):
    path=root
    for sub in safe(p).split('/'):
        path=path/sub
        regular(path)
    require(path.is_file() and path.resolve().is_relative_to(root.resolve()),'文件越界 '+p)
    return path

def unique(data):
    names=[safe(x['path']) for x in data]
    require(names==sorted(names) and len(names)==len(set(s.casefold() for s in names)),'路径次序或大小写重复')
    return names

def review(p,buf):
    markers=[':/'+d+'/' for d in ['Users','Documents and Settings']]
    for x in markers:
        for text in [x,x.replace('/','\\')]:
            for codec in ['utf-8','utf-16-le']:
                require(text.encode(codec) not in buf,'存在个人路径 '+p)
    if PurePosixPath(p).suffix in BINARY:return
    s=buf.decode('utf-8-sig')
    require(not re.search(r'(?i)(?:^|[^A-Za-z0-9_])[a-z]:[\\/]|/(?:home|Users)/[^/\s]+/',s,re.M),'存在盘符或用户目录 '+p)
    require(not re.search(r'-----BEGIN [A-Z ]+ KEY-----|(?i:authorization)[ \t]*:[ \t]*Bearer[ \t]+\S+',s),'存在私密信息 '+p)
    # 收件方的用户名可能恰好是游戏中的普通单词。仅在本组制件时以本机用户名补检。
    for x in (os.environ.get('USERNAME','') if ROOT.name==OWNER and not (ROOT/'ready.json').exists() else '',str(ROOT)):
        if len(x)>1 and x.lower() not in ('admin','user','users','administrator','root','runner','guest','local','public','default'):
            require(x not in s,'存在本机标识 '+p)
    if p.endswith('.gltf'):
        doc=json.loads(s)
        for rec in doc['buffers']+doc['images']:
            if 'uri' in rec:
                name=rec['uri']
                require(bool(re.fullmatch(r'(?:textures/)?45_[\w.-]+\.(?:png|bin)',name)),'非本组母件依赖 '+p)

def item(root,p,scan=False):
    path=file(root,p)
    h=hashlib.sha256()
    total=0
    with path.open('rb') as f:
        if path.suffix not in BINARY and scan:
            buf=f.read()
            review(p,buf)
            total=len(buf)
            h.update(buf)
        else:
            prev=b''
            while chunk:=f.read(256*1024):
                if scan:review(p,prev+chunk)
                h.update(chunk)
                total+=len(chunk)
                prev=chunk[-96:]
    require(total>0 and total==path.stat().st_size,'空件或读取中有变动 '+p)
    return {'path':p,'bytes':total,'sha256':h.hexdigest()}

def inventory():
    rows=[]
    for folder in TOP:
        root=ROOT/folder
        regular(root)
        for p in sorted(root.rglob('*')):
            rel=p.relative_to(ROOT)
            if any(z.startswith('.') or z=='__pycache__' for z in rel.parts):continue
            regular(p)
            if p.is_dir():continue
            if folder=='proof' and p.name not in EVIDENCE:continue
            if folder=='licenses' and p.name not in ('45_资料核对.md','45_整区来源与授权.md'):continue
            if folder=='sources' and ('45_rebuilt' in rel.parts or p.suffix in ('.blend','.blend1','.pyc','.uid')):continue
            if folder=='project' and p.suffix in ('.uid','.import'):continue
            rows.append(item(ROOT,rel.as_posix(),True))
    rows.sort(key=lambda r:r['path'])
    names=unique(rows)
    expected={'project/'+ENTRY[6:],'project/project.godot','project/demo/45_guest.tscn','project/tests/verify.gd',
        'sources/45_交接说明.md','sources/checks/45_package.py','sources/masters/45_measure.json','sources/45_tools.ps1',
        'licenses/45_资料核对.md','licenses/45_整区来源与授权.md'}|{'proof/'+x for x in EVIDENCE}
    require(expected<=set(names),'缺交件 '+str(expected-set(names)))
    require(sum(s.endswith('.png') for s in names)==52 and sum(s.endswith('.gltf') for s in names)==10,'母件或纹理数量不符')
    return rows

def evidence(root,rows):
    book=read(file(root,'proof/45_district_audit.json'))
    route=read(file(root,'proof/45_mileage.json'))
    geom=read(file(root,'proof/45_clearance.json'))
    master=read(file(root,'proof/45_portable.json'))
    contacts=read(file(root,'proof/45_contacts.json'))
    before=file(root,'proof/45_revisit_before.log').read_text('utf-8')
    after=file(root,'proof/45_R5_input.log').read_text('utf-8')
    require('45_INPUT_FAIL' in before and '全读回看无法保存 options.story 与目的地冲突' in before and
            '45_REVISIT |' in after and '45_INPUT_OK' in after and '45_INPUT_FAIL' not in after,'缺少全读回看修复前后记录')
    require(book['引擎实际创建模型键']>0 and book['已实例化同源组']==book['同源组'] and
            book['外部资产']==book['正式接入']==0,'同源件核验不完整')
    samples=contacts['样本']
    require(len(samples)==96 and {tuple(x[:3]) for x in samples}=={(i,j,k) for i in range(24) for j in [0,1] for k in [-1,1]}
            and 0<=min(x[3] for x in samples) and max(x[3] for x in samples)==contacts['最大毫米']<1,'筷尖样本不完整')
    require(book['项目文件']==[r for r in rows if r['path'].startswith('project/')],'项目改动后未重新审计')
    require(route['轨迹文件'] in rows and route['再舍每边首点的投影下限米']>=6000 and
          route['独立图边']==route['双向通过图边']==52,'实走复核不符')
    require(not geom['边界异常'] and not geom['错位脚点'] and not geom['入路实体'],'通行带复核不符')
    require({g['接口'] for g in geom['接应地坪']}=={'D44_45','D40_45'} and
            all(g['地坪面积平方米']==192 and g['实际顶点法线全向上']==12 and g['对应物理三角']==4
                for g in geom['接应地坪']) and geom['碰撞反例']['原数据复核口数']==2,'接应实物或碰撞复核不符')
    require(master['用途']>=3 and master['双档文件']==10 and master['挂点含两档']==48,'母件复核不符')
    tested=[]
    for tag in TESTS:
        rec=book['引擎日志'][tag]
        require({k:rec[k] for k in ('path','bytes','sha256')} in rows,'日志与审计摘要不符 '+tag)
        tested.append({'id':tag,'status':'passed','mode':'headless','proof':rec['path'],'checks':rec['checks']})
    for tag,path in [('mesh','45_district_audit.json'),('mileage','45_mileage.json'),('clearance','45_clearance.json'),
                     ('masters','45_portable.json'),('contacts','45_contacts.json')]:
        tested.append({'id':tag,'status':'passed','mode':'local_data','proof':'proof/'+path})
    return tested

def volumes(root,rows):
    # 只切逻辑区间。一个文件可跨卷，绝不额外落盘整包或压缩流。
    current=hashlib.sha256()
    all_data=hashlib.sha256()
    parts=[]
    segments=[]
    size=0
    total=0
    for rec in rows:
        p=rec['path']
        with file(root,p).open('rb') as f:
            offset=0
            while offset<rec['bytes']:
                n=min(CAP-size,rec['bytes']-offset)
                b=f.read(n)
                require(len(b)==n,'卷长不足 '+p)
                segments.append({'path':p,'file_offset':offset,'volume_offset':size,'bytes':n,'sha256':digest(b)})
                current.update(b)
                all_data.update(b)
                offset+=n
                size+=n
                total+=n
                if size==CAP:
                    parts.append({'number':len(parts)+1,'bytes':size,'sha256':current.hexdigest(),'segments':segments})
                    current=hashlib.sha256()
                    segments=[]
                    size=0
    if size:parts.append({'number':len(parts)+1,'bytes':size,'sha256':current.hexdigest(),'segments':segments})
    return {'owner':OWNER,'version':VERSION,'method':'原文件切片。按卷号与卷内偏移串接，按相对路径和文件偏移还原。卷表、回读记录及 ready 清单不参与分卷。',
        'capacity':CAP,'files':len(rows),'bytes':total,'sha256':all_data.hexdigest(),'volumes':parts}

def recompose(root,rows,index,dest=None):
    # 每卷先装入内存并独立验 SHA，再把卷内片段依文件偏移接回，按完整文件二次验 SHA。
    names=unique(rows)
    require(index['owner']==OWNER and index['version']==VERSION and index['capacity']==CAP,'卷归属不符')
    restored=[]
    sizes=[]
    count=0
    total=0
    seq=hashlib.sha256()
    pos=0
    sink=None
    rebuilt=hashlib.sha256()
    try:
        for num,part in enumerate(index['volumes'],1):
            require(part['number']==num and 0<part['bytes']<=CAP,'卷序号或容量不符')
            vol=bytearray()
            for seg in part['segments']:
                p=seg['path']
                n=seg['bytes']
                require(seg['volume_offset']==len(vol) and 0<n<=CAP-len(vol) and seg['file_offset']>=0,'卷偏移错误 '+p)
                with file(root,p).open('rb') as f:
                    f.seek(seg['file_offset'])
                    block=f.read(n)
                require(len(block)==n and digest(block)==seg['sha256'],'片段损坏 '+p)
                vol.extend(block)
            require(len(vol)==part['bytes'] and digest(vol)==part['sha256'],'卷校验失败 '+str(num))
            sizes.append(len(vol))
            seq.update(vol)
            total+=len(vol)
            for seg in part['segments']:
                p=seg['path']
                require(count<len(names) and names[count]==p and pos==seg['file_offset'],'重组顺序错误 '+p)
                start=seg['volume_offset']
                chunk=memoryview(vol)[start:start+seg['bytes']]
                if dest is not None:
                    if not pos:
                        output=dest/p
                        output.parent.mkdir(parents=True,exist_ok=True)
                        require(output.parent.resolve().is_relative_to(dest),'重组输出越界')
                        sink=output.open('xb')
                    sink.write(chunk)
                rebuilt.update(chunk)
                pos+=len(chunk)
                require(pos<=rows[count]['bytes'],'单件超长 '+p)
                if pos==rows[count]['bytes']:
                    if sink is not None:
                        sink.close()
                        sink=None
                        require(item(dest,p)==rows[count],'重组文件未读回 '+p)
                    require(rebuilt.hexdigest()==rows[count]['sha256'],'重组摘要错误 '+p)
                    restored.append(rows[count])
                    count+=1
                    pos=0
                    rebuilt=hashlib.sha256()
    finally:
        if sink is not None:sink.close()
    require(len(restored)==len(rows)==index['files'] and total==index['bytes'] and
            seq.hexdigest()==index['sha256'] and pos==0,'分卷回读未闭合')
    return {'version':VERSION,'mode':'逐卷读入内存并按文件重组校验，未生成额外归档','volumes':len(sizes),
        'volume_bytes':sizes,'verified_files':len(restored),'verified_bytes':total,
        'sha256':seq.hexdigest(),'file_list_sha256':digest(encode(restored))}

def fault_checks(root,rows):
    # 选两件使首卷含文件交界，后一件跨卷。仅修改内存中的清单副本。
    probe=[x for x in rows if PurePosixPath(x['path']).name in ('45_entry.bin','45_feast.bin')]
    require(len(probe)==2 and probe[0]['bytes']<CAP<probe[1]['bytes'],'缺少跨卷小样')
    original=volumes(root,probe)
    good=recompose(root,probe,original)
    rejected={}
    for label,prefix in [('漏末卷','分卷回读未闭合'),('卷号对调','卷序号或容量不符'),
                         ('丢失卷内片段','卷校验失败'),('片段偏移','卷偏移错误'),
                         ('片段摘要','片段损坏'),('卷摘要','卷校验失败'),
                         ('完整文件摘要','重组摘要错误'),('全流摘要','分卷回读未闭合'),
                         ('文件重名','路径次序或大小写重复'),('父目录引用','隐藏目录')]:
        bad=deepcopy(original)
        files=deepcopy(probe)
        parts=bad['volumes']
        first=parts[0]
        if label=='漏末卷':parts.pop()
        elif label=='卷号对调':parts[0],parts[1]=parts[1],parts[0]
        elif label=='丢失卷内片段':first['segments'].pop()
        elif label=='片段偏移':first['segments'][1]['volume_offset']+=1
        elif label=='片段摘要':first['segments'][1]['sha256']='0'*64
        elif label=='卷摘要':first['sha256']='0'*64
        elif label=='完整文件摘要':files[1]['sha256']='0'*64
        elif label=='全流摘要':bad['sha256']='0'*64
        elif label=='文件重名':files[1]['path']=files[0]['path']
        elif label=='父目录引用':files[1]['path']='project/../45_feast.bin'
        try:recompose(root,files,bad)
        except ValueError as e:
            require(str(e).startswith(prefix),'反例报错位置不符 '+label+' '+str(e))
            rejected[label]=str(e)
        else:raise ValueError('错误卷被接纳 '+label)
    require(recompose(root,probe,original)==good,'反例后原卷回读不符')
    return {'files':[x['path'] for x in probe],'bytes':good['verified_bytes'],'sha256':good['sha256'],
            'volumes':good['volumes'],'rejected':rejected,'unchanged_after':True}

def receipt_for(root,rows,index,dest=None):
    receipt=recompose(root,rows,index,dest)
    receipt['fault_checks']=fault_checks(root,rows)
    return receipt

def make_ready(rows,tested,receipt):
    return {'contract':CONTRACT,'owner':OWNER,'version':VERSION,'entry':ENTRY,'depends_on':[],
        'main':'res://demo/45_guest.tscn','engine':'4.8.stable.official.6b1d9928d','renderer':'gl_compatibility',
        'scope':'北庭地下 45 区本侧独立版。只确认无窗口逻辑与结构，仍待总控真机及集成。',
        'files':rows,'tests':tested+[{'id':'volumes','mode':'byte_stream','status':'passed','proof':RECEIPT},
            {'id':'faults','mode':'byte_stream','status':'passed','proof':RECEIPT,'checks':len(receipt['fault_checks']['rejected'])}],
        'volumes':{'index':INDEX,'readback':RECEIPT,'count':receipt['volumes'],'bytes':receipt['verified_bytes']},
        'pending':PENDING}

def add(root,p,buf):
    target=root/p
    target.parent.mkdir(parents=True,exist_ok=True)
    require(target.parent.resolve().is_relative_to(root),'输出越界 '+p)
    review(p,buf)
    with target.open('xb') as f:f.write(buf)

def verify(root,extract=None):
    regular(root)
    regular(root/'ready.json')
    data=read(root/'ready.json')
    review('ready.json',(root/'ready.json').read_bytes())
    require(data['version']==VERSION and data['owner']==OWNER and data['contract']==CONTRACT and
        data['entry']==ENTRY and data['depends_on']==[],'契约不符')
    rows=data['files']
    names=unique(rows)
    seen=[]
    for path in root.rglob('*'):
        regular(path)
        if path.is_file() and path!=root/'ready.json':seen.append(path.relative_to(root).as_posix())
    require(set(path.name for path in root.iterdir())==set(TOP)|{'ready.json'},'版本根目录有额外项目')
    require(sorted(seen)==names,'有遗漏或额外文件')
    for row in rows:
        require(item(root,row['path'],True)==row,'字节数或 SHA 不符 '+row['path'])
    index=read(file(root,INDEX))
    payload=[r for r in rows if r['path'] not in [INDEX,RECEIPT]]
    tested=evidence(root,payload)
    receipt=receipt_for(root,payload,index,extract)
    require(receipt==read(file(root,RECEIPT)) and data==make_ready(rows,tested,receipt),'版本清单或分卷记录不符')
    if extract is not None:
        for p in (INDEX,RECEIPT):
            add(extract,p,(root/p).read_bytes())
        add(extract,'ready.json',(root/'ready.json').read_bytes())
        verify(extract)
    print('45_CHECK_OK | 文件',len(rows),'合计',sum(x['bytes'] for x in rows),'字节 | 卷数',receipt['volumes'],
          '| 重组',receipt['verified_files'],'件 | ready SHA-256',digest((root/'ready.json').read_bytes()))

def package(plan):
    require(ROOT.name==OWNER and not (ROOT/'ready.json').exists(),'只可在本组工作根封存')
    rows=inventory()
    tested=evidence(ROOT,rows)
    index=volumes(ROOT,rows)
    receipt=receipt_for(ROOT,rows,index)
    review(INDEX,encode(index))
    review(RECEIPT,encode(receipt))
    review('ready.json',encode(make_ready(rows,tested,receipt)))
    linked=sum(r['bytes'] for r in rows if PurePosixPath(r['path']).suffix in BINARY)
    print('45_PLAN_OK | 有效载荷',len(rows),'件，',receipt['verified_bytes'],'字节，',
          receipt['volumes'],'个逻辑卷，同卷复用',linked,'字节，拒绝',len(receipt['fault_checks']['rejected']),'种坏卷或路径')
    if plan:return
    handoff=ROOT/'handoff'
    handoff.mkdir(exist_ok=True)
    regular(handoff)
    root=handoff/VERSION
    require(not os.path.lexists(root) and root.resolve().parent==handoff,'禁止覆盖任何已有交件')
    root.mkdir()
    for rec in rows:
        p=rec['path']
        src=file(ROOT,p)
        dst=root/p
        dst.parent.mkdir(parents=True,exist_ok=True)
        require(dst.parent.resolve().is_relative_to(root),'目标路径越界')
        if src.suffix in BINARY:
            os.link(src,dst)
            require(os.path.samefile(src,dst),'硬链接未成立 '+p)
        else:
            add(root,p,src.read_bytes())
        require(item(root,p)==rec,'实际落地与预检不符 '+p)
    add(root,INDEX,encode(index))
    readback=receipt_for(root,rows,read(file(root,INDEX)))
    require(readback==receipt,'封存回读与预检不符')
    add(root,RECEIPT,encode(readback))
    rows+= [item(root,INDEX),item(root,RECEIPT)]
    rows.sort(key=lambda r:r['path'])
    unique(rows)
    final=make_ready(rows,tested,readback)
    require(evidence(root,rows)==tested,'证据不完整')
    for row in rows:
        require(item(root,row['path'],True)==row,'封存前内容有变化 '+row['path'])
    add(root,'ready.json',encode(final))
    verify(root)

def main():
    ap=argparse.ArgumentParser()
    ap.add_argument('version',choices=[VERSION])
    mode=ap.add_mutually_exclusive_group()
    mode.add_argument('--plan',action='store_true')
    mode.add_argument('--check',action='store_true')
    mode.add_argument('--restore',action='store_true')
    ap.add_argument('--out',help='重组到本组隔离目录的新子目录名。缺省只在内存核对。')
    args=ap.parse_args()
    root=ROOT if (ROOT/'ready.json').is_file() else ROOT/'handoff'/VERSION
    dest=None
    if args.out:
        require(args.restore and ROOT.name==OWNER and root!=ROOT and re.fullmatch(r'45_[a-zA-Z0-9_-]{1,32}',args.out),'还原参数不符')
        target=ROOT/'_local'
        target.mkdir(exist_ok=True)
        regular(target)
        dest=target/args.out
        require(not os.path.lexists(dest) and dest.resolve().parent==target,'重组目标必须是全新目录')
        dest.mkdir()
    if args.check or args.restore:
        if root!=ROOT:regular(root.parent)
        verify(root,dest)
        if args.restore:print('45_RESTORE_OK | 每一卷及每一文件均已重组复核','已写入新目录' if dest else '仅内存')
    else:package(args.plan)

if __name__=='__main__':main()
