"""Rest-space redesign for the slender cut. Tailor torso, legs, structured sleeves and cheeks separately.
Rebuild local joint translations, inverse binds and translation tracks. Leave animation angles and facial curves intact.
"""
from tailor import *
from speech import bind_speech
sys.path.insert(0,str(ROOT/'验收工具'))
from stage import WORK,ensure_root,store,sha,copy_exact
from cycle import budget
import gc
BASE=WORK/'drape'
class Refit:
    def __init__(self,m):
        self.m=m;nick=m.name;self.n=nick;self.male=nick in A;self.winter=nick.endswith('winter');self.double=nick in B
        self.skin=m.skin['inverseBindMatrices'];self.G=np.linalg.inv(m.get(self.skin).reshape(-1,4,4).transpose(0,2,1).astype('d'))
        self.origin={b:self.G[i,:3,3].copy() for i,b in enumerate(m.bones)}
        self.hip=self.origin['pelvis' if self.male else 'hips'][1];self.chest=self.origin['chest'][1];self.neck=self.origin['neck'][1];self.head=self.origin['head'][1]
        self.eyeline=float(m.attr(next(i for i,p in enumerate(m.parts) if m.mats[p['material']]['name'].startswith('Iris_')))[0]['POSITION'][:,1].mean())
        self.rise=(.044 if self.male else .058)*self.hip/.83
        self.gain=.007 if self.male else .009
        self.neck_gain=-.004 if self.male else .003
        self.wide={'guokui':.03,'hongshu':.006,'zongzi':-.014,'guihua':-.014,'xueli':-.009,'tuanzi':-.012,'tanghulu_winter':-.012}.get(nick,.0)
        self.waist=(.82 if self.male else .782)+self.wide
        self.torso=(.873 if self.male else .849)+self.wide
        self.shoulder=(.884 if self.male else .863)+self.wide
        self.skirt=(.875 if self.male else .829)+self.wide
        self.face=(.94 if self.male else .933)+.31*self.wide
        self.maps=[];self.to_grip=None
        for b in m.bones:
            k=b.split('.')[0];side=b[-1] if '.' in b else '-';key='body'
            if k in ('tassel','hem','skirt','pendant','charm'):key='hem'
            if k in ('calf','foot','shin','thigh'):key='leg'+side
            if k in ('shoulder','upper','arm','elbow','forearm','clavicle'):key='arm'+side
            if k in ('hand','spear','staff','utensil') or any(k.startswith(z) for z in ['index','thumb','middle','ring','little']):
                if k in ('spear','staff','utensil'):
                    side='L' if self.origin[b][0]>0 else 'R';self.to_grip=side
                key='grip'+side
            if k in ('head','ponytail','tail_tip','braid','tail','curl','hair','wave','blink','WarmBrow') or any(k.startswith(z) for z in ['Lid','Grin','lid']):key='head'
            if k=='root':key='root'
            self.maps.append(key)
        self.kinds=list(dict.fromkeys(self.maps));self.mask=np.array([self.kinds.index(k) for k in self.maps]);self.profile={}
    def lift(self,y):return self.rise*sat((y-.104)/(self.hip-.104))+self.gain*smooth((y-self.hip)/(self.neck-self.hip))
    def hand(self,pts,side):
        center=self.origin['hand.'+side];v=pts.copy();s=1 if side=='L' else -1
        if self.double:v[:,0]*=.945
        else:v[:,0]-=(.030 if self.male else .034)*s
        v[:,1]+=self.rise+self.gain*.54;v[:,2]-=.009
        return v
    def warp(self,p,key):
        q=p.copy();x,y,z=p.T
        if key=='root':return q
        if key=='head':
            local=smooth((self.eyeline-.007-y)/.094)*smooth((y-self.eyeline+.17)/.068)
            # Taper the jaw without squeezing the iris or lip corners. Hair wisps follow the same profile.
            cheek=local*(.55+.45*smooth((abs(x)-.024)/.049))*smooth((z+.031)/.07)
            q[:,0]*=self.face-.062*cheek
            q[:,1]+=self.rise+self.gain+self.neck_gain
            q[:,2]*=.976-.029*local
            # Narrow the visible neck below the chin without touching the eyes or face silhouette.
            throat=1.-smooth((y-self.head+.014)/.064)
            inside=1.-smooth((abs(x)-.055)/.027)
            q[:,0]*=1.-.067*throat*inside
            return q
        if key.startswith('grip'):return self.hand(p,key[-1])
        if key.startswith('arm'):
            side=key[-1];sfx='.'+side
            shoulder=self.origin[('upper' if self.male else 'arm')+sfx];elbow=self.origin[('elbow' if self.male else 'forearm')+sfx];wrist=self.origin['hand'+sfx]
            root=self.origin[('shoulder' if self.male or self.n in C else 'clavicle')+sfx]
            path=np.stack([root,shoulder,elbow,wrist]);change=path.copy();change[:,0]*=self.shoulder;change[:,2]*=.907;change[:,1]+=self.lift(path[:,1]);change[-1]=self.hand(wrist[None],side)[0]
            # Radial fitting perpendicular to the nearest upper-arm / forearm segment prevents accordion elbows.
            seg=np.diff(path,axis=0);t=sat(np.sum((p[:,None,:]-path[:-1])*seg,axis=2)/np.maximum(np.sum(seg**2,axis=1),1e-9))
            axes=path[:-1]+t[:,:,None]*seg;ds=np.sum((p[:,None,:]-axes)**2,axis=2);u=np.argmin(ds,axis=1);ix=np.arange(len(p));local=p-axes[ix,u];axis=norm(seg[u]);along=np.sum(axis*local,axis=1)[:,None]*axis
            offset=change[u]+t[ix,u,None]*(change[u+1]-change[u]);end=smooth((u+t[ix,u]-2.47)/.57)
            factor=(.801 if self.male else .785)+self.wide
            v=offset+along+factor*(local-along)
            return avg(v,self.hand(p,side),end[:,None])
        q[:,1]+=self.lift(y)
        if key.startswith('leg'):
            side=key[-1];sfx='.'+side;path=np.stack([self.origin[k+sfx] for k in ['foot','calf' if self.male else 'shin','thigh']]);ankle=smooth((y-.105)/.15)
            for k in [0,2]:
                spine=np.interp(y,path[:,1],path[:,k]);rho=(.91 if k==0 else .962)*(1.-ankle)+ankle*(.781 if self.male else .829)+self.wide*.5
                q[:,k]=(p[:,k]-spine)*rho+spine*(.922 if k==0 else 1.)
            return q
        ht=self.hip+.128;belt=bell(y-ht,.092);x0=smooth((y-self.chest+.045)/(self.neck-self.chest+.036))
        if key=='hem':
            scale=self.skirt+(.786+self.wide-self.skirt)*smooth((y-self.hip+.12)/.27)
            q[:,0]*=scale;q[:,2]*=.903-.051*smooth((y-self.hip+.11)/.26)
            return q
        sx=avg(self.torso,self.shoulder,x0);sx=avg(sx,self.waist,belt);neck=smooth((y-self.neck+.011)/(self.head-self.neck+.004));sx=avg(sx,self.face,neck)
        q[:,0]*=sx;q[:,2]*=avg((.917 if self.male else .902)-.051*belt,.976,neck);q[:,1]+=self.neck_gain*neck
        return q
    def make(self):
        m=self.m;tele={};new=self.G.copy()
        for i,key in enumerate(self.maps):new[i,:3,3]=self.warp(self.G[i,None,:3,3],key)[0]
        # Build from the original global rest axes. The modified parent offset is already included in each local joint.
        parent={c:k for k,node in enumerate(m.nodes) for c in node.get('children',[])};index={node:i for i,node in enumerate(m.joints)};delta={}
        for i,j in enumerate(m.joints):
            g=index.get(parent.get(j));before=np.array(m.nodes[j].get('translation',[0.,0.,0.]),'d')
            if g is None:delta[j]=np.zeros(3);continue
            d=new[i,:3,3]-self.G[i,:3,3]-new[g,:3,3]+self.G[g,:3,3];local=np.linalg.solve(self.G[g,:3,:3],d);local[np.abs(local)<1.e-8]=0.
            delta[j]=local;m.nodes[j]['translation']=(before+local).tolist()
        # GLB can deduplicate equal translation curves across independent bones or animation clips.
        # Only share a new accessor between tracks that require exactly the same displacement.
        anim_out={}
        for anim in m.doc['animations']:
            original=anim['samplers'];report=[];used={}
            for ch in anim['channels']:
                j=ch['target']['node'];smp=original[ch['sampler']].copy();ai=smp['output']
                if ch['target']['path']=='translation' and j in delta and np.any(delta[j]):
                    assert smp.get('interpolation','LINEAR') in ['LINEAR','STEP']
                    key=ai,tuple(np.round(delta[j],10))
                    if key not in anim_out:anim_out[key]=m.add(m.get(ai).astype('d')+delta[j],'VEC3')
                    smp['output']=anim_out[key]
                tag=ch['sampler'],smp['output']
                if tag not in used:used[tag]=len(report);report.append(smp)
                ch['sampler']=used[tag]
            anim['samplers']=report
        m.put(self.skin,np.linalg.inv(new).transpose(0,2,1).reshape(-1,16))
        measured={};seen=set()
        for si,part in enumerate(m.parts):
            attrs=part['attributes'];a,f=m.attr(si);p=a['POSITION'].astype('d');n=a['NORMAL'].astype('d')
            if attrs['POSITION'] in seen:continue
            seen.add(attrs['POSITION']);ids=self.mask[a['JOINTS_0']];w=a['WEIGHTS_0'].astype('d');w/=w.sum(1)[:,None];r=np.zeros_like(p)
            for k,key in enumerate(self.kinds):
                weights=np.sum(w*(ids==k),axis=1);q=weights>1.e-8
                if np.any(q):r[q]+=self.warp(p[q],key)*weights[q,None]
            if si==0 and self.n in ('zongzi','hongshu'):
                # Keep the body piece inside the separate mantle at the throat, including bent poses.
                for cc in islands(f,len(p)):
                    if len(cc)<1200:continue
                    block=p[cc];span=np.ptp(block,axis=0);mid=block.mean(0)
                    if span[1]<.46 or mid[1]<1.04 or abs(mid[0])>.036 or span[0]<.27:continue
                    amount=smooth((block[:,1]-self.neck+.105)/.074)
                    r[cc,2]*=1.-amount*.108;r[cc,0]*=1.-amount*.058
            if si==1 and self.n=='zongzi':
                # Lower edge of the separate neck tube can pierce the inner tunic under the V collar.
                # Ease only the two hidden loops, leaving the jaw, throat and head weights intact.
                loops=0
                for cc in islands(f,len(p)):
                    q=r[cc];span=np.ptp(q,axis=0)
                    if not (abs(q[:,0].mean())<.004 and .14<span[0]<.19 and .16<span[1]<.22 and abs(q[:,1].min()-new[m.bones.index('neck'),1,3]+.020)<.009):continue
                    throat_clearance=1.-smooth((q[:,1]-q[:,1].min())/.067)
                    r[cc,2]*=1.-.237*throat_clearance
                    r[cc,0]*=1.-.163*throat_clearance
                    loops+=1
                assert loops==1
            # Transform full normals by the local surface tilt while keeping hand-painted facial smoothing.
            def mesh_norm(x):
                h,g,b=f.T;fn=np.cross(x[g]-x[h],x[b]-x[h]);s=np.zeros_like(x)
                for j in [h,g,b]:np.add.at(s,j,fn)
                return norm(s)
            if si in (0,1,2):
                if si==1:
                    q=(abs(p[:,1]-self.eyeline+.055)<.013)&(p[:,2]>.018)&(abs(p[:,0])<.14);label='cheek'
                elif si==0:q=(abs(p[:,1]-self.hip-.13)<.029)&(abs(p[:,0])<.22)&(abs(p[:,2])<.19)&np.isin(ids[:,0],[self.kinds.index('body')]);label='waist'
                else:q=p[:,1]>self.head;label='hair'
                if q.sum()>3:measured[label]=[round(float(np.ptp(v[q,0])),4) for v in (p,r)]
            corr=mesh_norm(r)-mesh_norm(p);diff=np.linalg.norm(corr,axis=1);safe=diff<.81
            revised=norm(n+np.where(safe[:,None],corr,0.)*(.53 if si in [1,2] else .81));m.put(attrs['POSITION'],r);m.put(attrs['NORMAL'],revised)
        rest_err=[]
        for i,j in enumerate(m.joints):
            par=index.get(parent.get(j));
            if par is not None:rest_err.append(float(np.linalg.norm(new[par,:3,:3]@np.array(m.nodes[j]['translation'])+new[par,:3,3]-new[i,:3,3])))
        assert max(rest_err)<.000003
        return {'hip_lift_mm':round(self.rise*1000,1),'neck_mm':self.neck_gain*1000,'eye_y':round(self.eyeline+self.rise+self.gain+self.neck_gain,4),'waist_fit':self.waist,'shoulder_fit':self.shoulder,'skirt_fit':self.skirt,'measurements':measured,'max_rest_error':max(rest_err),'tracks_fixed':len(anim_out)}

