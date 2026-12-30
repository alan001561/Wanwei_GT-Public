from pathlib import Path
import json, hashlib, html, statistics, shutil, re, struct, sys, math, os

HERE=Path(__file__).resolve().parent
OUT=HERE.parent
WORK=Path(r'D:\AI项目工作区\万味山海-灯穗港环境-7e4766e9')
CAP=WORK/'evidence'
REFERENCE=Path(r'E:\AI总控中心\项目\画质实验\万味山海-写实版\checks\coast3-capture')
TEST='--layout-test' in sys.argv
PRE=REFERENCE if TEST else CAP/'before'
POST=REFERENCE if TEST else CAP/'after'
HTML=(HERE/'页面模板.html').read_text(encoding='utf-8')
TEXT=(OUT/'环境渲染提示词.md').read_text(encoding='utf-8')

def check(cond,why):
    if not cond: raise ValueError(why)

def digest(p):
    with p.open('rb') as handle: return hashlib.file_digest(handle,'sha256').hexdigest()

def check_space():
    space=shutil.disk_usage(OUT)
    check(space.free-max(50*2**30,.15*space.total)>96*2**20,'E 盘余量不足')
    check(OUT.resolve()==OUT.absolute() and (OUT/'实机画面').resolve()==OUT/'实机画面','输出目录有链接')

def marked_up(text):
    out=[]; bullets=False
    for s in text.splitlines():
        if not s.strip():continue
        if bullets and not s.startswith('- '):out.append('</ul>');bullets=False
        if s.startswith('# '):continue
        if s.startswith('## '):out.append('<h3>'+html.escape(s[3:])+'</h3>')
        elif s.startswith('- '):
            if not bullets: out.append('<ul>');bullets=True
            out.append('<li>'+html.escape(s[2:])+'</li>')
        else:out.append('<p>'+html.escape(s)+'</p>')
    if bullets:out.append('</ul>')
    return ''.join(out)

def records(parent):
    data=json.loads((parent/'views.json').read_text(encoding='utf-8-sig'))
    check(isinstance(data,list) and len({entry['view'] for entry in data})==len(data),'机位名称重复或记录格式不符')
    return {row['view']:row for row in data}

def verify_cam(a,b):
    for k in ['view','position','rotation','weather','sun','low']:
        check(k in a and a[k]==b.get(k),f"{a['view']} 镜头或光照条件不相符 {k}")
    for k in ['fov','size','width','height','msaa','quality','resolution','time_of_day','method','gpu','godot']:
        check(a.get(k)==b.get(k),f"{a['view']} 参数不同 {k}")

def png_info(path):
    with path.open('rb') as f: head=f.read(24)
    check(head.startswith(b'\x89PNG\r\n\x1a\n') and head[12:16]==b'IHDR','原图格式无效')
    return struct.unpack('>II',head[16:24])

def read_frame_stats(info):
    frames=info.get('frames')
    check(frames and all(math.isfinite(x) and x>0 for x in frames),'缺少有效的帧时间记录')
    x=sorted(frames);n=len(x)
    return n,statistics.median(x),x[math.ceil(n*0.95)-1]

SCENES={
 'dock':['栈桥尽头','近景 · 木板','板缝与钉头','放大画面下方，沿木纹看板端的接缝、钉头和临水一侧的深浅变化。','49% 85%'],
 'harbor':['灯笼入口','日间 · 石岸','灯座与石板','看右侧石座底部与铺地相接的位置，再看栈桥中线能否把视线带到帆船上。','84% 68%'],
 'night':['潮汤客栈','夜间 · 街巷','客栈门前','回到客栈入口，查看街巷灯火和门前铺地的层次。','54% 73%'],
 'night_port':['夜间栈桥','夜间 · 港口','夜色里的归船','关注灯下石座的暗部层次，看看木栈桥的边缘是否清楚。','84% 68%'],
 'landing':['石岸灯座','近景 · 接地','石座脚下的阴影','沿石座的落地边缘观察，检查接触处的阴影过渡是否随距离逐渐变淡。','49% 72%'],
 'mooring':['码头斜望','日间 · 缆桩','从侧面检查木板','在斜向视角检查各块木板的接缝与钉头，留意临水一侧的木色和明暗变化。','47% 82%'],
 'waterfront':['水岸远景','日间 · 全景','从水面回望','从远处观察整座栈桥，留意木板细纹是否干扰了岸线、建筑和泊船的轮廓。','52% 55%'],
 'low':['轻量画质','日间 · 入口','低画质下的细节','查看同一处灯座和木栈桥在轻量画质下的表现，检查细节是否仍与整体光向一致。','84% 68%'],
 'feast':['客栈夜景','夜间 · 街巷','客栈门前','查看街巷与客栈的灯光，确认改动范围之外的场景仍能正常显示。','50% 65%'],
 'rain':['雨中灯穗港','雨天 · 栈桥','雨天的路面','查看石板与栈桥受潮的深浅，留意雨天仍能否看清路面边界。','50% 80%'],
 'street':['沿街回望','日间 · 街巷','石板路的层次','查看客栈方向的铺地和街道边缘。','50% 75%'],
 'sailing':['船上回望','水面 · 航道','从船上看港口','查看栈桥与海岸的远距离轮廓。','48% 60%']}

