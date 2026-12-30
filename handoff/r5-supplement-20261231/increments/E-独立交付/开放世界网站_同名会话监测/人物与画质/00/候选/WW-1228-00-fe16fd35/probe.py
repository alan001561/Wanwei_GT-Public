"""WW-1228-00-fe16fd35. Pure numerical witness, no Blender/Godot or source imports.
Run: python -I -B -S probe.py
Author (x,depth,z) in cm. Input deltas and report in mm; +z means up.
"""
from math import sin, cos, exp, sqrt, tau, pi
from pathlib import Path
from hashlib import sha256
from ast import parse, literal_eval, Assign, Name
from bisect import bisect_right

ROOT = Path(r"E:\AI总控中心\项目\独立交付\万味山海\R5\lighting\hawthorn-1227")
PINS = {
    'atelier/portrait.py': '3de1c15150cb49f2003c5506ce515213626f62df4c0dc0c2234e137695889486',
    'atelier/rigging.py': '75c20a73da2e8ed931265b97a7dc1ef9196a6910cceda2f51d9c26283976e868',
    'atelier/atelier.py': '7d5209defa1f41597116e9630a7c6572e69c040f4414c0c1a6d72e25a3cfd376',
    'atelier/make.py': '9738878ae1e240af810595bdb1710755ee9037483a7bcc731410b6ccb91d833c',
    'studio/attention.gd': '99c6329e6724cea09ace2619bb4a439d9f21b5009675a71dc31af0f9fe517ed6',
}
for rel, expected in PINS.items():
    data = (ROOT/rel).read_bytes()
    if sha256(data).hexdigest() != expected:
        raise SystemExit('Source changed: '+rel)
    if rel == 'atelier/portrait.py':
        # Read only a numeric literal. Never import or execute the author files.
        GUIDE = literal_eval(next(n.value for n in parse(data).body if isinstance(n,Assign)
                             and isinstance(n.targets[0],Name) and n.targets[0].id=='FACE'))

def smooth(t):
    t = min(1., max(0., t))
    return t*t*(3-2*t)