def fit(nick,force=False):
    ensure_root(300*1024**2);reserve();BASE.mkdir(exist_ok=True);assert BASE.resolve()==BASE;assert nick in NICKS
    file=DEST/'characters'/(nick+'.glb');proof=HERE.parent/'proof'/(nick+'.json');data=json.loads(proof.read_text('utf-8'));raw=BASE/file.name
    if 'proportion' not in data:
        assert sha(file)==data['result'];copy_exact(file,raw);data['drape']=sha(raw)
    elif not force:return
    assert sha(raw)==data['drape'];m=Model(raw);out=Refit(m).make();out['speech']=bind_speech(m);data['skin_bones']=len(m.joints);p=file.with_suffix('.working');m.save(p);test=Model(p)
    assert test.faces_before==m.faces_before and all(np.allclose(np.linalg.norm(test.attr(i)[0]['NORMAL'],axis=1),1.,atol=.00006) for i in range(len(m.parts)))
    assert file.resolve()==file and file.stat().st_nlink==1;p.replace(file);data['result']=sha(file);data['proportion']=out;store(proof,data)
    print(nick,out['eye_y'],out['measurements'],flush=True)

if __name__=='__main__':
    for nick in NICKS:
        if not (DEST/'characters'/(nick+'.glb')).exists():continue
        if nick in sys.argv or 'all' in sys.argv or len(sys.argv)==1:
            fit(nick,force=nick in sys.argv or 'all' in sys.argv);gc.collect()
