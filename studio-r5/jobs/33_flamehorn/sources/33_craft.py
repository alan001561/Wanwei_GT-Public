"""绯角石庭造物工坊。以米为单位在游戏坐标中造型，写入可编辑 Blender 网格。"""
import bpy, math, os, sys, json, struct, random
from pathlib import Path
from math import sin, cos, pi, tau, sqrt, exp, atan2, radians
from mathutils import Vector, Euler
from collections import Counter
BASE = Path(__file__).resolve().parent.parent
OUT = BASE/'project'/'districts'/'glass_deep'/'33_flamehorn'
OUT.mkdir(parents=True,exist_ok=True)
V = Vector
rng = random.Random(33017)
# 0 布，1 木，2 金，3 陶，4 石，5 毛，6 眼，7 灯，8 热纹，9 叶，10 绳，11 炭，12 琉璃，13 甲，14 水，15 食物
swatches = {
 'ink':('291c2e',0),'coal':('382d3a',11),'soot':('483140',4),'clay':('873e36',3),
 'iron':('384354',2),'edge':('b7d9db',2),'steel':('64849b',2),'copper':('a45a36',2),
 'brass':('dd9149',2),'gold':('ffce72',2),'umber':('4f2632',1),'oak':('844236',1),
 'pine':('ac6041',1),'grain':('d39859',1),'rope':('d5a068',10),'braid':('8c4741',10),
 'cord':('c93339',10),'lake':('28606b',3),'jade':('4fa7a1',3),'foam':('b8e7c8',3),
 'celadon':('75c8b5',3),'milk':('fff0c8',3),'vermilion':('c34236',3),'lip':('fb8552',3),
 'velvet':('972c3b',0),'silk':('db5342',0),'mist':('efcf94',0),'indigo':('304765',0),
 'ribbon':('327d89',0),'navy':('283c53',3),'fern':('348484',9),'mint':('78c9a1',9),
 'tip':('b9e086',9),'petal':('fc7962',9),'saffron':('ffc25e',9),'bark':('623d3a',1),
 'granite':('574052',4),'ash':('9c7672',4),'sand':('bd8165',4),'oxide':('89473f',4),
 'slate':('484758',4),'band':('aa543e',4),'ridge':('713441',4),'schist':('303648',4),
 'eye':('21152b',6),'iris':('8b4533',6),'glint':('fffdef',7),'honey':('ffb84c',7),
 'flame':('ff7130',7),'core':('fff29a',7),'blossom':('ff6b37',8),'magma':('ffca59',8),
 'ice':('80ebde',7),'glass':('36a2ae',12),'shell':('9b3640',13),'garnet':('63273a',13),
 'horn':('c94a36',13),'peach':('f3834f',13),'hoof':('51313a',13),'ivory':('ffdd9d',13),
 'wool':('ffe3b3',5),'cream':('fff3cf',5),'butter':('f7bd72',5),'caramel':('d78144',5),
 'teak':('a95235',5),'rust':('c64831',5),'biscuit':('ffe1a0',15),'brown':('b9743d',15),
 'moss':('497e78',5),'turquoise':('4da7a5',5),'duck':('295567',5),'sky':('9fe1c5',5),
 'rose':('f28a73',5),'nose':('673642',6),'water':('56a1a2',14),'spray':('b3eee0',14),
 'pulp':('ffeed1',15),'pepper':('eb3930',15),'sesame':('704135',15),'leaf':('628644',15)
}
def rgb(key): return [int(swatches[key][0][k:k+2],16)/255 for k in (0,2,4)]
def linear(x): return x/12.92 if x<.04045 else ((x+.055)/1.055)**2.4
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
sc.unit_settings.system='METRIC'
sc.unit_settings.scale_length=1
bpy.context.preferences.filepaths.save_version=0
materials={}
for k,(hexcode,kind) in swatches.items():
    m=bpy.data.materials.new('33_'+k)
    col=[linear(x) for x in rgb(k)]+[1]
    m.diffuse_color=col
    m.roughness={2:.31,3:.25,6:.16,12:.17,13:.46}.get(kind,.81)
    m.metallic=.65 if kind==2 else 0
    m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value=col
    p.inputs['Roughness'].default_value=m.roughness
    p.inputs['Metallic'].default_value=m.metallic
    if kind in [7,8]:
        p.inputs['Emission Color'].default_value=col
        p.inputs['Emission Strength'].default_value=1.2
    m['33_kind']=kind
    materials[k]=m
