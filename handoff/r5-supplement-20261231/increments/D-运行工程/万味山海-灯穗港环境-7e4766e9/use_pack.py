from pathlib import Path
p=Path(__file__).parent
f=p/'far.py';s=f.read_text('utf-8')
s=s[:s.index('def select(variant):')]+'''ROPE=Path('districts/glass_tide/modules/03_streets/dockyard.gd')
def pieces(variant):
    x={p:W/p for p in FILES+[NEW]} if variant!='before' else {}
    if variant=='candidate':x[ROPE]=ROOT/'ropework'/ROPE
    return x

def select(variant):
    import zipfile
    guard(380*M)
    check(variant in ('before','after','candidate'),'阶段错误')
    check(all(digest(PLAY/p)==digest(S/p) for p in FILES) and not (PLAY/NEW).exists(),'近景上游发生变化')
    check(digest(PLAY/ROPE)=='fa59079c545587513a2ad259b2c9cb28e867cfb4e3ad28993ad1e9f35d94a9da','上游盘绳发生变化')
    if variant=='before':return ''
    path=ROOT/('cape.zip' if variant=='after' else 'harbor_final.zip')
    stage=path.with_suffix('.part')
    check(not stage.exists() and path.resolve()==path,'请检查资源包')
    with zipfile.ZipFile(stage,'x') as z:
        for rel,src in pieces(variant).items():
            item=zipfile.ZipInfo(rel.as_posix(),date_time=(2026,12,28,0,0,0));item.compress_type=zipfile.ZIP_DEFLATED
            z.writestr(item,src.read_bytes())
    with zipfile.ZipFile(stage,'r') as z:
        check(all(z.read(rel.as_posix())==src.read_bytes() for rel,src in pieces(variant).items()),'覆盖包损坏')
    os.replace(stage,path)
    print('Mounted resources ready',variant,digest(path)[:12],flush=True)
    return str(path)

'''+s[s.index('def ready('):]
s=s.replace("variant in ('before','after') and mode", "variant in ('before','after','candidate') and mode")
s=s.replace("'move','clay','smoke','only'", "'move','clay','smoke','only','rope','orientation'")
s=s.replace("('check','sea_trial','land')", "('check','sea_trial','land','orientation')").replace("('check','sea_trial','land','lint')", "('check','sea_trial','land','lint','orientation')")
s=s.replace("elif mode=='land':args+=", "elif mode=='orientation':args+=['--script',str(ROOT/'winding.gd')]\n        elif mode=='land':args+=")
s=s.replace("else:args+=['--script',str(probe())]", "else:args+=['--script',str(ROOT/'rope_probe.gd' if mode=='rope' else probe())]")
s=s.replace("            select(variant)\n            print('Far test'", """            env['DENGSUI_PACK']=select(variant)
            env['DENGSUI_PROBE']=''
            if mode!='lint':
                if '--script' in args:
                    pos=args.index('--script');env['DENGSUI_PROBE']=args.pop(pos+1);args.pop(pos)
                args+=['--script',str(ROOT/'cape_start.gd')]
            print('Far test'""")
s=s.replace("{str(p):digest(PLAY/p) for p in FILES+([NEW] if variant=='after' else [])}","{str(p):digest(x) for p,x in (pieces(variant) or {p:PLAY/p for p in FILES}).items()}")
s=s.replace("if variant=='before' and (ROOT/'faractive'/NEW).is_file():select('after')", "check(all(digest(PLAY/p)==digest(S/p) for p in FILES),'上游发生变化')")
s=s.replace("if mode in ('check'", "if mode in ('check'")
s=s.replace("            check(not proc.returncode", "            check(mode in ('lint','smoke') or 'PASS' in log,'没有验收标记')\n            check(not proc.returncode")
f.write_text(s,'utf-8',newline='\n')
p=p/'land_test.gd';s=p.read_text('utf-8').replace('var ws=game.get_world_3d().direct_space_state','var ws=game.get_world_3d().direct_space_state\n\tvar eligible:=0\n\tprint("FRAME ",district.global_transform)')
s=s.replace('range(-578,-191,27)','range(-627,-178,14)').replace('range(-279,209,31)','range(-320,226,15)')
s=s.replace('var query:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*(where+1.),p+Vector3.UP*(where-1.))','eligible+=1\n\t\t\tvar query:=PhysicsRayQueryParameters3D.create(district.to_global(p+Vector3.UP*(where+1.)),district.to_global(p+Vector3.UP*(where-1.)))').replace('result.position.y-where','district.to_local(result.position).y-where')
s=s.replace('ray_count>30 and ray_error<.002','ray_count>30 and ray_count==eligible and ray_error<.002').replace('"rays":ray_count','"attempted":eligible,"rays":ray_count')
p.write_text(s,'utf-8',newline='\n')