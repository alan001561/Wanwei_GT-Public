"""Surface flow, hair volume, sleeve fitting, seam-aware garment coordinates."""
from face import *

def row_layout(q,f):
    # Blender exported the authored ring order. Verify adjacency before using it as a chart.
    if len(q)<30 or q[-1]-q[0]+1!=len(q):return None
    f=f-q[0];n=len(q);d=np.abs(np.diff(f,axis=1)).ravel(); d=d[(d>=3)&(d<=n//3)]
    if len(d)==0:return None
    candidates=np.argsort(np.bincount(d))[-4:][::-1]
    for k in candidates:
        if k<3 or n%k:continue
        rows=n//k
        if rows<3:continue
        y=f//k; x=f%k;dy=np.ptp(y,axis=1);dx=np.ptp(x,axis=1)
        side=dy==1
        if side.sum() not in (2*(k-1)*(rows-1),2*k*(rows-1)):continue
        if not np.all((dx[side]==1)|(dx[side]==k-1)) or dy.max()>1:continue
        return k,rows,side.sum()==2*k*(rows-1)
    return None

def cut_lock_chart(points,ci,winter):
    # The D-group export was decimated before shipping: index order is no longer a rectangular ring mesh.
    # Restore longitudinal coordinates from the swept bun centreline or a regularised quadratic strand fit.
    x,y,z=points.T
    side=-1 if x.mean()<0. else 1
    start=36 if side<0 else (56 if winter else 55)
    if start<=ci<start+12:
        cy=1.549 if winter else 1.562
        t=np.arccos(np.clip((y-cy)/.081,-1.,1.))/np.pi
        turn=(ci-start-1)*np.pi/4.-.83+1.89*t
        if ci==start or ci>=start+9: turn*=0.
        u=(-np.sin(turn)*(x*side-.1463)+np.cos(turn)*(z+.040))/.209
    elif ci==0:
        u=x/.25;t=(1.63-y)/.26
    else:
        # Project along the longest axis; solve a curved transverse coordinate in the screen-right direction.
        centre=points.mean(0); local=points-centre
        _,_,basis=np.linalg.svd(local.astype('d'),full_matrices=False)
        axis=basis[0] if basis[0,1]<0 else -basis[0]
        proj=local@axis;t=(proj-proj.min())/max(.001,float(np.ptp(proj)))
        cross=norm(np.array([1.,0.,0.])-axis*axis[0]);
        if np.linalg.norm(cross)<.5 or abs(axis[0])>.86: cross=basis[1]
        across=local@cross
        fit=np.column_stack((np.ones(len(t)),t,t*t,t*t*t))
        beta=np.linalg.lstsq(fit,across,rcond=None)[0]
        u=(across-fit@beta)/max(.115,float(np.ptp(across))*1.72)
    return np.column_stack((4.+u+(ci*.0471)%1.,t))

def chart(m,si,hair=False,leaf=False):
    a,f=m.attr(si);v=a['POSITION'];n=a['NORMAL'];faces=f.astype('i');prog=m.parts[si]
    col=srgb(a['COLOR_0'][:,:3]); comps=islands(f,len(v));map_id=np.zeros(len(v),'i')
    for ci,q in enumerate(comps):map_id[q]=ci
    cid=map_id[f[:,0]]; order=np.argsort(cid,kind='stable'); spans=np.split(order,np.cumsum(np.bincount(cid,minlength=len(comps)))[:-1])
    uv=np.zeros((len(v),2),'f'); stats=[0,0,0];seams=[];extra=[];extra_faces=[];offset=len(v)
    for ci,(q,fi) in enumerate(zip(comps,spans)):
        pts=v[q]; layout=row_layout(q,faces[fi]); center=pts.mean(0);size=np.ptp(pts,axis=0);span=np.linalg.norm(size)
        seed=(.3129*ci)%1
        if hair and m.name in D:
            uv[q]=cut_lock_chart(pts,ci,m.name.endswith('winter'))
            # Keep the red ends of the twin tails, use a dark chestnut core on both outfits.
            if m.name.endswith('winter'):
                neutral=np.sum(col[q]*np.array([.39,.45,.16]),axis=1)[:,None]
                amount=.23*sat((pts[:,1]-1.01)/.41)[:,None]
                col[q]=(col[q]*(1.-amount)+neutral*amount)*np.array([.932,1.046,.924])
            stats[2]+=len(fi)
            continue
        if not layout:
            # Dominant-plane chart for singleton trimmings and decimated accessories.
            if len(q)>2:
                normal=n[q].mean(0); axis=np.argmax(abs(normal)) if np.linalg.norm(normal)>.35 else np.argmin(size)
                coords=[j for j in range(3) if j!=axis];uv[q]=(pts[:,coords]-center[coords])/(max(span,.018) if hair else .16)
            stats[2]+=len(fi)
            if hair:
                uv[q,0]+=seed;uv[q,1]+=.46
            continue
        k,r,closed=layout;stats[0 if closed else 1]+=len(fi)
        grid=q.reshape(r,k);g=v[grid];g0=g.mean(1,keepdims=True);rad=g-g0
        t=np.linspace(0,1,r)[:,None];u=np.arange(k)[None,:]/(k if closed else k-1)
        if hair:
            uv[grid,0]=u+seed;uv[grid,1]=t
            # Gently break up the regular tube silhouettes. Preserve both skeleton attachments and tips.
            if closed and span>.094 and k>=8 and r>=8 and ci!=0:
                base=np.sin(t*np.pi)**.83
                flow=(.054*np.cos(4*np.pi*u+ci*.64+t*1.3)+.036*np.sin(6*np.pi*u+ci*1.09-t*2))
                modifier=1.+flow*base
                if m.name=='zongzi' and k==12 and r==30:
                    xf=np.column_stack((np.sin(t[:,0]*7.6+ci),np.cos(t[:,0]*5.1+.76*ci),np.sin(6.7*t[:,0]+ci*1.43)))
                    amp=.0126+.0048*np.sin(ci+.4);offsets=xf*amp*(np.sin(t*np.pi*.66)**1.54)*np.array([1.,1.29,.85])
                    g0=g0+offsets[:,None,:]
                    if ci==47:
                        # The original single upturned rod protruded outside the silhouette in profile.
                        # Keep its root and guide it back into a taper along the ponytail.
                        blend=sat((t-.445)/.526);blend=blend*blend*(3.-2.*blend)
                        g0[:,0,:]+=blend*np.array([-.044,-.172,.029])
                        modifier*=1.-.43*blend
                    # Retain the high knot while feathering distinct ends.
                    modifier=modifier*(1.-.33*sat((t-.58)/.42)**1.46+.092*np.sin(t*9.+ci*2.19))
                    if ci in (48,50,51,54,56,59):
                        # Six tapered secondary locks follow the parent weights exactly.
                        edge_dir=norm(rad[:,ci%k]);side=norm(np.cross(np.gradient(g0[:,0],axis=0),edge_dir))
                        edge_bias=(np.linalg.norm(rad[:,ci%k],axis=1)+.0028*np.sin(t[:,0]*np.pi))
                        wisps=g0[:,0]+edge_dir*edge_bias[:,None]+side*(.009*np.sin(6.1*t+ci*2)*t)
                        section=np.array([0,3,6,9]);src=grid[:,section];kw=4
                        pv=wisps[:,None,:]+rad[:,section,:]*(.062+.032*np.sin(np.pi*t)[:,:,None])
                        data={key:arr[src].reshape(-1,arr.shape[1]).copy() for key,arr in a.items()}
                        data['POSITION']=pv.reshape(-1,3);data['COLOR_0'][:,:3]=linear(sat(col[src].reshape(-1,3)*1.15+np.array([.009,.036,.048])))
                        su=np.column_stack((np.tile(np.arange(kw)/kw,r),np.repeat(t[:,0],kw)))
                        data['flow']=su;extra.append(data)
                        ii=np.arange(r*kw).reshape(r,kw)+offset; offset+=r*kw
                        for ib in range(r-1):
                            for ia in range(kw):
                                ia2=(ia+1)%kw;extra_faces.extend([[ii[ib+1,ia],ii[ib+1,ia2],ii[ib,ia2]],[ii[ib+1,ia],ii[ib,ia2],ii[ib,ia]]])
                v[grid]=g0+rad*modifier[:,:,None]
                # Recompute an oriented normal for the altered sweep, keeping cap smoothing conservative.
                g=v[grid];new=norm(np.cross(np.gradient(g,axis=0),np.roll(g,-1,axis=1)-np.roll(g,1,axis=1)))
                new*=np.where(np.sum(new*n[grid],axis=2,keepdims=True)<0,-1.,1.)
                n[grid]=norm(new*.51+n[grid]*.49)
            pigment=(.85+.11*np.sin(np.pi*t)+.056*np.cos(6*np.pi*u+t*1.29+seed*6.)+.045*np.cos(10*np.pi*u-t*2.45))
            cascade=bell(t-(.37+.119*np.sin(ci*1.24)+.033*np.cos(u*6.28)),.09)
            col[grid]=sat(col[grid]*pigment[:,:,None]+cascade[:,:,None]*np.array([.023,.038,.053]))
        else:
            # One tile spans 16 cm. Unwrap around circumferences, use actual row lengths along each piece.
            gap=np.linalg.norm(g[:,1:]-g[:,:-1],axis=2);step=np.linalg.norm(g[1:]-g[:-1],axis=2)
            avg=gap.mean();width=(k if closed else k-1)*avg/.16
            uv[grid,0]=u*width;uv[grid,1]=np.r_[0.,np.cumsum(step.mean(1))][:,None]/.16
            if leaf and k==12 and r==15 and center[1]>1.31 and abs(center[0])>.17:
                col[grid]=sat(col[grid]*np.array([.94,1.02,1.03])+np.array([.012,.035,.024]))
            if m.name=='zongzi' and si==0 and k==22 and r==6 and abs(center[0])>.16 and 1.11<center[1]<1.35:
                # Inset the protruding light under-sleeve inside the short green mantle.
                v[grid]=g0+rad*np.array([.75,.74,.80,.96,1.,1.])[:,None,None]
                v[grid[:2],1]-=.005
            if not hair and np.max(col[q].mean(0))>.92:
                col[q]*=np.array([.974,.971,.95])
        if closed:
            # Split the parametric seam. A smooth wrap never interpolates the entire pattern backwards.
            local=faces[fi]-q[0];dx=np.ptp(local%k,axis=1);dy=np.ptp(local//k,axis=1)
            sw=fi[(dx==k-1)&(dy==1)]
            if len(sw):seams.append((sw,q[0],k,grid[:,0],1. if hair else width))
    if hair:
        dark=sat((.59-col.mean(1))/.46)
        col=sat(col+dark[:,None]*np.array([.023,.036,.048]))
    a['COLOR_0'][:,:3]=linear(sat(col))
    for sw,first,k,row,delta in seams:
        old=faces[sw];rem=old-first;mask=rem%k==0
        faces[sw]=np.where(mask,offset+(rem//k),old)
        record={key:arr[row].copy() for key,arr in a.items()};record['flow']=uv[row].copy();record['flow'][:,0]+=delta;extra.append(record); offset+=len(row)
    if extra_faces:faces=np.vstack([faces,np.array(extra_faces,'i')])
    coords=np.vstack([uv]+[piece['flow'] for piece in extra]); assert len(coords)==offset and faces.max()<offset
    for key,ai in prog['attributes'].items():m.put(ai,np.vstack([a[key]]+[piece[key] for piece in extra]))
    m.put(prog['indices'],faces)
    key='TEXCOORD_0' if hair or 'TEXCOORD_0' not in a else 'TEXCOORD_1'
    if key in prog['attributes']:m.put(prog['attributes'][key],coords)
    else:prog['attributes'][key]=m.add(coords,'VEC2',target=34962)
    return dict(rolled=int(stats[0]),flat=int(stats[1]),projected=int(stats[2]),seam_vertices=sum(len(s[3]) for s in seams),texcoord=key)

def finish(m):
    uv={}
    for si,part in enumerate(m.parts):
        material=m.mats[part['material']];name=material['name'];pbr=material['pbrMetallicRoughness']
        if si==0 or name.endswith('Bamboo_Leaf'):
            uv[name]=chart(m,si,leaf=si!=0);pbr.update(metallicFactor=.014,roughnessFactor=.76 if si==0 else .61)
        if si==2:
            uv[name]=chart(m,si,hair=True);pbr.update(metallicFactor=.012,roughnessFactor=.74)
        if si==3:
            pbr.update(metallicFactor=.58,roughnessFactor=.35)
            col=m.get(part['attributes']['COLOR_0']);cc=srgb(col[:,:3]);col[:,:3]=linear(sat(cc*np.array([.992,.96,.92])+.011));m.put(part['attributes']['COLOR_0'],col)
        if name.endswith(('Glazed_Jewel','Moon_Jade','Glaze','HardCandy')):pbr.update(metallicFactor=.045,roughnessFactor=.29)
    return uv
