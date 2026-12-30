"""Refit the skinned wardrobe. No DCC or Python extensions beyond numpy needed.
The source and edited pieces have the same armature, material order and clips.
Cut edges are matched in bind space before rolled linings are generated.
"""
from localmodel import *
from collections import Counter
PI=np.pi

def sat(x): return np.clip(x,0.,1.)
def smooth(x):
    q=sat(x);return q*q*(3.-2.*q)
def bell(x,w):return np.exp(-(x/w)**2)
def avg(a,b,t):return a+(b-a)*t
def pigment(rgb):return np.array([int(rgb[i:i+2],16) for i in (0,2,4)])/255.
def ri(x):return np.rint(x*1000000.).astype(np.int32)

def blend_weights(a,u,v):
    w=a['WEIGHTS_0'];j=a['JOINTS_0'];joint=np.hstack((j[u],j[v]));values=np.hstack((w[u],w[v]))*.5
    for k in range(7):
        equal=joint[:,k,None]==joint[:,k+1:];values[:,k]+=(values[:,k+1:]*equal).sum(1);values[:,k+1:][equal]=0.
    ii=np.argsort(-values,axis=1,kind='stable')[:,:4];weights=np.take_along_axis(values,ii,axis=1);weights/=weights.sum(1)[:,None]
    return np.take_along_axis(joint,ii,axis=1),weights

def join(a,b):return {k:np.concatenate((h,b[k])).astype(h.dtype,copy=False) for k,h in a.items()}
def subset(a,q):return {k:x[q].copy() for k,x in a.items()}

def compact(a,f):
    keep=np.zeros(len(a['POSITION']),bool);keep[f]=True
    return subset(a,keep),(np.cumsum(keep,dtype='i')-1)[f]

def edges(f):return np.concatenate((f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]))

def refine(a,f,cut,max_edges):
    # Split only long edges. Triangles touching the chosen edge on either side use the same new vertex.
    # A limited tangent-plane correction softens the faceting without shrinking seam or cuff loops.
    p,n=a['POSITION'],a['NORMAL'];sf=f[cut];M=len(sf)
    if not M:return a,f,0
    ed,rev=np.unique(np.sort(edges(sf),axis=1),axis=0,return_inverse=True)
    rev=rev.reshape(3,M).T
    i,j=ed.T;seg=p[j]-p[i];length=np.linalg.norm(seg,axis=1)
    target=.023 if M>13000 else .019
    flag=length>max(target,np.partition(length,max(0,len(length)-max_edges))[max(0,len(length)-max_edges)]-1.e-7)
    if not np.any(flag): return a,f,0
    u,v=ed[flag].T;midval=(p[u]+p[v])*.5;dx=p[v]-p[u]
    adjust=(np.sum(dx*n[v],axis=1)[:,None]*n[v]-np.sum(dx*n[u],axis=1)[:,None]*n[u])*.113
    adjust*=np.minimum(.00145/np.maximum(np.linalg.norm(adjust,axis=1),1.e-8),1.)[:,None]
    normal=norm(n[u]+n[v]);safe=(np.sum(n[u]*n[v],axis=1)>.22)[:,None]
    append={k:(x[u]+x[v])*.5 for k,x in a.items()};append['POSITION']=midval+adjust*safe;append['NORMAL']=np.where(safe,normal,n[u])
    append['JOINTS_0'],append['WEIGHTS_0']=blend_weights(a,u,v)
    base=len(p);a=join(a,append)
    ids=np.where(flag,base+np.cumsum(flag)-1,-1)[rev];code=(ids>=0).astype('i')@np.array([1,2,4]);out=[f[~cut],sf[code==0]]
    for s in range(3):
        r=code==(1<<s)
        if np.any(r):
            x,y,z=np.roll(sf[r],-s,axis=1).T;h=ids[r,s]
            out.extend((np.stack([x,h,z],1),np.stack([h,y,z],1)))
        r=code==(7-(1<<((s+2)%3)))
        if np.any(r):
            x,y,z=np.roll(sf[r],-s,axis=1).T;l,h,_=np.roll(ids[r],-s,axis=1).T
            short=np.sum((a['POSITION'][l]-p[z])**2,1)<np.sum((a['POSITION'][h]-p[x])**2,1)
            out.extend((np.stack([l,y,h],1),np.stack([x,l,np.where(short,z,h)],1),np.stack([np.where(short,l,x),h,z],1)))
    r=code==7;x,y,z=sf[r].T;l,h,b=ids[r].T
    out.extend((np.stack([x,l,b],1),np.stack([l,y,h],1),np.stack([b,h,z],1),np.stack([l,h,b],1)))
    f=np.vstack(out).astype('i');return a,f,len(u)

