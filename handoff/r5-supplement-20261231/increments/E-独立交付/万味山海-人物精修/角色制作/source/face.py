"""Rig actual skinned eye surfaces, brows & smiles. All geometry in metres, +Z toward the player."""
from glb import *

A=('youtiao','hongshu','guokui','zongzi')
B=('lvdou','taohua','ciba','guihua')
C=('tangyuan','hetao','xueli','tuanzi','tangou')
D=('tanghulu_spring','tanghulu_winter')
ROSTER=A+B+C+D
# Each original portrait has its own eye aperture, iris tint, and expression amplitude.
PALETTE={
'youtiao':('ffc65c','9e4517',.87),'hongshu':('ffb443','b0321c',1.05),
'guokui':('efa054','6e3428',.73),'zongzi':('a5e8a6','276c66',1.04),
'lvdou':('ddeb74','416537',.82),'taohua':('fd929e','952758',.99),
'ciba':('ffbb4b','813917',.89),'guihua':('ffcd58','a95428',1.02),
'tangyuan':('cba994','42304b',.85),'hetao':('ff9362','862236',.84),
'xueli':('93e8e8','296684',.89),'tuanzi':('ffd561','9b5024',1.0),
'tangou':('ffe787','c05933',.94),'tanghulu_spring':('ff9d59','9d2535',1.),'tanghulu_winter':('ff9d59','9d2535',1.)}

def bell(x,width):return np.exp(-np.square(x/width))
def sat(x):return np.clip(x,0.,1.)

def new_rig(m):
    # Four eyelid translations span signed motion in the vertical/depth plane.
    # Each vertex uses the head plus at most two of these four joints.
    shifts={'LidDown':(0,-.070,0),'LidUp':(0,.070,0),'LidIn':(0,0,-.045),'LidOut':(0,0,.045),
            'GrinL':(.006,.011,0),'GrinR':(-.006,.011,0),'WarmBrow':(0,.005,.0006)}
    head=m.bones.index('head'); anchor=m.nodes[m.joints[head]]
    old=m.get(m.skin['inverseBindMatrices']); assert np.allclose(old[head].reshape(4,4)[:3,:3],np.eye(3),atol=1.e-5)
    ids={}
    for tag,delta in shifts.items():
        ids[tag]=len(m.joints); anchor.setdefault('children',[]).append(len(m.nodes)); m.joints.append(len(m.nodes));m.bones.append(tag)
        m.nodes.append({'name':tag,'translation':[0.,0.,0.]})
    m.put(m.skin['inverseBindMatrices'],np.vstack([old]+[old[head].reshape(1,16)]*len(shifts)))
    for clip in m.doc['animations']:
        duration=max(float(m.get(s['input']).max()) for s in clip['samplers']); idle=clip['name'].startswith('idle')
        phase=.91+(ROSTER.index(m.name if m.name not in D else D[0])*7%17)*.108
        if idle:
            shut=[(0,0),(phase-.123,0),(phase-.073,.23),(phase-.039,.78),(phase,1),(phase+.051,1),(phase+.101,.63),(phase+.16,.17),(phase+.22,0),(duration,0)]
            warm=[(0,0),(.66,.038),(1.27,.11),(1.85,.05),(2.6,0),(duration,0)]
            brow=[(0,0),(phase-.25,.07),(phase,-.12),(phase+.2,.21),(phase+.49,.06),(duration,0)]
        else:
            shut=[(0,0),(.18,0),(.225,.31),(.266,.91),(.292,1),(.342,1),(.386,.68),(.44,.16),(.49,0),(.76,.04),(.96,.085),(1.3,.025),(1.52,0),(duration,0)]
            warm=[(0,0),(.17,.07),(.32,.32),(.5,.74),(.76,1.),(1.31,.96),(1.65,.76),(duration*.89,.12),(duration,0)]
            brow=[(0,0),(.2,.12),(.38,.83),(.62,1),(.88,.57),(1.54,.45),(duration*.88,.09),(duration,0)]
        for tag,delta in shifts.items():
            curve=shut if tag.startswith('Lid') else (brow if tag=='WarmBrow' else warm)
            times,values=np.asarray(curve,dtype='f').T
            assert np.all(np.diff(times)>0)
            sampler={'input':m.add(times,'SCALAR',bounds=True),'output':m.add(values[:,None]*np.array(delta,'f'),'VEC3'),'interpolation':'LINEAR'}
            clip['channels'].append({'sampler':len(clip['samplers']),'target':{'node':m.joints[ids[tag]],'path':'translation'}});clip['samplers'].append(sampler)
    return ids

