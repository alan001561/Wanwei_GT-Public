"""辫、穗、麦粒、包叶、焦糖的可缩放构件。"""
from loom import *
import random

def braid(g,ctrl,r,colors,turns=5,wide=.9,m='silk',hint=X):
    n=round(turns*8)
    pts=curve(ctrl,n)
    for k,color in enumerate(colors):
        strand=[]
        a=hint
        for i,p in enumerate(pts):
            tangent=(pts[min(n,i+1)]-pts[max(i-1,0)]).normalized()
            a=orth(tangent,a)
            b=tangent.cross(a)
            t=i/n
            phi=tau*(turns*t+k/len(colors))
            strand.append(p+value(r,t)*(.61*cos(phi)*a+.48*sin(phi*wide)*b))
        g.line(strand,lambda t:value(r,t)*.558,color,m,6)

def tassel(g,p,dir,length,r,c,band=GOLD):
    p=V(p)
    d=V(dir).normalized()
    a=orth(d,X)
    b=d.cross(a)
    g.rod(p,p+d*(length*.31),[.44*r,.52*r],band,'gold',12)
    for j in [0,1,2]:
        g.loop(p+d*(length*(.04+.1*j)),.48*r,.48*r,r*.113,LIGHT if j!=1 else band,a=a,b=b,k=12,n=5)
    for j in range(13):
        q=a*cos(tau*j/13)+b*sin(tau*j/13)
        g.line([p+d*length*.21+q*r*.28,p+d*length*.53+q*r*.493,p+d*length*(1+.06*sin(j*12.2))+q*r],
               [r*.15,r*.217,r*.201],tint(c,.8+.215*(j%3)),'silk',5)
    g.rod(p+d*length*.27,p+d*length*.964,[r*.33,r*.921],tint(c,.88),'silk',12)

def wheat(g,root,tip,width=1.0,lateral=Z):
    root,tip=V(root),V(tip)
    v=tip-root
    d=v.normalized()
    n=orth(d,lateral)
    g.rod(root,tip,[width*.18,width*.076],GOLD,'silk',6)
    for j in range(11):
        s=(-1)**j
        q=root+v*(.32+j*.064)
        axis=(d*1.12+n*s*(.97-j*.046)).normalized()
        p=q+axis*1.16*width
        g.gem(p,(.52*width,.46*width,1.46*width),lambda t,u,p:blend('b66c2b','ffe7a3',t**.55),'silk',7,5,axis=axis)
        g.rod(p,p+(axis+d*.59)*2.56*width,[width*.094,width*.012],LIGHT,'silk',4)

def leaf(g,ctrl,w,base,tip,hint=X,vein=LIGHT,depth=.232,twist=.0,segments=14):
    path=curve(ctrl,segments)
    def rad(t): return w*max(.014,(.28+pn(t,.82))*(1-t**1.74))
    def paint(t,u,p):
        return tint(blend(base,tip,smooth(t)),.92+.091*cos(6*tau*u)+.095*sin(pi*t))
    g.line(path,rad,paint,'leaf',12,hint=hint,twist=lambda t:t*twist,aspect=depth)
    if not vein: return
    spine=[]
    a=hint
    for i,p in enumerate(path):
        t=i/segments
        tangent=(path[min(segments,i+1)]-path[max(0,i-1)]).normalized()
        a=orth(tangent,a)
        b=tangent.cross(Quaternion(tangent,t*twist)@a)
        spine.append(b*rad(t)*depth)
    for s in (-1,1):
        g.line([p+b*s for p,b in zip(path,spine)],lambda t:w*(.035-.029*t),vein,'silk',5)

def frame(g,origin,r,up=Z,front=D):
    orig=g.transform
    z=V(up).normalized()
    y=orth(z,front)
    x=y.cross(z)
    def mapping(p):
        q=V(origin)+r*(x*p[0]+y*p[1]+z*p[2])
        return orig(q) if orig else q
    g.transform=mapping
    return orig

def parcel(g,p,r,up=Z,front=D):
    orig=frame(g,p,r,up,front)
    def cone(t,u):
        a=tau*u
        q=profile([(-.8,.47),(-.72,.94),(-.54,1),(.48,.453),(.975,.14),(1.01,.04)],t*1.81-.8)[0]
        return (q*cos(a),.68*q*sin(a),t*1.81-.8)
    g.grid(cone,20,15,lambda t,u,p:blend('cfab62','fff4d2',t),'silk',caps=True)
    rng=random.Random(721)
    for i in range(35):
        t=rng.uniform(.48,.92)
        u=rng.uniform(.06,.44)
        g.gem(cone(t,u),(.062,.046,.086),rng.choice(['fff6da','fff2cb','f3d297']),'glass',6,4,axis=Z+X*rng.uniform(-1,1))
    for j,s in enumerate([1,-1]):
        def wrap(t,u):
            a=tau*u
            h=-.83+.11*j+t*(.99+.54*s*cos(a))
            q=profile([(-.83,.6),(-.73,1),(-.58,1.036),(.64,.423),(.95,.124)],h)[0]+.04*j
            return (q*cos(a),q*.71*sin(a),h)
        g.grid(wrap,32,9,lambda t,u,p:blend('193f29','779637',.16+.54*t+.105*cos(26*t)),'leaf')
        for t in (.7,.79,1.):
            g.line([wrap(t,i/32) for i in range(32)],.031 if t!=1 else .019,'ceb172' if t!=1 else '9fb254','silk',5,loop=True)
    g.transform=orig

def tuber(g,p,r,up=Z,front=D):
    orig=frame(g,p,r,up,front)
    def root(t,u):
        a=tau*u
        width=profile([(0,.06),(.08,.44),(.31,.74),(.61,.79),(.86,.62),(1,.065)],t)[0]*(1+.036*sin(7*a+6*t))
        return (.24*t*t+width*cos(a),-.09+width*(.48+.57*sin(a)) if sin(a)>0 else -.09+width*(.5+1.36*sin(a)),t*2.49-1.1)
    def paint(t,u,p):
        rough=sin(11*p.x+13*p.z)+.6*sin(23*p.z-3*p.x)
        if .042<u<.458 and .096<t<.962:
            return blend('d34a0b','ffda52',.49+.36*sin(t*pi)+.18*rough)
        return blend('421725','a54332',clamp(.29+.21*rough+.3*cos(tau*6*u)))
    g.grid(root,28,19,paint,'crust',caps=True)
    for s in (1,-1):
        g.line([root(i/19,.041 if s>0 else .459) for i in range(20)],
               lambda t:.022+.071*pn(t)*(.6+.41*sin(t*28)),'4b2321','crust',6)
    for i in range(11):
        p=root(.28+i*.046,.25+.108*sin(12*i))
        g.gem(p,(.097,.046,.17),'ffbc39' if i%3 else 'ffdf64','ember',7,5)
    g.transform=orig