catalog=[]
sets={}
class Piece:
    def __init__(self,name,group='器作',pivot=(0,0,0)):
        self.name=name; self.pivot=V(pivot); self.group=group
        self.verts=[]; self.uv=[]; self.inks=[]; self.faces=[]; self.smooth=[]
    def add(self,points,uvs,faces,c,smooth=True):
        s=len(self.verts)
        self.verts.extend(points); self.uv.extend(uvs); self.inks.extend([c]*len(points))
        self.faces.extend(tuple(s+i for i in f) for f in faces); self.smooth.extend([smooth]*len(faces))
    def finish(self):
        mesh=bpy.data.meshes.new('33_'+self.name)
        pos=[V(v)-self.pivot for v in self.verts]
        mesh.from_pydata([(x,-z,y) for x,y,z in pos],[],self.faces)
        if mesh.validate(verbose=False):raise ValueError(self.name+' 有不合法的面')
        keys=list(dict.fromkeys(self.inks))
        for k in keys:mesh.materials.append(materials[k])
        uv=mesh.uv_layers.new(name='33_工艺纹'); uvs=uv.data
        for p,sm in zip(mesh.polygons,self.smooth):
            p.material_index=keys.index(self.inks[p.vertices[0]]); p.use_smooth=sm
            for j in p.loop_indices:uvs[j].uv=self.uv[mesh.loops[j].vertex_index]
        mesh.update()
        obj=bpy.data.objects.new('33_'+self.name,mesh)
        if self.group not in sets:
            sub=bpy.data.collections.new('33_'+self.group);sc.collection.children.link(sub);sets[self.group]=sub
        sets[self.group].objects.link(obj)
        obj['33_origin']=tuple(self.pivot); obj['33_key']=self.name
        catalog.append(obj)

def begin(name,group='器作',pivot=(0,0,0)):
    global P
    P=Piece(name,group,pivot)

def rings(rows,c,closed=False,caps=True,smooth=True,reverse=False):
    h=len(rows); n=len(rows[0]); pts=[V(a) for row in rows for a in row]
    uv=[(i/n,j/(h if closed else h-1)) for j in range(h) for i in range(n)]
    f=[]
    for j in range(h if closed else h-1):
        a=j*n; b=(j+1)%h*n
        for i in range(n):
            r=(i+1)%n
            f.append((a+i,b+i,b+r,a+r))
    if not closed and caps:
        f.extend([tuple(range(n)),tuple(range(h*n-1,(h-1)*n-1,-1))])
    if reverse:f=[tuple(reversed(t)) for t in f]
    P.add(pts,uv,f,c,smooth)

def tr(p,rot=None,center=(0,0,0)):
    return (Euler(rot).to_matrix()@V(p) if rot else V(p)) + V(center)

def signed_pow(a,s):return math.copysign(abs(a)**s,a)
def revolve(profile,c,center=(0,0,0),n=20,rot=None,power=1,closed=False,delta=None,smooth=True):
    rows=[]
    for j,k in enumerate(profile):
        y,rx=k[:2]; rz=k[2] if len(k)>2 else rx
        row=[]
        for i in range(n):
            a=tau*i/n
            p=V((rx*signed_pow(cos(a),power),y,rz*signed_pow(sin(a),power)))
            if delta:p=delta(p,a,j)
            row.append(tr(p,rot,center))
        rows.append(row)
    rings(rows,c,closed=closed,smooth=smooth)

def puff(center,r,c,rot=None,n=12,m=7,power=1,delta=None):
    prof=[]
    for j in range(m+1):
        a=(j/m-.5)*(pi-.045)
        prof.append((r[1]*signed_pow(sin(a),power),r[0]*cos(a)**power,r[2]*cos(a)**power))
    revolve(prof,c,center,n,rot,power,delta=delta)

