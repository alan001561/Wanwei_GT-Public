"""留火渡九位掌灶人。Blender 无界面生成，沿用本项目 17 组的衣片和骨架。"""
import sys, math, os, pathlib, random, bpy
from math import pi, tau, cos, sin, radians
from mathutils import Vector as V, Quaternion
sys.dont_write_bytecode = True
BASE = pathlib.Path(__file__).resolve().parents[1]
OUT = BASE / 'jobs/01_assembly/project/voyage/liuhuo/cast'
# 人物代号、衣型、身量、衣色（面、里、衬、缎、金线）、发色、职业印记
ROLES = {
    'mixian': ('c','tangou',1.018,'1d847f 162c4b fff7df eb7241 e8b967','17192f 303850 4fa39b e3cbbb',6),
    'xiaolong': ('c','tangyuan',.974,'95c6d5 365369 fff6dc be5238 c49a56','231a29 754741 c99068 f7be87',12),
    'naidou': ('c','xueli',1.083,'275881 163156 fff6ee 9b3526 e4a94c','161425 2e2229 6d3e32 db956d',4),
    'mapo': ('b','ciba',1.028,'be3624 542235 fff0cd 4c974a f9b451','301923 673336 c04e25 f09461',5),
    'daoxiao': ('a','guokui',.995,'456488 1e2438 f3d9ac 8a3326 e4a552','171622 383043 726584 c6b595',3),
    'yuwan': ('a','zongzi',.953,'277f96 15304a f9edd3 cf4932 b6d9db','201c29 533a36 9d6250 f6ad63',7),
    'outang': ('c','hetao',1.047,'824467 392e49 f8e6ca 42927c dfaf70','231c32 4b3052 bd6b72 edbda9',9),
    'yuebing': ('c','tuanzi',.964,'263e78 21193c fff4ce d15641 f4c25f','31203c 50315b 90547a e9a187',8),
    'chaotang': ('b','taohua',1.055,'236774 102a46 ffe4bb f36938 ecbe64','101727 162b3d 305a67 7db6b7',2),
}
role=sys.argv[sys.argv.index('--')+1]
type_id,base,height,cloth,hair,pin=ROLES[role]
sys.path[:0]=[str(BASE/'jobs/17_characters'/type_id),str(BASE/'jobs/17_characters')]
sys.path.insert(0,str(BASE/'tools'))
import technique
primary,dark,cream,accent,gilt=cloth.split()
black,mid,tip,gloss=hair.split()
X,D,Z=V((1,0,0)),V((0,1,0)),V((0,0,1))
random.seed(713)

def lacquer(g,p,v,r,axis,material='gold'):
    g.bone=axis
    g.rod(p,p+v,r,'633021','silk',18)
    for u in (.02,.065,.93,.975):
        g.rod(p+v*(u-.01),p+v*(u+.01),r*1.08,gilt,material,16)

def cinque(g,p,n,r,count,ink,core):
    dx=n.cross(Z if abs(n.dot(Z))<.97 else D).normalized()
    dy=n.cross(dx).normalized()
    for i in range(count):
        a=i*tau/count
        dir=cos(a)*dx+sin(a)*dy
        g.gem(p+dir*r*.61,(r*min(.23,1.34/count),r*.09,r*.415),ink,'silk',10,6,axis=dir,hint=dir.cross(n))
    g.gem(p+n*r*.061,r*.246,core,'gold',14,8)

