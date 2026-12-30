"""本机单次汇总。只读已有模型和独立证据，不导入模型，不访问聊天、网络或游戏存档。"""
from pathlib import Path
import hashlib, json, os, sys, html, re, datetime, shutil, math
sys.dont_write_bytecode=True
B=Path(__file__).resolve().parent
sys.path.insert(0,str(B/'模型核验'))
import 核对角色 as gl
C=B/'C组表情候选'
D=B/'双装核验'
notes=B/'验收台记录'
feet=B/'脚底运动'
turn=feet/'转身复验'
scripts=('stage.gd','attention.gd','expression.gd','project.godot')

def get(p):return json.loads(p.read_text('utf-8-sig'))
def sha(p):
    with p.open('rb') as fp:return hashlib.file_digest(fp,'sha256').hexdigest()
def save(p,s):
    assert p.resolve().parent==B and not p.is_symlink()
    tmp=p.with_name(p.name+'.tmp.90eb0345');assert not tmp.exists()
    tmp.write_text(s,encoding='utf8',newline='\n');os.replace(tmp,p)

def select(i):
    key=gl.KEYS[i]
    group=gl.BATCH[i]
    if i<8:return None,gl.getpath(i,'开发源件'),None
    if i<13:return C,C/'exports'/'models'/(key+'.glb'),C/'exports'/(key+'.blend')
    return D,D/'hawthorn-1227'/'studio'/'cast'/(key+'.glb'),D/'hawthorn-1227'/'masters'/(key+'.blend')

def read_run(path,needle):
    if not path.is_file():return False
    s=path.read_text('utf8');return needle in s and 'ERROR:' not in s and 'FAIL' not in s

def bound_mode(key,mode,digest,candidate):
    suffix=['','-gaze','-light'][mode]
    label=key+suffix
    page=notes/(label+'-复验.json');log=notes/(label+'-console.log')
    if not page.is_file() or not log.is_file():return False
    proof=get(page)
    if not (proof['passed'] and proof['subject']==key and proof['mode']==mode and proof['model']==digest
            and proof['file']==log.name and proof['console_hash']==sha(log)
            and proof['scripts']=={f:sha(B/'人物验收台'/f) for f in scripts}):return False
    if not read_run(log,'REVIEW_PASS actor='+key+' headless=true'):return False
    body=log.read_text('utf8')
    source=['已核结构的候选' if candidate else '开发源件','限制叠加后的表情','局部柔光候选'][mode]
    if ('REVIEW_PAIR '+key+' same='+('true' if mode else 'false')+' source='+source+' controls=') not in body:return False
    samples=[json.loads(s) for s in re.findall(r'^REVIEW_MOTION [01] (\{[^\r\n]*\})',body,re.M)]
    if samples!=proof['samples'] or len(samples)!=2 or any(s['samples']<30 for s in samples):return False
    if mode==1:
        q=samples[1]
        if 'REVIEW_BOUND 1 true' not in body or not all(.0005<q[k+'_X']<=.001902 and q[k+'_Y']<=.001202 for k in ('iris.L','iris.R')):return False
        if not (q['lipUp_Y']<=.000902 and q['lipDown_Y']<=.003902):return False
    return True

def stance(key,digest):
    out={'fixed':False,'turn':False,'slide':None,'peak':None,'yaw':None,'frames':None}
    fixed=feet/(key+'.json')
    if fixed.exists():
        r=get(fixed)
        if r['key']==key and r['sha256']==digest and r['script']==sha(feet/'脚底采样.py') and len(r['clips'])==2:
            out['fixed']=not r['review'] and all(c['frames']>=100 and set(c['feet'])=={'foot.L','foot.R'}
                    and all(not f['review'] and f['pad_vertices']>=3 and max(f['peak_xz'],f['peak_y'],abs(f['lowest']),abs(f['highest']))<=5 for f in c['feet'].values()) for c in r['clips'].values())
    p=turn/(key+'.json');log=B/'冷导入记录'/(key+'-站姿-输出.log')
    if not (p.is_file() and log.is_file()):return out
    info=get(p);val=info['result'];a,b=val['base'],val['candidate']
    if (val['actor']==key and info['model']['model']==digest and info['script']==sha(turn/'foot_turn.gd')
         and info['patch']==sha(turn/'换装候选-转身站稳.patch') and info['log']==sha(log)
         and val['frames']==a['frames']==b['frames']>=240 and a['vertices']==b['vertices']>=6
         and a['peak_mm']>5. and max(b['peak_mm'],b['vertical_mm'])<=5 and val['max_yaw_diff']<.04):
        out.update(turn=True,slide=a['peak_mm'],peak=b['peak_mm'],yaw=math.degrees(val['max_yaw_diff']),frames=val['frames'])
    return out