def replace_weights(a,q,head,bones,ws):
    total=np.sum(ws,axis=0); assert np.max(total)<1.00001 and np.min(total)>-1.e-6
    a['JOINTS_0'][q]=0;a['WEIGHTS_0'][q]=0.
    a['JOINTS_0'][q,0]=head;a['WEIGHTS_0'][q,0]=1.-total
    for i,(bi,weight) in enumerate(zip(bones,ws),1):
        a['JOINTS_0'][q,i]=bi;a['WEIGHTS_0'][q,i]=weight

def lids(a,q,ids,head,target_y,target_z):
    src=a['POSITION'][q];dy=target_y-src[:,1];dz=target_z-src[:,2]
    replace_weights(a,q,head,[np.where(dy<0,ids['LidDown'],ids['LidUp']),np.where(dz<0,ids['LidIn'],ids['LidOut'])],[np.abs(dy)/.070,np.abs(dz)/.045])

def expression(a,q,ids,head,amplitude,width):
    x=a['POSITION'][q,0]
    w=(.05+.34*sat(np.abs(x)/width)**1.65)*amplitude
    replace_weights(a,q,head,[np.where(x<0,ids['GrinR'],ids['GrinL'])],[w])

def edit_face(m):
    ids=new_rig(m);head=m.bones.index('head')
    idx=ROSTER.index(m.name);group=next(i for i,g in enumerate((A,B,C,D)) if m.name in g)
    light,mid,amplitude=PALETTE[m.name]
    skin=1;ink=next(i for i,p in enumerate(m.parts) if m.mats[p['material']]['name'].endswith(('PorcelainInk','Eye_Paint')));spark=ink+1
    a,f=m.attr(ink);v=a['POSITION'];comp=islands(f,len(v)); count=(319,372,462,207)[group]
    whites=[i for i,q in enumerate(comp) if len(q)==count and np.mean(v[q,1])>1.2 and np.mean(v[q,2])>.05 and .029<abs(np.mean(v[q,0]))<.057]
    assert len(whites)==2,(m.name,whites)
    eye_data=[]; transfer={ink:[],spark:[]}; aux={}; refs={}; used=set(); brow_count=0
    for h in whites:
        # Every generated eye has one geometric sclera, an iris, a pupil and one small lower reflection.
        white=comp[h]; iris=comp[h+1]; sign=int(np.sign(v[white,0].mean())); assert sign in (-1,1)
        cols=(29,31,33,23)[group];rows=len(white)//cols
        p=v[white].reshape(rows,cols,3); p=p[:,np.argsort(p[0,:,0])]
        assert np.all(np.diff(p[0,:,0])>0)
        xx=p[0,:,0]; low=p[0,:,1];high=p[-1,:,1]; assert np.all(high>low)
        border=low+.31*(high-low)
        plane=p[rows//2,:,2]-.0008-.0012*(1.-np.linspace(-1,1,cols)**2)
        # Keep the closed arc on the cheek even at a three-quarter angle.
        sx=(xx[0]+xx[-1])*.5;span=(xx[-1]-xx[0])*.5
        cx=(v[iris,0].max()+v[iris,0].min())*.5; rx=(v[iris,0].max()-v[iris,0].min())*.5
        rx*=1.13 if m.name in ('zongzi','guokui') else 1.035
        ctr=float(border[cols//2]+.205*(high[cols//2]-low[cols//2]))
        ry=rx*(1.13 if m.name in A else 1.16)
        refs[sign]=(sx,span,xx,low,high,border,plane,cx,ctr,rx,ry)
        for j in range(4):
            q=comp[h+j]; transfer[ink].append(q);used.add(h+j)
        # Preserve the original thickness and fine taper of upper/lower ink lines.
        for j in range(2):
            q=comp[h+4+j];used.add(h+4+j);upper=(j==0) if group in (1,3) else (j==1)
            r=(7,8,8,8)[group]; assert len(q)%r==0
            pp=v[q].reshape(-1,r,3); centers=pp.mean(1);x=centers[:,0]
            y=np.interp(x,xx,border); depth=np.interp(x,xx,plane)
            target_y=np.repeat(y,r)+(pp[:,:,1]-centers[:,1,None]).ravel()*(.86 if upper else .50)
            target_z=np.repeat(depth+(.00155 if upper else .00054),r)+(pp[:,:,2]-centers[:,2,None]).ravel()*.7
            lids(a,q,ids,head,target_y,target_z)
            if upper:
                tint=srgb(a['COLOR_0'][q,:3]);a['COLOR_0'][q,:3]=linear(tint*.88+np.array([.015,.014,.043]))
        lashes=(2,4,6,3)[group]
        for j in range(lashes):
            q=comp[h+6+j];used.add(h+6+j); pts=v[q];x=pts[:,0]
            anchor=pts[:min(len(q),6)].mean(0); anchor_x=anchor[0]+sign*.0018
            dy=np.interp(anchor_x,xx,border)-anchor[1]
            target_y=anchor[1]+dy+(pts[:,1]-anchor[1])*.69
            target_z=np.interp(x,xx,plane)+.0017+(pts[:,2]-np.interp(x,xx,p[-1,:,2]))*.45
            lids(a,q,ids,head,target_y,target_z)
        crease=comp[h+6+lashes];used.add(h+6+lashes)
        xp=v[crease,0]; yy=np.interp(xp,xx,border);st=v[crease,1]; dz=np.interp(xp,xx,plane)-.001
        lids(a,crease,ids,head,np.maximum(yy+.003,st-(st-yy)*.51),.47*v[crease,2]+.53*dz)
        brow=comp[h+7+lashes];used.add(h+7+lashes);brow_count+=1
        t=sat((abs(v[brow,0])-.012)/.071)
        replace_weights(a,brow,head,[ids['WarmBrow']],[(.25+.50*bell(t-.34,.42))*(1 if sign<0 else .77)])
    y0=float(np.mean([s[8] for s in refs.values()])); mouth_width=(.032,.026,.030,.023,.015,.020,.021,.018,.018,.020,.018,.019,.020,.020,.018)[idx]
    mouth_y=y0-(.0595 if m.name in A else .0615)
    def is_lip(pts):
        x,y,z=pts.mean(0);return abs(x)<.013 and z>.078 and abs(y-mouth_y)<.021 and np.ptp(pts[:,0])<.074
    for i,q in enumerate(comp):
        if i not in used and is_lip(v[q]):expression(a,q,ids,head,amplitude,mouth_width)
    sa,sf=m.attr(spark);sv=sa['POSITION']
    for q in islands(sf,len(sv)):
        x,y,z=sv[q].mean(0)
        if .017<abs(x)<.071 and abs(y-y0)<.0165 and z>.061:transfer[spark].append(q)
        elif is_lip(sv[q]):expression(sa,q,ids,head,amplitude,mouth_width)
    assert len(transfer[spark])==(6 if group==0 else 8),(m.name,len(transfer[spark]))
    ka,kf=m.attr(skin);kv=ka['POSITION'];kn=ka['NORMAL'];kc=ka['COLOR_0'];skin_pieces=islands(kf,len(kv))
    face=skin_pieces[0];assert len(face)>1300 and np.mean(kv[face,1])>1.2
    # The continuous head stays recognisable. Soften the rapid normal changes at the nose bridge and mouth.
    x,y,z=kv[face].T; nx=np.abs(x); along=sat((z-.028)/.046); lower=y0-.094
    width=max(abs(x.min()),x.max()); target=norm(np.column_stack([x/(width*1.2),(y-y0-.008)/.21,(z+.024)/.128]))
    factor=along*(.24+.38*bell(x,.029)*bell(y-y0+.031,.033)+.22*bell(y-y0+.081,.023)+.22*bell(nx-.047,.035)*bell(y-y0,.022))
    kn[face]=norm(kn[face]*(1.-factor[:,None])+target*factor[:,None]); paint=srgb(kc[face,:3]);
    blush=bell(nx-.057,.024)*bell(y-y0+.023,.014)*along
    warmth=bell(nx-.047,.035)*bell(y-y0-.014,.013)*along
    lips=bell(x,.020)*bell(y-mouth_y+.001,.0057)*along
    paint=paint*(1.-.17*blush[:,None])+.17*blush[:,None]*color('ff907c' if m.name in A else 'ff9893')
    paint=paint*(1.-.10*warmth[:,None])+.10*warmth[:,None]*color('ba6162')
    paint=paint*(1.-.24*lips[:,None])+.24*lips[:,None]*color('cb4b4b' if m.name!='guokui' else '9f4439')
    kc[face,:3]=linear(sat(paint))
    cheeks=bell(nx-.038,.021)*bell(y-mouth_y-.013,.022)*along
    ferrule=bell(y-mouth_y,.0105)*bell(nx-mouth_width,.016)*along
    weights=(.125*cheeks+.19*ferrule)*amplitude
    sel=weights>.0001
    replace_weights(ka,face[sel],head,[np.where(x[sel]<0,ids['GrinR'],ids['GrinL'])],[weights[sel]])
    for q in skin_pieces[1:]:
        pts=kv[q];x,y,z=pts.mean(0)
        if group==0 and len(q)==165 and abs(y-y0)<.017 and .02<abs(x)<.065 and z>.06:
            sx,span,xx,lo,hi,border,plane,*_=refs[int(np.sign(x))]
            by=np.interp(pts[:,0],xx,border);bz=np.interp(pts[:,0],xx,plane)
            py=pts[:,1].reshape(5,-1); t=np.repeat(np.linspace(0,1,5),py.shape[1])
            lids(ka,q,ids,head,by+(pts[:,1]-by)*t,bz*(1.-t)+pts[:,2]*t)
        elif is_lip(pts):expression(ka,q,ids,head,amplitude,mouth_width)
        elif 'neck' in [m.bones[bi] for bi in np.unique(ka['JOINTS_0'][q,0])]:
            # Harmonise the neck without painting away the shadow under the chin.
            w=.25*sat((pts[:,1]-(y0-.175))/.056)*sat((pts[:,2]+.04)/.07)
            avg=srgb(kc[face,:3])[(np.abs(kv[face,0])<.036)&(kv[face,1]<y0-.064)&(kv[face,2]>.059)].mean(0)
            kc[q,:3]=linear(srgb(kc[q,:3])*(1-w[:,None])+avg*w[:,None])
    for key,at in ka.items(): m.put(m.parts[skin]['attributes'][key],at)
    # Keep full fallback eye geometry in the GLB for non-Godot editors. The engine can shade one continuous
    # cornea with another UV set, independent of the animated aperture. This prevents highlights floating off.
    packed={key:[] for key in ('POSITION','NORMAL','COLOR_0','JOINTS_0','WEIGHTS_0','TEXCOORD_0','TEXCOORD_1')}; all_faces=[]; n=0
    empty=None
    for si in (ink,spark):
        part=m.parts[si];at,faces=m.attr(si);vs=at['POSITION'];move=np.zeros(len(vs),bool)
        uv=np.zeros((len(vs),2),'f');aux=np.zeros_like(uv)
        for q in transfer[si]:
            move[q]=True;pts=vs[q];x,y,z=pts.T;sx,span,xx,lo,hi,border,plane,cx,cy,rx,ry=refs[int(np.sign(x.mean()))]
            target_y=np.interp(x,xx,border);target_z=np.interp(x,xx,plane)-.00032
            # The line sits in front of the retracted cornea when fully closed.
            lids(at,q,ids,head,target_y,target_z)
            uv[q,0]=.5+.14*(x-cx)/rx;uv[q,1]=.5+.23*(y-cy)/ry
            aux[q,0]=.5+.23*(target_y-cy)/ry
            low=np.interp(x,xx,lo);high=np.interp(x,xx,hi)
            aux[q,1]=sat((y-low)/np.maximum(.0002,high-low))
        mask=move[faces[:,0]];assert np.all(move[faces]==mask[:,None])
        for key in packed:
            col=uv if key=='TEXCOORD_0' else (aux if key=='TEXCOORD_1' else at[key])
            if key=='COLOR_0':col=col[:,:3]
            packed[key].append(col[move])
        all_faces.append((np.cumsum(move)-1)[faces[mask]]+n);n+=int(move.sum())
        if not np.any(~move):empty=si
        else:
            for key,ai in part['attributes'].items():m.put(ai,at[key][~move])
            m.put(part['indices'],(np.cumsum(~move)-1)[faces[~mask]])
    idsout={}
    for key,arr in packed.items():
        data=np.vstack(arr);dt=5121 if key=='JOINTS_0' else 5126
        idsout[key]=m.add(data,'VEC'+str(data.shape[1]),dt,key=='POSITION',34962)
    eye={'attributes':idsout,'indices':m.add(np.vstack(all_faces).reshape(-1,1),'SCALAR',5123,target=34963),'material':len(m.mats)}
    m.mats.append({'name':'Iris_'+light+'_'+mid,'doubleSided':True,'pbrMetallicRoughness':{'metallicFactor':0,'roughnessFactor':.82}})
    if empty is None:m.parts.append(eye)
    else:m.parts[empty]=eye
    return y0