def sweep(path,radii,c,n=8,flat=1,axis=None,closed=False,smooth=True,spiral=0):
    path=list(map(V,path));rows=[]
    if isinstance(radii,(int,float)):radii=[radii]*len(path)
    for i,p in enumerate(path):
        t=(path[(i+1)%len(path) if closed else min(i+1,len(path)-1)]-path[i-1 if closed else max(0,i-1)]).normalized()
        if i==0: e=V(axis) if axis else V((1,0,0) if abs(t.x)<.88 else (0,0,1))
        if abs(t.dot(e))>.999:e=t.orthogonal().normalized()
        e=(e-t.dot(e)*t).normalized(); b=e.cross(t)
        rows.append([p+radii[i]*(e*cos(tau*k/n+spiral*i)+b*sin(tau*k/n+spiral*i)*flat) for k in range(n)])
    rings(rows,c,closed=closed,smooth=smooth)

def hoop(center,rx,rz,r,c,rot=None,n=18,m=6):
    sweep([tr((rx*cos(i*tau/n),0,rz*sin(i*tau/n)),rot,center) for i in range(n)],r,c,m,closed=True,axis=(0,1,0) if not rot else tr((0,1,0),rot))

def beam(a,b,wx,wz,c,bevel=.07,rot=0):
    a=V(a);b=V(b);t=(b-a).normalized()
    e=t.cross(V((0,1,0)) if abs(t.y)<.94 else V((0,0,1))).normalized();d=e.cross(t)
    v=e*cos(rot)+d*sin(rot);w=v.cross(t)
    r=1-bevel
    line=[(1,r),(r,1),(-r,1),(-1,r),(-1,-r),(-r,-1),(r,-1),(1,-r)]
    rings([[p+(v*x*wx+w*z*wz)*.5 for x,z in line] for p in [a,b]],c,smooth=False)

def bloom(center,r,colors=('silk','gold'),rot=(pi/2,0,0),count=5):
    for i in range(count):
        a=i*tau/count;d=V((cos(a),0,sin(a)))
        sweep([tr(d*r*t,rot,center) for t in (.05,.62,.88,1)],[r*.12,r*.36,r*.26,r*.07],colors[0],6,.38,tr((-sin(a),0,cos(a)),rot))
    puff(center,(r*.26,)*3,colors[1],n=7,m=4)

def band(a,b,r,c,n=12):sweep([a,b],r,c,n)

