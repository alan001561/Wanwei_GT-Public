"""万味山海，独立核验雨夜云层、灯光采样、实际来客站位与游戏入口。只在本目录产生补丁与数值。"""
from pathlib import Path
import sys, re, os, json, difflib, hashlib, math, datetime, shutil, ast, subprocess
sys.dont_write_bytecode=True
ROOT=Path(__file__).resolve().parent
GAME=Path.home()/'Documents'/'ChatGPT'/'开放世界网站'/'.worktrees'/'gt-candidate'
SKY=GAME/'jobs'/'14_skyline'/'project'/'districts'/'glass_tide'/'modules'/'14_skyline'
PORT=GAME/'jobs'/'01_assembly'/'project'/'voyage'
ATELIER=ROOT.parents[1]/'双装核验'/'hawthorn-1227'/'atelier'/'atelier.py'

def file(k,text):
    p=ROOT/k
    assert p.resolve().parent==ROOT and not p.is_symlink()
    if p.exists() and p.suffix!='.json':assert p.read_text('utf-8')==text
    else:p.write_text(text,encoding='utf8',newline='\n')

def patch(changes,src,label):
    original=(SKY/src).read_text('utf-8')
    s=original
    for a,b in changes:
        assert s.count(a)==1
        s=s.replace(a,b)
    body=''.join(difflib.unified_diff(original.splitlines(True),s.splitlines(True),'a/'+src,'b/'+src,n=3))
    file(label,body)
    rc=subprocess.run([shutil.which('git.exe'),'apply','--no-index','--check',str(ROOT/label)],cwd=SKY,stdin=subprocess.DEVNULL,capture_output=True,creationflags=subprocess.CREATE_NO_WINDOW)
    assert rc.returncode==0,rc.stderr
    assert ''.join(difflib.restore(difflib.ndiff(original.splitlines(True),s.splitlines(True)),1))==original
    return hashlib.sha256(body.encode()).hexdigest()

def smooth(a,b,x):
    t=min(1.,max(0.,(x-a)/(b-a)))
    return t*t*(3.-2.*t)

def compare(mist,base,rain,distance,focus):
    near=1.-smooth(12.,155.,focus)
    boost=smooth(.32,.85,mist)*near
    cap=smooth(.32,.85,.39)*near
    blend=(1.-smooth(3.5,7.,distance)) if rain>0 else 0.
    spill=boost+blend*(min(boost,cap)-boost)
    return base*(1.+boost*.42),base*(1.+.42*spill)