def rolled(a,f,eligible):
    # Reconnect the duplicated parametric seam by coordinate for boundary discovery only. Keep its separate UVs.
    if not eligible.any():return a,f,0
    p=a['POSITION'];n=a['NORMAL']; q=np.where(eligible)[0];g=f[eligible[f[:,0]]];e=edges(g)
    if len(e)==0:return a,f,0
    _,weld=np.unique(ri(p[q]),axis=0,return_inverse=True);lab=np.zeros(len(p),'i');lab[q]=weld.flatten()
    key=np.sort(lab[e],axis=1);_,idx,counts=np.unique(key,axis=0,return_index=True,return_counts=True)
    rim=e[idx[counts==1]];x,y=rim.T;seg=p[y]-p[x];w=np.linalg.norm(seg,axis=1)
    # Avoid cap diagonals, tiny hardwear and invisible collar seams at the waist.
    valid=(w>.00008)&(w<.078)&(p[x,1]>.04)
    rim=rim[valid];x,y=rim.T
    if not len(rim):return a,f,0
    boundary,inv=np.unique(rim,return_inverse=True);l,h=inv.reshape(-1,2).T
    tangent=norm(p[y]-p[x]);direction=norm(np.cross(tangent,n[x]+n[y]));miter=np.zeros_like(p)
    for co in (x,y): np.add.at(miter,co,direction)
    accum=np.zeros_like(miter);np.add.at(accum,lab[boundary],miter[boundary]);side=norm(accum[lab[boundary]])
    original=subset(a,boundary);N=n[boundary];P=p[boundary];T=.0026+.0012*sat((1.0-P[:,1,None])/.5)
    h0=original['COLOR_0'][:,:3];src=srgb(h0);rim_light=np.array([.999,.863,.592]);dyes=[avg(src,rim_light,.112),src*np.array([.92,.86,.86]),src*np.array([.74,.70,.74])]
    patches=[];surf=[];start=len(p);prev=boundary
    for k,(out,deep) in enumerate(((.42,.28),(.26,.98),(-1.85,1.23))):
        duplicate={key:val.copy() for key,val in original.items()}
        duplicate['POSITION']=P+T*(side*out-N*deep);duplicate['NORMAL']=norm([side+.49*N,side-.5*N,.12*side-N][k])
        duplicate['COLOR_0'][:,:3]=linear(sat(dyes[k]));duplicate['COLOR_0'][:,3]=1.
        uv=duplicate.get('TEXCOORD_1',duplicate['TEXCOORD_0']);uv[:,1]+=(k+1)*.009
        following=start+np.arange(len(boundary));surf.extend((np.stack((prev[h],prev[l],following[l]),1),np.stack((prev[h],following[l],following[h]),1)))
        prev=following;start+=len(boundary);patches.append(duplicate)
    b={key:np.concatenate([q[key] for q in patches]) for key in a}
    return join(a,b),np.vstack([f]+surf).astype('i'),len(rim)

def write_part(m,si,a,f):
    surf=m.parts[si];tr=a['POSITION'][f];cross=np.cross(tr[:,1]-tr[:,0],tr[:,2]-tr[:,0]);good=np.sum(cross**2,axis=1)>2e-21
    a,f=compact(a,f[good]);n=a['NORMAL'];weak=np.linalg.norm(n,axis=1)<.01
    if np.any(weak):n[weak]=[0.,1.,0.]
    a['NORMAL']=norm(n);assert np.isfinite(a['POSITION']).all() and np.allclose(a['WEIGHTS_0'].sum(1),1.,atol=.00008) and f.min()>=0 and f.max()<len(n)
    for k,arr in a.items():
        key=surf['attributes'].get(k)
        if key is None:surf['attributes'][k]=m.add(arr,'VEC%d'%arr.shape[1],target=34962)
        else:
            m.access[key]['type']='VEC%d'%arr.shape[1];m.put(key,arr)
    if f.max()>=65535:m.access[surf['indices']]['componentType']=5125
    m.put(surf['indices'],f);return len(f)