def hairpin(g,at):
    g.bone='head'
    if role=='chaotang':
        for j in [0,1]:
            a=at-X*20+Z*(2+j*2)
            b=at+X*(5+j*4)+Z*(6+j*2.8)
            g.rod(a,b,[.23,.44],('802b1a','855026')[j],'silk')
            g.gem(b,.72,cream,'gold')
    if role=='daoxiao':
        for j in range(2):
            g.loop(at-X*11+Z*(1.46*j),11.71,12.83,.81,('8f412b','becbdd')[j],'silk',k=52)
    g.stroke([at-X*7-Z*.4,at-X*2+D*1.1,at+D*1.3],.31,gilt,'gold')
    if role in ['mapo','chaotang']:
        for i in range(2):
            p=at+X*(i*1.8)-Z*i*.68+D*1.4
            if role=='mapo':
                g.stroke([p,p+X*.5-Z*2,p+X*2-Z*4.9,p+X*2.12-Z*6],lambda f:1.2*(1-f)**.58,'eb3b1b','silk',12)
                g.rod(p,p+Z*1.5,.21,'6a9042','silk')
            else:
                g.rod(p,p-Z*(4+i*2),.11,gilt,'gold',6)
                g.gem(p-Z*(4+i*2),(.58,.61,.88),accent if i else cream,'gold')
    else:
        cinque(g,at+D*1.5,D,3.61,pin,cream if role!='daoxiao' else accent,gilt)
        g.rod(at+D,at+D-Z*5,.1,gilt,'gold',7)
        g.gem(at+D-Z*5,(.61,.64,1.07),accent,'silk')
    if role=='naidou':
        for s in [-1,1]:
            for k in range(10):
                p=V((s*(12.8+.65*sin(k*.6)),5.01,154-k*1.19))
                g.gem(p,.652,'c74b2d' if k%3==0 else 'fbe7ae','gold',10,6)

def engraved(g,p,dir,side,n,rad,count):
    for a,r,ink in [(0,rad,'7a422c'),(1.24,.93*rad,'b2633b'),(2,.859*rad,'f3ae48')]:
        s=p+n*a
        g.rod(s-n*1.22,s+n*.01,r,ink,'silk',48)
        g.loop(s,r*.97,r*.97,.27,gilt,'gold',a=dir,b=side,k=48)
    cinque(g,p+n*2.23,n,rad*.74,count,cream,'b66c2d')
    for k in range(count*2):
        a=tau*k/(count*2)
        g.gem(p+n*2.21+rad*.739*(cos(a)*dir+sin(a)*side),.32,'b26335','silk',8,5)