def build():
    check_space();old,new=records(PRE),records(POST);shots=[];evidence=[];perf=[]
    keys=['dock','harbor','feast','waterfront','low'] if TEST else ['landing','harbor','mooring','dock','night_port','rain','waterfront','night','low','feast','street','sailing']
    for name in keys:
        if name not in old or name not in new: continue
        if len(shots)>=9: break
        verify_cam(old[name],new[name])
        label,tag,title,note,anchor=SCENES[name]
        row=dict(id=name,name=label,tag=tag,title=title,note=note,target=anchor)
        ev={'view':name,'conditions':old[name],'after':new[name]}
        for side,folder in [('before',PRE),('after',POST)]:
            source=folder/(name+'.png');w,h=png_info(source)
            check((w,h)==(row.get('width',w),row.get('height',h)),name+' 分辨率不同')
            row.update(width=w,height=h);ev[side+'_sha256']=digest(source)
            if TEST:row[side]=source.as_uri()
            else:
                local=OUT/'实机画面'/f'{name}-{side}.png'
                check(local.resolve()==local and (not local.exists() or local.stat().st_nlink==1),'输出路径异常')
                if not local.exists() or digest(local)!=ev[side+'_sha256']:shutil.copyfile(source,local)
                check(ev[side+'_sha256']==digest(local),'截图传输校验失败')
                row[side]=local.relative_to(OUT).as_posix()
        if not TEST and ev['before_sha256']==ev['after_sha256']:
            row['note']='这组实机截图逐字节一致，可用来检查环境改动是否影响了这一视角。'
        evidence.append(ev);shots.append(row)
    check(shots and (TEST or any(r['before_sha256']!=r['after_sha256'] for r in evidence)),'未找到可验证的变化')
    check(len(set((r['width'],r['height']) for r in shots))==1,'截图分辨率未统一')
    if not TEST and all((CAP/k/'views.json').is_file() for k in ['perf-before','perf-after']):
        a,b=records(CAP/'perf-before'),records(CAP/'perf-after')
        for name in SCENES:
            if name not in a or name not in b:continue
            verify_cam(a[name],b[name]);n,m,t=read_frame_stats(a[name]);n2,m2,t2=read_frame_stats(b[name]);check(n==n2,'两组帧数不同')
            if name in old:verify_cam(old[name],a[name])
            perf.append(dict(name=SCENES[name][0],median=[m,m2],p95=[t,t2],count=n))
    w=shots[0]['width'];h=shots[0]['height'];size=f'{w} × {h}'
    finding='';method=f'对比采用相同的相机位置、朝向、天气、主光方向与画质，分辨率为 {size}。'
    if perf:
        method+='表中从左到右依次为改前与改后，每帧耗时越短越好。P95 代表 95% 的帧在该时间内完成。'
        finding='结果只反映本机这次采样。其他程序负载会影响帧耗，单次数据不宜用来推断所有场景的表现。'
    else: finding='本页未列出可对照的完整帧耗样本。'
    params='基于《万味山海·琉璃潮洲》写实候选 2.2.0-realism.1。对比图保留引擎原始输出，放大仅改变显示比例。'
    if TEST:
        method='页面布局校验。左右均为相同的历史机位，不代表本轮改动。';finding='仅供交互测试';params='';
        perf=[dict(name='交互校验',median=[0.,0.],p95=[0.,0.],count=0)]
    cfg=dict(shots=shots,perf=perf,method=method,finding=finding,params=params)
    if not TEST:
        geo1=json.loads((CAP/'geometry/geometry-before.json').read_text('utf-8'))
        geo2=json.loads((CAP/'geometry/geometry-after.json').read_text('utf-8'))
        rope=geo2['rope']; checks=(CAP/'check/godot.log').read_text('utf-8')
        check(geo1['collision']==geo2['collision'] and geo1['lights']==geo2['lights'],'碰撞或灯光数量不一致')
        check(rope['boarding_margin']>0 and rope['cargo_clearance']>0 and abs(rope['min_height'])<.0001 and not rope['degenerate'],'盘绳与地形冲突')
        check('VOYAGE PASS failures=0' in checks,'需重新验证游玩路线')
        cfg['walk']=f"码头的 {len(geo2['collision'])} 个碰撞体保持原位。盘绳贴合甲板，离登船通道边缘约 {round(rope['boarding_margin']*100)} 厘米。取鱼、送餐、点灯、登船与回港均通过自动检查。"
        move=CAP/'move-after'
        if (move/'views.json').exists() and 'VISUAL PASS move views=2' in (move/'godot.log').read_text('utf-8'):
            samples=records(move);cfg['motion']=[]
            for name,title in [('glide','向船走近'),('turn','从帆船转向岸边')]:
                items=samples[name]['motion'];check(len(items)==5,'动态机位采样数量')
                frames=[]
                for row in items:
                    check(re.fullmatch(name+r'_(0|15|30|45|59)',row['name']),'未知移动采样')
                    source=move/(row['name']+'.png');check(png_info(source)==(w,h),'移动原图分辨率')
                    target=OUT/'实机画面'/source.name
                    check(source.resolve()==source and target.resolve()==target,'移动采样路径异常')
                    if not target.is_file() or digest(source)!=digest(target):shutil.copyfile(source,target)
                    check(digest(source)==digest(target),'移动原图校验')
                    frames.append(target.relative_to(OUT).as_posix())
                cfg['motion'].append(dict(name=title,frames=frames))
    extra=HERE/'页面说明.json'
    if not TEST and extra.exists():
        spec=json.loads(extra.read_text('utf-8-sig'))
        for k in ['method','finding','params']:
            if k in spec:cfg[k]=spec[k]
        for row in shots:
            for k in ['name','tag','title','target','note']:
                if k in spec.get(row['id'],{}): row[k]=spec[row['id']][k]
    pair=CAP/'pair-after'
    if not TEST and (pair/'views.json').exists() and (pair/'godot.log').exists() and 'VISUAL PASS pair views=12' in (pair/'godot.log').read_text('utf-8'):
        values=json.loads((pair/'views.json').read_text('utf-8-sig'))
        check(len(values)==12,'交错采样不完整')
        updated=[]
        for name in ('harbor','dock','low'):
            rows=[r for r in values if r['view']==name]
            check([r['step'] for r in rows]==[0,1,2,3] and [r['variant'] for r in rows]==['before','after','after','before'],'交错采样次序异常')
            separate=[]
            for r in rows:
                verify_cam(old[name],r)
                check(r['warmup']==48 and len(r['frames'])==240,'采样设置异常')
                count,med,p95=read_frame_stats(r)
                check(abs(med-r['median_ms'])<.0001 and abs(p95-r['p95_ms'])<.0001,'原始帧与摘要不符')
                separate.append({'variant':r['variant'],'median':med,'p95':p95,'draws':r['draws'],'triangles':r['triangles']})
            medians=[];p95s=[]
            for side in ('before','after'):
                sample=[x for r in rows if r['variant']==side for x in r['frames']]
                count,med,p95=read_frame_stats({'frames':sample});medians.append(med);p95s.append(p95)
            updated.append(dict(name=SCENES[name][0],median=medians,p95=p95s,count='2 × 240',blocks=separate))
        cfg['initial']=cfg['perf'];cfg['perf']=updated
        cfg['method']='在同一次运行中，以改前、改后、改后、改前的顺序交替测量。每轮预热 48 帧，再记录 240 帧。每个版本合并两轮，共 480 帧。表中从左到右依次为改前与改后，帧耗越低越好。'
        cfg['finding']='P95 表示 95% 的帧在该时长内完成。不同测试时段的系统负载会影响结果，以下保留首轮独立启动数据。'
        cfg['params']='同一机位、相同天气与光向 · 写实候选 2.2.0-realism.1 · Godot 4.8 · OpenGL · RTX 5060 Laptop · 1280 × 720。'
        if (HERE/'复测说明.txt').is_file():cfg['finding']=(HERE/'复测说明.txt').read_text('utf-8').strip()
    if not TEST:
        (HERE/'帧耗汇总.json').write_text(json.dumps({'first':cfg.get('initial',cfg['perf']),'paired':cfg.get('perf',[]) if 'initial' in cfg else []},ensure_ascii=False,indent=2),'utf-8')
    code=HTML.replace('__RAW__',html.escape(TEXT,quote=False)).replace('__PROSE__',marked_up(TEXT)).replace('__DATA__',json.dumps(cfg,ensure_ascii=False).replace('<','\\u003c'))
    if TEST:code=code.replace('<h1>灯穗港</h1>','<h1>页面预检</h1>').replace('环境渲染对比 <span','仅核对布局 <span')
    dest=HERE/'页面预检.html' if TEST else OUT/'灯穗港环境对比.html'
    check(dest.resolve()==dest,'目标路径异常')
    dest.write_text(code,encoding='utf-8',newline='\n')
    if not TEST:
        (HERE/'画面校核.json').write_text(json.dumps(dict(size=size,pairs=evidence,stats=cfg['perf'],html_sha256=digest(dest),prompt_sha256=digest(OUT/'环境渲染提示词.md')),ensure_ascii=False,indent=2),'utf-8')
    print(dest,len(shots),'pairs',len(perf),'performance rows');print('Views:',[s['id'] for s in shots])
if __name__=='__main__':build()