def main():
    if not __debug__:raise RuntimeError('请保留断言')
    d=shutil.disk_usage(ROOT)
    assert ROOT.drive.upper()=='E:' and d.free-max(d.total*.15,50*2**30)>64*2**20
    src=[SKY/'module.gd',SKY/'banks.gdshader',SKY/'air_layers.gd',SKY/'data'/'anchors.json',SKY/'data'/'weather_profiles.json',PORT/'harbor.gd',PORT/'neighbors.gd',ATELIER]
    digest=lambda:{p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in src}
    before=digest()
    module,bank,air,anchor,weather,harbor,people,atelier=[p.read_text('utf-8-sig') for p in src]
    assert 'sample.lantern_boost*(1.0 + boost*0.42)' in module and 'smoothstep(0.32, 0.85, mist)*near' in module
    assert 'smoothstep(0.48, 0.98, profile.night)' in air and 'set_shader_parameter("shower", shower)' in air
    assert 'lamp.light_energy = .08 + LIGHT[index]*.55' in harbor and 'lamp.omni_range = 2.9' in harbor
    assert '185.0 if mode != VIEW else 650.0' in harbor
    profiles=json.loads(weather)
    anchors={q['id'].split('_lantern_')[-1]:q['position'] for q in json.loads(anchor) if q['kind']=='lantern'}
    posts=re.findall(r'Vector3\(([^)]+)\)',people.split('const POSTS := [')[1].split(']')[0]);assert len(posts)==14
    point=list(map(float,posts[13].split(',')))
    assert point==[-62.,2.43,64.82]
    def distance(q):return math.hypot(point[0]-q[0],point[2]-q[2])
    offsets={id:round(distance(x),5) for id,x in anchors.items()};assert offsets['dock']>34 and offsets['spawn']<4.2
    shop=list(map(float,re.search(r'store.position = Vector3\(([^)]+)\)',harbor)[1].split(',')))
    assert distance(shop)-math.hypot(.87,1.06)>2.9
    mats=ast.literal_eval(next(k.value for k in ast.parse(atelier).body if isinstance(k,ast.Assign) and getattr(k.targets[0],'id',None)=='SURFACES'))
    assert len(mats)==9 and mats['skin'][1]>.65 and mats['syrup'][1]<.3
    source_count=0;refs=[]
    for path in GAME.glob('jobs/*/project/**/*.gd'):
        if path.stat().st_size>2*2**20 or not path.resolve().is_relative_to(GAME):continue
        source_count+=1
        for i,line in enumerate(path.read_text('utf8',errors='replace').splitlines(),1):
            if 'lantern_strength' in line or '.lighting_sample(' in line:refs.append((path.relative_to(GAME).as_posix(),i))
    usage=[r for r in refs if not r[0].endswith(('14_skyline/module.gd','tools/smoke_skyline.gd'))]
    assert not usage,usage
    skies=ast.literal_eval(re.search(r'const SKIES := (\[.*\])',harbor)[1]);lights=ast.literal_eval(re.search(r'const LIGHT := (\[.*\])',harbor)[1]);assert len(skies)==len(lights)==5
    states={}
    for name,x in zip(skies,lights):
        p=profiles[name];rain=float(name=='local_shower');moon=smooth(.48,.98,x)
        lum=compare(p['mist'],p['lantern_boost'],rain,0,0)
        states[name]={'profile_sample_at_dock':list(map(lambda n:round(n,5),lum)),'host_night':x,'shop_energy':round(.08+.55*x,5),'cloud_multiplier':round(1-.52*rain-.56*moon,5)}
        assert 1.-.52*rain-.56*moon>=0
    storm=compare(profiles['local_shower']['mist'],profiles['night_sailing']['lantern_boost'],1.,0.,0.)
    at_character=compare(.72,1.55,1.,offsets['dock'],0.)
    assert round(storm[0],4)==2.1027 and round(storm[1],4)==1.5811 and at_character[0]==at_character[1]
    tests=0
    for z in range(49):
        d=z*.25
        for f in (0.,12.,20.,64.,122.,155.,172.):
            prev=-1.
            for rr in range(101):
                rain=rr/100
                a,b=compare(.39+.33*rain,1.55,rain,d,f)
                assert 1.55<=b<=a+1.e-10 and b+1.e-10>=prev and (d<7 or abs(b-a)<1.e-10)
                prev=b;tests+=1
    old=[];new=[]
    for i in range(101):
        for j in range(101):
            a=1.-.52*i/100-.56*j/100;b=(1.-.52*i/100)*(1.-.56*j/100)
            if not i or not j:assert abs(a-b)<1.e-12
            old.append(a);new.append(b)
    cloud={'samples':len(old),'before_negative':sum(a<0 for a in old),'after_negative':sum(a<0 for a in new),'min_before':round(min(old),6),'min_after':round(min(new),6)}
    assert cloud['before_negative']==125 and cloud['after_negative']==0
    patches={}
    patches['cloud']=patch([('light *= 1.0 - 0.52 * shower - 0.56 * moon;', 'light *= (1.0 - 0.52 * shower) * (1.0 - 0.56 * moon);')],'banks.gdshader','云底受光.patch')
    boost='\tvar boost := smoothstep(0.32, 0.85, mist)*near'
    patches['sample_only']=patch([('var _lantern_count := 0','var _lantern_count := 0\nvar _dock_lamp := Vector3.INF'),('\t\tif anchor.kind == "lantern":','\t\tif anchor.id == "14_skyline_lantern_dock":\n\t\t\t_dock_lamp = anchor.position\n\t\tif anchor.kind == "lantern":'),(boost,boost+'''
	var spill := boost
	if rain > 0.0 and _dock_lamp.is_finite():
		var mask := 1.0 - smoothstep(3.5, 7.0, p.distance_to(_dock_lamp))
		var cap := smoothstep(0.32, 0.85, _profiles.night_sailing.mist) * near
		spill = lerpf(boost, minf(boost, cap), mask)'''),('sample.lantern_boost*(1.0 + boost*0.42)','sample.lantern_boost*(1.0 + spill*0.42)')],'module.gd','仅灯光查询-待接入确认.patch')
    assert before==digest()
    result={'asof':datetime.datetime.now().astimezone().isoformat(timespec='seconds'),'originals':before,'patches':patches,'port':{'character':point,'lamp_distance_xz':offsets,'shop_distance_xz':round(distance(shop),6),'shop_radius':2.9,'scanned_scripts':source_count,'references':refs,'unresolved_consumers':usage},'materials':mats,'profile_pairs':states,'artificial_night_rain':{'dock':storm,'character':at_character,'at_dock_reduction_pct':round(100*(storm[0]-storm[1])/storm[0],4),'distance_sweep':tests},'cloud':cloud,'scope':'标准天气参数和额外组合的源公式。灯强未被来客照明直接消费，出港角色在候选作用范围之外。游戏中的灯光、曝光、材质显示、画面与性能另验。'}
    file('港灯复核.json',json.dumps(result,ensure_ascii=False,indent=2)+'\n');print(offsets,tests,len(refs),source_count,cloud,states['sunset'],states['local_shower'])
if __name__=='__main__':main()