def finish():P.finish()
# 每只食兽的零点都是足底。头、耳、蹄、尾、壳分别以真实关节为轴。
def critter(kind,coat,cheek,tuft,stocking):
    group={'ram':'守炉兽','tapir':'麦穗貘','fox':'椒尾狸','bird':'露团雀'}[kind]
    def part(k,p=(0,0,0)):begin(kind+'_'+k,group,p)
    ram=kind=='ram'; fox=kind=='fox'; bird=kind=='bird'; tapir=kind=='tapir'
    def fleece(v,a,j):
        scale=1+.019*cos(a*7+.53*j)+.014*cos(a*5-1.2*j)
        return (v.x*scale,v.y*scale,v.z*scale)
    part('body')
    if bird:
        puff((0,.62,-.04),(.55,.55,.61),coat,n=20,m=11,power=.91)
        puff((0,.54,.22),(.47,.43,.42),cheek,n=16,m=9)
        for s in [-1,1]:
            for j in range(4):
                sweep([(s*.43,.8,.14-j*.07),(s*.51,.72-.06*j,.01-j*.09),(s*.53,.49-j*.04,-.16-.09*j),(s*.49,.39-.04*j,-.24-.09*j)],[.06,.17,.103,.014],['duck','turquoise','sky','duck'][j],8,.43,(0,0,1))
        for j in [-1,0,1]:puff((j*.12,.44-abs(j)*.04,.633-abs(j)*.015),(.032,.066,.012),'butter',(0,0,j*.27),8,5)
    else:
        puff((0,.81,-.1),(.70 if ram else .57,.66 if ram else .54,.96 if ram else .81),coat,n=24,m=13,power=.85,delta=fleece)
        puff((0,.63,.05),(.534,.36,.67),cheek,n=13,m=8)
        for s in [-1,1]:
            for j in range(4 if ram else 3):
                z=.26-j*.265
                if ram:puff((s*(.55+.04*cos(j)),.79,z),(.229,.28,.23),'wool',(.2,0,s*.14),10,6)
                if tapir:puff((s*.546,.73+.14*sin(j),z),(.042,.145,.116),'cream',(.22,0,.08*s),10,6)
                if fox:sweep([(s*.44,.97,z),(s*.558,.77,z-.06),(s*.52,.64,z-.126)],[.033,.055,.012],'rust',6)
        if tapir:
            for j in range(6):sweep([(0,1.22,.26-.15*j),(0,1.397,.21-.15*j),(.05,1.47,.09-.15*j)],[.114,.094,.013],'caramel',7,.62)
    finish()
    part('head',(0,.88,.46))
    if bird:
        puff((0,1.04,.28),(.472,.402,.454),coat,n=19,m=11)
        puff((0,.944,.444),(.44,.28,.313),cheek,n=16,m=8)
        for j in range(3):sweep([(0,1.32,.25),((j-1)*.116,1.54,.2),((j-1)*.208,1.62-.06*abs(j-1),.068)],[.09,.073,.011],['mint','saffron','mint'][j],8,.54)
        sweep([(0,.985,.67),(0,1.00,.815),(0,.974,.96)],[.125,.119,.016],'gold',9,.50)
        puff((0,.927,.782),(.104,.046,.123),'peach')
    else:
        puff((0,1.02,.655),(.62 if ram else .545,.566 if ram else .491,.536 if ram else .494),tuft,n=21,m=11,power=.91)
        puff((0,.88,.9),(.54 if ram else .481,.366,.343),cheek,n=18,m=9)
        if tapir:
            sweep([(0,.946,1.144),(0,.875,1.28),(0,.67,1.356),(.028,.58,1.466),(.06,.599,1.516)],[.218,.161,.126,.11,.122],'butter',13)
            for s in [-1,1]:puff((.056+s*.043,.61,1.577),(.029,.027,.014),'nose',n=8,m=5)
            for j in range(4):
                for s in [-1,1]:puff((s*(.064+j*.034),1.506+j*.089-.024*abs(j-2),.672),(.078,.144,.058),'saffron',(0,0,-s*.62),9,6)
        else:
            puff((0,.858,1.135),(.282,.188,.211),'cream',n=16,m=8)
            puff((0,.93,1.328),(.115,.066,.044),'nose',n=12,m=6,power=.8)
            for s in [-1,1]:sweep([(0,.879,1.336),(s*.03,.838,1.352),(s*.09,.816,1.338),(s*.147,.84,1.309)],[.011,.014,.013,.008],'nose',6)
        for j in range(-2,3):
            p=(j*.138,1.415-abs(j)*.029,.892-abs(j)*.018)
            puff(p,(.154,.165,.178),['wool','cream','wool','wool','cream'][j+2] if ram else tuft,(.16,.04,j*.14),10,6)
        if fox:
            for j in [-1,0,1]:sweep([(j*.105,1.42,.99),(j*.077,1.53,.72),(j*.068,1.60,.58)],[.024,.045,.005],'rust',6)
            for s in [-1,1]:
                for j in range(3):sweep([(s*.36,1-j*.07,.838),(s*.585,.984-j*.086,.848),(s*.749,.994-j*.108,.762)],[.134,.097,.006],'cream',7,.83)
    for s in [-1,1]:
        x=.283 if bird else (.327 if ram else .291);z=.657 if bird else (1.155 if ram else 1.145);y=1.072
        puff((s*x,.929,z-.015),(.104,.05,.03),'rose',(0,s*.39,0),10,5)
        if not bird:puff((s*(x-.046),1.216,z-.054),(.098,.032,.024),'cream',(.2,s*.32,s*.199),10,5)
    if ram:
        for s in [-1,1]:
            hp=[];rad=[]
            for j in range(15):
                u=j/14; a=-1.9+u*5.45
                r=.452-.255*u
                hp.append((s*(.767+r*cos(a)),1.399+r*sin(a),.535+u*.39));rad.append(.188-.16*u+.026*sin(pi*u))
            sweep(hp,rad,'horn',13)
            for j in [2,4,6,8,10,12]:
                t=(V(hp[j+1])-V(hp[j-1])).normalized(); q=V(hp[j]);r=rad[j]
                sweep([q+t*d for d in [-.034,0,.036]],[r,r+.023,r],('garnet' if j in (2,6) else 'gold'),11)
            sweep(hp[-3:],[rad[-3]*1.05,rad[-2]*1.08,.018],'ivory',11)
        bloom((0,1.412,1.071),.133,('vermilion','gold'))
    if not bird:
        hoop((0,.755,.546),.534,.53,.063,'cord',n=25)
        puff((0,.536,1.041),(.125,.12,.088),'brass')
        sweep([(-.055,.526,1.121),(0,.51,1.13),(.055,.526,1.121)],.012,'ink')
        hoop((0,.66,1.075),.061,.056,.014,'gold',(pi/2,0,0),10,5)
    finish()
    for closed in [False,True]:
        part('doze' if closed else 'eyes',(0,.88,.46))
        for s in [-1,1]:
            if closed:
                sweep([(s*(x+d),y-.022+.035*(d/.088)**2,z+.042-sin(.5*d)*.73) for d in [-.088,-.045,0,.045,.088]],[.007,.016,.019,.016,.007],'eye',6)
            else:
                puff((s*x,y,z),(.085,.116,.053),'eye',(0,s*.336,0),11,7)
                puff((s*x,y-.041,z+.036),(.061,.056,.026),'iris',(0,s*.31,0),9,5)
                puff((s*x-.018,y+.038,z+.047),(.026,.032,.013),'glint',n=8,m=5)
                puff((s*x+.028,y+.002,z+.055),(.011,.011,.008),'milk',n=6,m=4)
        finish()
    if not bird:
        for s in [-1,1]:
            pivot=(s*.41,1.203,.665);part('ear_'+('l' if s<0 else 'r'),pivot)
            ear=[pivot,(s*.585,1.451,.602),(s*.643,1.739,.54),(s*.665,1.807,.522)] if fox else [pivot,(s*.596,1.21,.686),(s*.773,1.16,.665),(s*.882,1.092,.622)]
            if ram:ear=[(a,b-.13,c+.22) for a,b,c in ear]
            sweep(ear,[.095,.184,.115,.02],tuft,10,.48,(1,0,0) if fox else (0,1,0))
            sweep([(a,b,c+.058) for a,b,c in ear],[.04,.129,.064,.008],'rose',8,.33,(1,0,0) if fox else (0,1,0))
            finish()
    part('tail',(0,.8,-.624))
    if fox:
        sweep([(0,.83,-.59),(.084,.745,-.974),(.19,.899,-1.361),(.224,1.181,-1.476),(.208,1.493,-1.382),(.19,1.695,-1.213)],[.14,.223,.365,.37,.256,.02],'rust',13)
        for j in range(5):
            a=j*tau/5
            sweep([(.22+.22*cos(a),1.274,-1.422+.2*sin(a)),(.201+.163*cos(a),1.549,-1.38+.135*sin(a)),(.143+.025*cos(a),1.823,-1.185+.034*sin(a))],[.133,.174,.015],'cream',8)
    elif bird:
        for j in [-1,0,1]:sweep([(0,.57,-.468),(j*.122,.673,-.686),(j*.215,.879,-.897),(j*.213,.998,-.978)],[.051,.133,.104,.014],['duck','turquoise','duck'][j+1],8,.42)
    else:puff((0,.868,-1.025 if ram else -.914),(.18,.165,.177),'cream' if ram else 'caramel')
    finish()
    for s in [-1,1]:
        for j in ([1] if bird else [-1,1]):
            x=s*(.19 if bird else .35);z=0 if bird else j*.486-.078
            part('foot_'+('l' if s<0 else 'r')+('f' if j==1 else 'b'),(x,.386 if bird else .56,z))
            if bird:
                sweep([(x,.327,z),(x,.101,z),(x,.065,z+.09)],[.055,.048,.07],'peach')
                for k in [-1,0,1]:sweep([(x,.066,z),(x+k*.052,.05,z+.103),(x+k*.093,.03,z+.219)],[.042,.05,.024],'gold',8,.72)
            else:
                revolve([(.112,.132),(.261,.145),(.44,.187),(.587,.182),(.681,.106)],stocking,(x,0,z),12)
                puff((x,.118,z+.035),(.164,.118,.187),'hoof' if ram or tapir else 'teak',n=11,m=6,power=.65)
                hoop((x,.23,z),.136,.136,.014,'gold' if ram else 'caramel',n=10,m=5)
                if not ram:
                    for l in [-1,1]:puff((x+l*.06,.087,z+.185),(.032,.026,.033),'ivory',n=7,m=4)
            finish()
    if ram:
        for j in range(3):
            z=.20-j*.397; part('plate_'+str(j),(0,1.082,z))
            top=[]
            for k in range(13):
                a=-1.32+2.64*k/12
                top.append((.765*sin(a),.886+(.681+.057*(2-j))*cos(a),z+.021*cos(a*4)))
            sweep(top,[.118+.153*sin(i*pi/12) for i in range(13)],'shell' if j!=1 else 'garnet',9,.55,(0,0,1))
            sweep([(x*1.082,y+.147*(1-abs(x)),z+.014) for x,y,z in top],.039,'magma',7)
            for s in [-1,1]:
                puff((s*.746,1.039,z),(.134,.187,.164),'horn',n=9,m=6,power=.74)
                puff((s*.856,1.052,z),(.05,.101,.091),'blossom',n=9,m=5)
            finish()
        part('signal',(0,.88,.46))
        for s in [-1,1]:
            sweep([(s*.427,1.006,1.094),(s*.502,1.085,1.045),(s*.527,1.17,1.002),(s*.417,1.25,1.023)],[.013,.03,.029,.012],'magma',8)
            for j in [3,7,11]:
                u=j/14;a=-1.9+u*5.45;r=.452-.255*u
                puff((s*(.767+r*cos(a)),1.399+r*sin(a),.535+u*.39+.184-.144*u),(.045,.069,.037),'blossom',(0,0,s*a),8,5)
        finish()