def ladle(g,p,v,x,n,r):
    def shell(t,u):
        q=tau*u
        return p+(x*cos(q)+v*(1.1*sin(q)))*r*t+n*(t*t-.71)*r*.48
    g.grid(lambda t,u:shell(.001+.999*t,u),48,11,lambda t,u,p:tuple(.29+t*c for c in (.63,.39,.17)),'gold')
    g.line([shell(1,k/56) for k in range(56)],.43,gilt,'gold',9,loop=True)
    if role=='outang':
        b=p+n*.7
        g.rod(b-n,b+n,6.31,'f0ba98','silk',40)
        for k in range(9):
            t=tau*k/9
            q=b+3.93*(cos(t)*v+sin(t)*x)+n*1.1
            g.gem(q,(.77,.15,1.53),'7f3828','silk',14,6,axis=(q-b-n*1.1).normalized(),hint=(q-b).cross(n))
        g.gem(b+n*1.12,.67,'843c28','silk')
    if role=='mapo':
        for k in range(4):
            q=p+v*((k%2-.5)*6.3)+x*((k//2-.5)*6.3)+n*.85
            for size in (2.83,2.66):
                z=0 if size>2.8 else 2.6
                g.rod(q+n*(z-2.36),q+n*(z+.31),size*1.41,'f09135' if not z else 'ffe1a6','silk',4,hint=v)
            g.gem(q+n*3,.67,'9b291d','silk')
        for j in range(12):
            a=tau*j/12
            q=p+n*3+(cos(a)*v+sin(a)*x)*5.1
            g.rod(q,q+v*1.7,.36,'608339','silk',8)
    if role=='chaotang':
        g.rod(p-n*1.4,p+n*.91,r*.87,'f59442','silk',48)
        g.rod(p+n*.88,p+n*1.1,r*.84,'ffd47e','silk',48)
        for k in range(5):
            u=k*tau/5
            q=p+r*(cos(u)*x+sin(u)*v)*.57+n*1.22
            g.loop(q,.89,.78,.27,'387653','silk',a=x,b=v,k=14)
        g.gem(p+n*1.26,(r*.215,1.,r*.48),cream,'silk',22,12,axis=x,hint=v)
        g.gem(p+n*1.26-r*.48*x,(r*.25,.87,r*.195),cream,'silk',3,4,axis=x,hint=v)
        g.gem(p+n*2.2+r*.261*x,.454,dark,'silk')

def implement(g,p,v,bone,left,right):
    v=v.normalized()
    x=v.cross(Z).normalized()
    n=x.cross(v).normalized()
    if role=='mixian':
        for i in [-1,1]:
            a=p-v*16+x*1.7*i
            b=p+v*38+x*1.3*i
            g.rod(a,b,[.69,.49],'8d4d2a','silk')
            g.rod(a,a+v*7,.82,'c43827','silk')
            g.rod(a+v*6,a+v*7,.89,gilt,'gold')
        return
    lacquer(g,p-v*left,v*(left+right),1.36,bone)
    for j in range(4):
        k=-left+2.7+j*.69
        g.rod(p+v*k,p+v*(k+.31),1.48,accent,'silk')
    q=p+v*(right+7)
    if role in ['outang','chaotang','mapo','yuwan']:
        ladle(g,q,v,x,n,9.52 if role!='yuwan' else 6.57)
    elif role=='daoxiao':
        g.grid(lambda t,u:q+v*(12*t-9)+x*(u-.5)*(9+4*t)+n*(1.33*sin(pi*u)+.66*cos(t*pi)),18,16,lambda t,u,p:(.57+.39*t,.68+.28*t,.76+.23*t),'gold',closed=False)
        g.rod(q-v*12,q-v*7,1.74,gilt,'gold')
    elif role=='xiaolong':
        g.rod(q-n*1.7,q+n*1.6,9.27,'be7646','silk',48)
        for j in range(3):
            g.loop(q+n*(1.26*j-.86),9.21,9.21,.395,'efbe72','silk',a=v,b=x,k=42)
        g.gem(q+n*2.77,(6.76,6.76,3.21),cream,'silk',30,15,axis=n)
        for j in range(16):
            a=tau*j/16
            path=[q+n*(3.1+3.4*sin(k*pi/20))+(cos(a+k*.046)*v+sin(a+k*.046)*x)*(6.44-5.56*(k/10)**1.42) for k in range(11)]
            g.line(path,lambda f:.17+.42*sin(pi*f),'fff7e9','silk')
    elif role=='naidou':
        for d,r,ink in [(-1.51,10,'773d29'),(0.,9.53,'c48d50'),(1.6,8.19,'ffecc9')]:
            g.rod(q+n*(d-1.62),q+n*d,r,ink,'silk',4,hint=v)
        cinque(g,q+n*1.67,n,5.5,4,'fffde5',gilt)
    elif role=='yuebing':
        engraved(g,q,v,x,n,8.92,8)

def make():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.use_auto_save_temporary_files=False
    bpy.context.preferences.filepaths.save_version=0
    scene=bpy.context.scene
    scene.render.fps=24
    scene.frame_start,scene.frame_end=0,97
    scene.unit_settings.system='METRIC'
    if type_id=='c':
        import cast, motion, visage, coiffure, tailoring, limbs, loom
        c=cast.cast(base)
        technique.shape_c(c,role)
        c.scale=height
        loom.stature(height)
        c.main,c.dark,c.pale,c.accent,c.trim=cloth.split()
        c.hair,c.mid,c.end,c.sheen=hair.split()
        c.hx*=.971
        c.hz*=1.036
        c.waist*=1.034
        rig=motion.skeleton(c)
        g=loom.Loom()
        visage.face(g,c)
        coiffure.style(g,c)
        limbs.lower(g,c)
        tailoring.dress(g,c)
        limbs.upper(g,c)
        g.warp=None
        hairpin(g,c.head(V((10.69,5.9,154.9))))
        g.bone='staff'
        implement(g,c.hand,c.axis,'staff',16,23)
        grip=c.grip
        g.finish(rig,role)
        motion.perform(rig,c)
    elif type_id=='a':
        import loom, joints, visage, hair as hairmod, clothes, arms
        technique.shape_a(joints,arms,role)
        clothes.palette=arms.palette=lambda _: (primary,dark,gilt,cream,'483636',accent)
        loom.size=joints.size=lambda _:height
        hairmod.parcel=lambda *a,**kw:None
        if role=='yuwan': hairmod.leaf=lambda *a,**kw:None
        hairmod.wheat=lambda *a,**kw:None
        pick=loom.pick
        def hair_choice(name,*items):
            if items[0]==('68270b','b05a17','f3a53e','ffd674'): return (black,mid,tip,gloss)
            return pick(name,*items)
        hairmod.pick=hair_choice
        rig=joints.create(base)
        g=loom.Loom(base)
        visage.sculpt(g)
        hairmod.coiffure(g)
        clothes.outfit(g)
        arms.sleeves(g)
        g.transform=None
        hairpin(g,V((11.1,1.7 if role=='daoxiao' else 4.2,165.2)))
        g.bone='utensil'
        implement(g,joints.arm(base,-1)[-1],joints.shaft(base),'utensil',8,18.1 if role=='daoxiao' else 22.2)
        grip=-1
        g.finish(rig,role)
        joints.motion(rig,base)
    else:
        import atelier,rig as b_rig,portrait,hair as hairmod,wardrobe,props
        technique.shape_b(b_rig,wardrobe,role)
        g=atelier.Loom(base)
        g.scale=height
        g.main,g.dark,g.pale,g.glaze,g.trim=cloth.split()
        choose=g.choose
        def hair_choice(*items):
            if items[0]==('253c33','627f4d','bbcc87','fff4df'):return black,mid,gloss,tip
            return choose(*items)
        g.choose=hair_choice
        hairmod.pins=lambda g:None
        props.badge=lambda g:None
        rig=b_rig.build(g)
        portrait.face(g)
        hairmod.mane(g)
        first_dress=len(g.points)
        wardrobe.dress(g)
        if role=='chaotang':
            # 深靛色衣褶与长短两支筷子，面肤与发绺使用原本的独立材质。
            for poly,mat in zip(g.faces,g.surfaces):
                if mat!='silk': continue
                for vid in poly:
                    r,z,b,a=g.colors[vid]
                    if vid>=first_dress and r>.35 and r>z*1.03 and r>b*.89 and b>.23:
                        g.colors[vid]=(.136*r,.322*r,.481*r,1.)
        hairpin(g,V((10.8,4.92,155.41)))
        p,v,_=b_rig.shaft(g)
        g.bone='staff'
        implement(g,p,v,'staff',42,37)
        grip=1
        g.finish(rig,role)
        b_rig.animate(rig,g)
    technique.cooking(rig,role,type_id,grip,height)
    rig.name='Liuhuo_'+role
    OUT.mkdir(parents=True,exist_ok=True)
    print('FERRY',role,[(a.name,a.frame_range[:]) for a in bpy.data.actions],flush=True)
    file=OUT/(role+'.glb')
    opts=dict(filepath=str(file),export_format='GLB',export_yup=True,export_skins=True,
        export_materials='EXPORT',export_vertex_color='MATERIAL' if type_id=='a' else 'ACTIVE',
        export_animations=True,export_animation_mode='ACTIONS',export_force_sampling=True,
        export_frame_range=False,export_optimize_animation_size=True,export_leaf_bone=False,
        export_texcoords=True,export_cameras=False,export_lights=False,export_extras=False)
    assert 'FINISHED' in bpy.ops.export_scene.gltf(**opts)
    print('FERRY BUILT',role,file.stat().st_size,flush=True)
make()
