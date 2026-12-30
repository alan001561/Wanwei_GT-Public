"""Separate upper and lower lip controls on the authored parametric strips in face.py."""
from localmodel import *
from face import LOOK

def bind_speech(m):
    head=m.bones.index('head');base=m.nodes[m.joints[head]]
    inv=m.skin['inverseBindMatrices']; matrices=m.get(inv)
    ids=[]
    for name in ('SpeakLower','SpeakUpper'):
        assert name not in m.bones
        ids.append(len(m.joints));base.setdefault('children',[]).append(len(m.nodes))
        m.joints.append(len(m.nodes));m.bones.append(name);m.nodes.append({'name':name,'translation':[0.,0.,0.]})
    m.put(inv,np.vstack([matrices,matrices[head],matrices[head]]))
    # The paint sheet stretches continuously between the two moving rims. Preserve corner and cheek skinning.
    ink=next(i for i,part in enumerate(m.parts) if m.mats[part['material']]['name'].endswith(('Eye_Paint','PorcelainInk')))
    total=0;has_teeth=LOOK[m.name][9]>.36
    for surf in [1,ink]:
        a,f=m.attr(surf);attrs=m.parts[surf]['attributes'];J=a['JOINTS_0'].copy();W=a['WEIGHTS_0'].copy()
        start=len(J)-(435 if surf==1 else 234+90*int(has_teeth))
        def grid(rows,cols,kind):
            nonlocal start,total
            q=np.arange(start,start+rows*cols);start+=len(q);total+=len(q)
            u,t=np.meshgrid(np.linspace(0.,1.,cols),np.linspace(0.,1.,rows));u=u.ravel();t=t.ravel()
            assert np.allclose(a['TEXCOORD_0'][q],np.c_[u,t],atol=1e-4),(m.name,kind)
            assert np.all(J[q,0]==head) and np.all(np.isin(J[q,1],[m.bones.index('GrinL'),m.bones.index('GrinR')]))
            if kind=='gloss':u=.288+.246*u
            if kind=='teeth':u=.115+.77*u
            falloff=np.maximum(0.,1.-(2.*u-1.)**2)**.77
            top={'inner':t,'upper':1.,'lower':0.,'gloss':0.,'teeth':.661+.18*t+.023*np.exp(-((u-.47)/.31)**2)}[kind]
            gain=.53*falloff
            W[q,2]=gain*(1.-top);W[q,3]=gain*top
            W[q,0]=1.-W[q,1:].sum(1);J[q,2:]=ids
        if surf==1:
            grid(5,39,'upper');grid(5,39,'lower');grid(3,15,'gloss')
        else:
            grid(6,39,'inner')
            if has_teeth:grid(3,30,'teeth')
        assert start==len(J) and W.min()>-1.e-6 and abs(W.sum(1)-1.).max()<1e-5
        m.put(attrs['JOINTS_0'],J);m.put(attrs['WEIGHTS_0'],W)
    return dict(joints=ids,vertices=total,teeth=has_teeth,initial_gap_cm=LOOK[m.name][9])