def inspect(i,base,previous=None):
    key=gl.KEYS[i];name=gl.ACTORS[i];folder,path,master=select(i);origin=base[key]['开发源件']
    src=gl.getpath(i,'开发源件')
    def match(p,code,prior_key):
        state=[p.stat().st_size,p.stat().st_mtime_ns]
        if not previous or previous.get(prior_key)!=state or previous.get(prior_key+'Hash')!=code:
            assert sha(p)==code
        return state
    original_state=match(src,origin['sha256'],'originalStat')
    if folder:
        data=get(folder/(key+'-核验.json'))
        assert path.resolve().is_relative_to(folder) and master.is_file() and master.stat().st_size>1024
        assert data['sha256']==path.with_suffix('.verified').read_text('ascii').strip()
        selected_state=match(path,data['sha256'],'selectedStat')
        if i<13:assert data['triangles']==origin['triangles'] and data['materials']==origin['materials']
    else:data=origin;selected_state=original_state
    assert len(data['affected'])==8 and min(data['affected'].values())>0 and set(data['affected'])==set(gl.FACE)
    assert data['bytes']==path.stat().st_size and data['has_color']
    cold=B/'冷导入记录'/(key+'.json');imported=False
    if cold.exists():
        check=get(cold);e=check['engine'];imported=check['verified'] and check['sha256']==data['sha256'] and e['idle'] and e['greet'] and e['sampled'] and e['face']==8 and e['name']==key
        log=cold.parent/check.get('log',key+'-实例化-输出.log')
        assert log.resolve().parent==cold.parent and log.name in (key+'-实例化-输出.log',key+'-游戏设置-输出.log')
        if 'raw_idle_loop' in e:imported=imported and e['game_idle_crossed'] and e['game_greet_returned'] and e['raw_greet_loop']==0
        imported=imported and read_run(log,'COLD_OK ') and [json.loads(v[8:]) for v in log.read_text('utf8').splitlines() if v.startswith('COLD_OK ')]==[e]
        if imported and 'console' in check:imported=check['console']==sha(log)
    headless,gaze,light_ok=[bound_mode(key,n,data['sha256'],bool(folder)) for n in range(3)]
    return {'key':key,'name':name,'group':gl.BATCH[i].upper(),'candidate':bool(folder),'model':path.relative_to(B).as_posix() if folder else path.as_uri(),'master':master.relative_to(B).as_posix() if master else '',
            'originalStat':original_state,'originalStatHash':origin['sha256'],'selectedStat':selected_state,'selectedStatHash':data['sha256'],
            **stance(key,data['sha256']),
            'sha256':data['sha256'],'triangles':data['triangles'],'base':origin['triangles'],'joints':data['joints'],'materials':data['materials'],'bytes':data['bytes'],'face':len(data['affected']),
            'headless':headless,'cold':imported,'gaze':gaze,'light':light_ok,'proof':(folder/(key+'-核验.json') if folder else B/'模型核验'/'模型核验.json').relative_to(B).as_posix()}