critter('ram','wool','cream','butter','caramel')
critter('tapir','caramel','wool','butter','teak')
critter('fox','caramel','cream','caramel','wool')
critter('bird','turquoise','cream','turquoise','gold')

# 炉器上反复出现的五瓣花、折耳和绳结是同一作坊的落款。
def censer():
    begin('censer')
    for j in range(3):
        a=tau*j/3+.33
        sweep([(.34*cos(a),0,.34*sin(a)),(.34*cos(a),.043,.34*sin(a)),(.293*cos(a),.093,.293*sin(a)),(.281*cos(a),.255,.281*sin(a))],[.082,.084,.063,.086],'brass',10)
    revolve([(.138,.186),(.168,.267),(.248,.369),(.34,.458),(.489,.43),(.572,.362),(.648,.367),(.655,.309),(.57,.298),(.35,.346),(.255,.213)],'lake',n=32,closed=True)
    for y,r,col in [(.18,.272,'gold'),(.317,.446,'brass'),(.501,.424,'brass'),(.62,.367,'gold')]:hoop((0,y,0),r,r,.02,col,n=30)
    for j in range(12):
        a=tau*j/12
        p=(.441*cos(a),.41,.441*sin(a))
        puff(p,(.046,.063,.034),'celadon' if j%2 else 'brass',(0,pi/2-a,.744),8,4,power=.74)
    for s in [-1,1]:
        sweep([(s*.365,.514,0),(s*.497,.525,0),(s*.601,.658,0),(s*.581,.76,0),(s*.484,.756,0),(s*.433,.666,0),(s*.466,.62,0)],[.061,.048,.04,.046,.037,.031,.018],'brass',10)
    bloom((0,.412,.48),.103,('ivory','blossom'))
    puff((0,.43,0),(.314,.109,.31),'coal',n=18,m=7)
    finish()
    begin('cover')
    revolve([(.653,.352),(.681,.393),(.735,.34),(.81,.226),(.82,.226),(.849,.087),(.848,.043),(.791,.048),(.753,.189),(.683,.301)],'copper',n=29,closed=True)
    hoop((0,.695,0),.382,.382,.019,'gold',n=28)
    for j in range(12):
        a=tau*j/12
        puff((.272*cos(a),.779,.272*sin(a)),(.018,.063,.048),'coal',(0,pi/2-a,0),7,5,power=.77)
    hoop((0,.922,0),.105,.105,.032,'brass',(pi/2,0,0),16)
    finish()
censer()
# 子工坊使用同一调色板与度量。母件和运行网格从同一份编辑数据导出。
for sub in ['33_objects.py','33_masonry.py','33_finish.py']:
    tool=BASE/'sources'/sub
    if tool.exists():exec(compile(tool.read_text(encoding='utf8'),str(tool),'exec'),globals())