def garment(m,si):
    a,f,chunks=components(m,si);p=a['POSITION'];n=a['NORMAL'];col=srgb(a['COLOR_0'][:,:3]);L=len(p);label=m.mats[m.parts[si]['material']]['name'];name=m.name;group=NICKS.index(name)
    leaf=label.endswith('Bamboo_Leaf');frost=label.endswith('HardCandy');pastry=label.endswith('Pastry');shell=label.endswith('SpunSugar');woven=si==0
    pre=p.copy();edge=np.zeros(L,bool);split=np.zeros(L,bool);kind=np.full(L,8);drop=np.zeros(L,bool);d_stats=Counter();phase=group*.91
    if 'TEXCOORD_0' not in a:a['TEXCOORD_0']=np.zeros((L,2),'f')
    uv=a.get('TEXCOORD_1',a['TEXCOORD_0']);need_chart=not ('TEXCOORD_0' in m.parts[si]['attributes']);side_folds=np.zeros(L,bool)
    for k,(q,ix) in enumerate(chunks):
        pts=p[q];center=pts.mean(0);size=np.ptp(pts,axis=0);w,h,d=size;c=col[q].mean(0);x,y,z=center
        main=m.bones[int(np.bincount(a['JOINTS_0'][q,0]).argmax())];bone=main.split('.')[0]
        is_hem=bone in ('hem','skirt');sleeve=bone in ('arm','upper','forearm','elbow');chest=bone in ('chest','spine','neck','hips','pelvis');leg=bone in ('thigh','shin','calf');fore=bone in ('forearm','elbow')
        # Original UV parameterization of the decimated coat was a single planar chart through both sides.
        if need_chart or name in D and (len(q)>100 or sleeve):
            dims=np.argsort(size)[-2:];first=0 if w>d else 2
            if h>.052:coords=[first,1]
            else:coords=dims.tolist()
            uv[q]=(pts[:,coords]-center[coords])/.16
        if name=='tanghulu_winter' and woven and (chest or fore) and c.min()>.57:
            if len(q)<=10:
                drop[q]=True;d_stats['old_fur_tips']+=1;continue
            if len(q)>42:
                kind[q]=4;split[q]=True;col[q]=avg(col[q],pigment('fcf0dc'),.54);d_stats['wool']+=1
                if chest:
                    delta=pts-[0.,1.302,0.];delta[:,0]*=1.072;delta[:,1]*=1.12;delta[:,2]*=1.058;p[q]=delta+[0.,1.307,.001]
                continue
        if is_hem:
            # All layers, piping and embroidery share a continuous displacement in garment coordinates.
            xx,yy,zz=pts.T;angle=np.arctan2(xx,zz);fall=smooth((1.005-yy)/.49);r=np.sqrt(xx*xx+zz*zz);clear=smooth((r-.087)/.14)
            a0=(.58*np.cos(3*angle+phase)+.42*np.sin(2*angle+1.37*phase))*fall*clear
            turn=fall*(.023*np.sin(2*angle+phase)+(.021 if name in B else .008));sr=np.sin(turn);cr=np.cos(turn)
            spread=1.+fall*clear*(.04 if name in B+D else .013)+a0*.048
            p[q,0]=(xx*cr+zz*sr)*spread+.016*fall*fall*np.sin(phase+.4)
            p[q,2]=(zz*cr-xx*sr)*spread-.019*fall*fall
            p[q,1]+=a0*(.021 if name in B+D else .013)*smooth((yy-.044)/.14)
            if len(q)>208 and w>.114 and h>.17 and (woven or leaf or pastry or shell or frost):
                kind[q]=2;edge[q]=True;split[q]=len(q)<1500 or name in D;d_stats['panels']+=1
                hem=smooth((pts[:,1].max()-yy)/max(.01,float(h)))
                col[q]=sat(col[q]*(.94+.066*hem[:,None])+.016*hem[:,None]*np.array([1.,.84,.8]))
        if woven or leaf:
            if (chest and w>.083 and h>.06 and len(q)>102 and d>.05 and z>-.068 and abs(x)<.11):
                kind[q]=1;edge[q]=True;split[q]=True;d_stats['coats']+=1
            if sleeve and len(q)>93 and max(w,d)>.116 and h>.112:
                kind[q]=3;edge[q]=True;split[q]=True;d_stats['sleeves']+=1
            if leg and len(q)>214 and h>.147 and min(w,d)>.09:
                kind[q]=7;split[q]=True;d_stats['leggings']+=1
            if bone=='foot' and len(q)>130 and d>.15:split[q]=True
            if leaf and main=='utensil' and w>.7:
                # A pale cutting edge along the curved blade, kept on its own weapon bone.
                t=sat((pts[:,0]+.22)/.90);centerline=.866-.285*t+.024*np.sin(t*4.6)
                low=smooth((centerline-pts[:,1]+.028)/.093)
                col[q]=avg(col[q],pigment('b3f1c9'),(.47*low+.22*t*t)[:,None]);kind[q]=6;split[q]=True
            if leaf and bone=='upper' and y>1.36 and len(q)>119:
                # Fan and curl each laminate at its free tip; the middle layer rises by a few millimetres.
                t=smooth((abs(pts[:,0])-.145)/.187);mid=bell(z,.058)
                p[q,1]+=t*(.009+mid*.010)-.007*t*t
                p[q,2]+=(z*.14)*t
                col[q]=avg(col[q],pigment('abd792'),(.20*t+.12*mid)[:,None]);d_stats['mantle']+=1
            if name=='zongzi' and not leaf and bone=='upper' and y>1.36 and h>.035:
                t=smooth((abs(pts[:,0])-.145)/.187);mid=bell(z,.058);p[q,1]+=t*(.009+mid*.010)-.007*t*t;p[q,2]+=(z*.14)*t
            if name in D and bone=='spear' and h>1.:kind[q]=5
        if frost and name in D and (bone in ('head','spear','arm','pendant','skirt') or bone=='shin') and w<.20 and min(size)>.016:
            # Colored transmitted light under the hard sugar coat, strongest at the bottom of the fruit.
            local=(pts-center)/np.maximum(size,.001);warm=smooth(.48-local[:,1]);kind[q]=6
            col[q]=avg(col[q],pigment('fb5341'),(.35*warm)[:,None]);split[q]=w>.064;d_stats['haw']+=1
        if pastry and bone=='staff' and w>.10:split[q]=True;kind[q]=5
        if group==3 and (leaf or woven) and c[1]>c[0]*1.085 and c[1]>c[2]:
            col[q]=sat(col[q]*np.array([1.09,1.04,1.08])+np.array([.022,.017,.034]))
    # Contour sculpting is shared across material boundaries, including the separate metal and ribbon surfaces.
    bonefields=np.array([m.bones[b].split('.')[0] for b in a['JOINTS_0'][:,0]])
    arm=np.isin(bonefields,['arm','upper','forearm','elbow']);leg=bonefields=='thigh';body=np.isin(bonefields,['chest','spine','neck','pelvis','hips'])
    if arm.any():
        xx,yy,zz=p[arm].T;side=np.sign(xx);ht=yy-(1.185 if name=='zongzi' else 1.13);u=xx*side-.242+ht*.25
        fold=ht+.39*u-.09*zz-.016*np.cos(zz*15+phase)
        roll=.0042*bell(fold+.062,.015)-.0034*bell(fold+.027,.012)+.0033*bell(fold-.019,.028)
        roll+=.0023*np.cos(47*yy+zz*12+phase)*bell(ht,.153)
        strain=smooth((abs(xx)-.095)/.083)*smooth((yy-.828)/.114)*smooth((1.41-yy)/.12)
        p[arm,0]+=side*(roll*strain+.0056*strain*bell(ht,.112));p[arm,2]+=roll*strain*.65
        col[arm]*=(1.+roll*strain*12.)[:,None];side_folds[arm]=True
    if body.any():
        xx,yy,zz=p[body].T;belt=1.022 if name in B+C else 1.007;h=yy-belt
        t=bell(h-.102,.073)*smooth((abs(xx)-.013)/.107)*smooth((.195-abs(xx))/.061)
        phase0=61.*h+5.32*np.sin(9.*xx+phase)+zz*14.;wrinkle=(.0026*np.sin(phase0)-.00135*np.sin(2.*phase0+.24))*t
        p[body,0]+=wrinkle*np.sign(xx);p[body,2]+=wrinkle*np.sign(zz)*.75;col[body]*=(1.+wrinkle*11.)[:,None]
        col[body]*=(1.-.061*bell(h-.011,.029))[:,None]
    if leg.any() and name in A:
        xx,yy,zz=p[leg].T;fold=bell(yy-.412,.089)*np.sin(yy*43.+abs(xx)*13.+zz*11.)
        p[leg,2]+=fold*.0058;col[leg]*=(1.+.056*fold)[:,None]
    # Correct the rest normal by the change to the local face tangent field. Authored cap normals survive.
    def field(pos):
        ia,ib,ic=f.T;U=pos[ib]-pos[ia];V=pos[ic]-pos[ia];fn=np.cross(U,V);s=np.zeros_like(pos)
        for idx in (ia,ib,ic):np.add.at(s,idx,fn)
        return norm(s)
    delta=field(p)-field(pre);n[:]=norm(n+.82*delta);a['COLOR_0']=np.column_stack((linear(sat(col)),kind/8.)).astype('f')
    keep=~drop[f[:,0]];f=f[keep];a,f,count=refine(a,f,split[f[:,0]],8600 if woven else 3100);d_stats['contour_points']=count
    if count:
        packed=np.rint(a['COLOR_0'][:,3]*8);edge=np.r_[edge,np.isin(packed[L:],[1,2,3])]
    if not shell:
        a,f,rims=rolled(a,f,edge);d_stats['rim_edges']=rims
    if name=='tanghulu_winter' and woven:
        from jewellery import fleece
        a,f,d_stats['soft_tufts']=fleece(m,a,f)
    d_stats['triangles']=write_part(m,si,a,f)
    return dict(d_stats)