def main():
    if not __debug__:raise RuntimeError('请保留断言')
    d=shutil.disk_usage(B);assert B.drive.upper()=='E:' and d.free-max(.15*d.total,50*2**30)>64*2**20
    base=get(B/'模型核验'/'模型核验.json')['models']
    old={r['key']:r for r in get(B/'人物验收数据.json')['rows']} if sys.argv[1:]==['--update'] else {}
    rows=[inspect(i,base,old.get(k)) for i,k in enumerate(gl.KEYS)]
    assert len(rows)==15 and len({r['key'] for r in rows})==15
    stats={flag:sum(bool(q[flag]) for q in rows) for flag in ['candidate','face','headless','cold','gaze','light','fixed','turn']}
    totals={k:sum(q[k] for q in rows) for k in ['base','triangles','bytes']};assert stats['candidate']==7 and stats['face']==15
    result={'time':datetime.datetime.now().astimezone().isoformat(timespec='seconds'),'stats':stats,'sums':totals,'rows':rows}
    anchor=lambda target,title:'<a href="'+html.escape(target,quote=True)+'">'+html.escape(title)+'</a>'
    def status(ok,file):
        if not ok:return '<span class="waiting">待验</span>'
        assert (B/file).is_file()
        return '<a class="pass" href="'+html.escape(file,quote=True)+'">通过</a>'
    items=[]
    for r in rows:
        n=r['key'];files=anchor(r['model'],'GLB')+('　'+anchor(r['master'],'母件') if r['master'] else '')
        delta=r['triangles']-r['base']
        cells=[f'<b>{r["name"]}</b><small>{r["group"]} 组 · '+('独立候选' if r['candidate'] else '开发源件')+'</small>',
            f'{r["triangles"]:,}<small>'+('与原件相同' if not delta else f'较原件 +{100*delta/r["base"]:.1f}%')+'</small>',
            anchor(r['proof'],str(r['joints'])+' / '+str(r['materials']))+f'<small>{r["bytes"]/2**20:.2f} MiB</small>',
            status(r['cold'],'冷导入记录/'+n+'.json'),status(r['headless'],'验收台记录/'+n+'-console.log'),status(r['gaze'],'验收台记录/'+n+'-gaze-console.log'),status(r['light'],'验收台记录/'+n+'-light-console.log'),
            status(r['fixed'],'脚底运动/'+n+'.json'),status(r['turn'],'脚底运动/转身复验/'+n+'.json'),files]
        headers=['造型','三角面','骨骼 / 材质','冷导入','动作','口型追视','柔光开关','鞋底','转身','文件']
        items.append('<tr data-g="'+r['group']+'" data-cold="'+str(int(r['cold']))+'" data-open="'+str(int(not all(r[z] for z in ('cold','headless','gaze','light','fixed','turn'))))+'">'+''.join(f'<td data-label="{h}">{cell}</td>' for h,cell in zip(headers,cells))+'</tr>')
    template=(B/'人物表模板.txt').read_text('utf8');labels={'ROWS':''.join(items),'HEAD':''.join('<th>'+h+'</th>' for h in headers),'STAMP':result['time'].replace('T',' '),'SIZE':f'{totals["bytes"]/2**20:.1f}','INCREASE':f'{totals["triangles"]-totals["base"]:,}',**{k.upper():str(v) for k,v in stats.items()}}
    tests=[r for r in rows if r['turn']]
    if tests:
        peak=max(tests,key=lambda r:r['slide'])
        labels['DETAIL']=f'在已实测的 {len(tests)} 套中，{peak["name"]}原先横移最明显，鞋底最多移动 {peak["slide"]:.2f} 毫米。改用腰部和胸部转动后，同一组 {peak["frames"]} 帧里最多移动 {peak["peak"]:.2f} 毫米，头部朝向最大差异 {peak["yaw"]:.2f}°。'
    else:labels['DETAIL']='等待同场景、同动作的转身对照。'
    for key,value in labels.items():template=template.replace('@@'+key+'@@',value)
    assert '@@' not in template and template.count('<tr data-g=')==15
    for url in re.findall(r'href="([^"#]+)"',template):assert url=='人物验收数据.json' or url.startswith('file:') or (B/url).is_file(),url
    save(B/'人物验收数据.json',json.dumps(result,ensure_ascii=False,indent=2)+'\n');save(B/'人物验收总览.html',template)
    print('本机角色',stats,totals)
if __name__=='__main__':main()