def sample(j):
    i=min(len(GUIDE)-2,j//4)
    f=j/4-i
    abcd=[GUIDE[k] for k in (max(0,i-1),i,i+1,min(i+2,len(GUIDE)-1))]
    return tuple(b+f*.5*((c-a)+f*(2*a-5*b+4*c-d+f*(3*(b-c)+d-a)))
                 for a,b,c,d in zip(*abcd))

FACE = [sample(i) for i in range(81)]
ZS = [r[0] for r in FACE]
assert all(b>a for a,b in zip(ZS, ZS[1:]))

def bell(x,w):
    return exp(-(x/w)**2)

def skin(x,z):
    i=bisect_right(ZS,z)-1
    assert 0<=i<80
    t=(z-ZS[i])/(ZS[i+1]-ZS[i])
    rx,rd,d=(a+(b-a)*t for a,b in zip(FACE[i][1:],FACE[i+1][1:]))
    h=abs(x)
    return (d+rd*sqrt(max(0.,1-(x/rx)**2))
            +.68*bell(h,.96)*bell(z-142.53,.74)
            +.54*bell(h,1.21)*bell(z-143.54,2.27)
            +.105*bell(h-.84,.61)*bell(z-142.17,.54)
            +.19*bell(h,2.17)*bell(z-140.22,1.13)
            +.09*bell(h,1.34)*bell(z-139.14,.54)
            +.32*bell(h-5.12,3.09)*bell(z-143.21,2.31)
            -.31*bell(h-4.06,2.42)*bell(z-146.18,1.63)
            +.134*bell(h-4.4,3.23)*bell(z-148.8,1.45))

def limits(a):
    f=max(0.,1-a*a)
    h=145.81+.285*a
    return h-1.015*f**.73,h+1.39*f**.68

def seam(a,fix=False):
    if not fix:
        return 145.56+.31*a+.056*a*a
    lo,hi=limits(a)
    return lo+(hi-lo)*(.3183+.08*a*a)

def dots(s):
    for i in range(33):
        a=(2*i/32-1)*.999
        low,high=limits(a)
        for j in range(14):
            yield 'white',i,j,a,low+(high-low)*j/13,0.
    for i in range(35):
        a=-.075+(2*i/34-1)*.518
        w=sqrt(max(.001,1-((a+.075)/.519)**2))*1.46
        lo,hi=limits(a)
        lo=max(146.125-w,lo+.027)
        hi=min(146.125+w,hi-.008)
        for j in range(24):
            yield 'iris',i,j,a,lo+(hi-lo)*j/23,.089
    for part,dx,dz,rx,rz,lift,n in [('pupil',0,.05,.428,.664,.144,14),
        ('warm',0,-.405,.256,.184,.173,9),('glint',-s*.52,.445,.185,.216,.204,9)]:
        for i in range(n):
            for j in range(3):
                r=.01+.99*j/2
                yield part,i,j,-.075+(dx+cos(tau*i/n)*rx*r)/2.59,146.125+dz+sin(tau*i/n)*rz*r,lift

def eye_points(s,fix=False):
    for part,i,j,a,z,lift in dots(s):
        x=s*(4.13+2.59*a)
        off=.074+.398*max(0,1-a*a-((z-146.01)/1.91)**2)+lift
        lo,hi=limits(a)
        arch=seam(a,fix)
        cut=abs(z-arch)/max(.15,hi-arch if z>=arch else arch-lo)
        mask=round(min(.98,max(.032,(off+.033)/max(.09,1-cut)/5.3)),5)
        follow=0 if part=='white' else round(1-mask,5)
        rise=0.
        if fix:
            span=max(.0001,hi-arch if z>=arch else arch-lo)
            q=min(1.,abs(z-arch)/span)
            edge=smooth((q-.83)/.17)
            rise=round(edge*(arch-z)/6,5)
            room=smooth(min(z-lo,hi-z)/.51) if part!='white' else 0.
            cover=(off+.046+.12*room)/5.3
            mask=round(min(.98-abs(rise),max(.032,cover/max(.09,1.-q)+1.7*abs(rise)/5.3)),5)
            follow=round((1.-abs(rise)-mask)*room,5)
        yield (part,s,i,j),x,z,skin(x,z)+off,mask,follow,rise

POINTS=[p for s in (-1,1) for p in eye_points(s)]
AFTER=[p for s in (-1,1) for p in eye_points(s,True)]

def trial(dx,dz,shut,fix=False,dd=0.):
    # Deduct lidMask (5.3 cm backward). Count a protrusion only if the
    # vertex is both in front of the continuous skin and outside the slit.
    worst=-1e6
    n=white=0
    peak=-1e6
    where=None
    for label,x,z,d,mask,follow,rise in (AFTER if fix else POINTS):
        xx=x+follow*dx/10
        zz=z+follow*dz/10+6*rise*shut
        depth=10*(d+(1.7*abs(rise)-5.3*mask)*shut+follow*dd/10-skin(xx,zz))
        peak=max(peak,depth)
        if depth<=0:
            continue
        a=(abs(xx)-4.13)/2.59
        lo,hi=limits(a)
        line=seam(a,fix)
        outside=10*max(zz-(hi+(line-hi)*shut),lo+(line-lo)*shut-zz)
        if outside>worst:
            worst=outside
            where=(label,round(depth,5))
        if outside>1e-7 or shut==1:
            n+=1
            white+=label[0]=='white'
    return n,white,round(worst,6) if where else None,round(peak,6),where

if __name__=='__main__':
    print('both eyes:',len(POINTS),'vertices')
    for season in ['winter','spring']:
        print(season)
        for gx,gz in [(0,0),(-1.9,0),(1.9,0),(1.9,1.2),(1.9,-1.2),(-1.9,-1.2)]:
            for shut in (0,.5,1):
                side=1.08 if season=='winter' and shut==0 else 0.
                print(gx,gz,side,shut,trial(gx+side,gz-.24*side,shut))
