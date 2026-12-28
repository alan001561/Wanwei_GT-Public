"""Angular tailoring, rolled hems, brocade and overlapping pastry petals."""
from ornaments import *

def skirts(g):
    g.bone=lambda p:W('hips','skirt',smooth((98-p.z)/15))
    g.lathe([(70,16.24,11.49),(77,16.77,12.2),(86,16,11.81),(96,12.41,9.46)],g.dark,'silk')
    # front, train, width and depth, folds, amplitude, dye, gap angle, golden piping
    cuts=g.choose(
      [(51,20,34,28,15,2.56,'e2e7aa',0,0),(58,24,35,30,12,2.94,'fff5d9',0,0),
       (68,25,40,33,11,3.37,'92ac48',.24,1),(74,37,38,32,10,2.73,'b5cb6b',.34,1),
       (88,57,34,26,8,2.19,'629452',.56,1)],
      [(66,48,35,29,17,2.52,'ffdace',0,0),(69,52,37,31,15,2.93,'fff1ee',0,0),
       (63,37,44,35,13,2.57,'ed8c8b',.78,1)],
      [(65,61,33,30,18,2.23,'fcd4a1',0,0),(67,63,34,31,15,2.11,'fff4de',0,0),
       (72,67,32,30,12,2.61,'ffc74b',0,1)],
      [(46,15,39,34,14,2.77,'d8ad82',0,0),(55,22,38,33,13,2.96,'fff2de',0,0),
       (76,33,42,38,11,3.46,'ffe4ac',.12,1),(82,46,41,33,10,2.89,'fff2cf',.36,1),
       (89,60,36,28,9,1.91,'fff8ed',.27,1)])
    for layer,(front,train,r,d,folds,amp,dye,gap,gilt) in enumerate(cuts):
        def drape(t,u):
            a=gap*t**.74+u*(tau-2*gap*t**.74)+(.029 if gap else 0)
            billow=t**.91
            crease=folds*(a+.053*t)+.438*layer
            wave=amp*(cos(crease)-.23*cos(2*crease))
            cascade=1-clamp((cos(a)+.16)/1.16)**(2.4 if g.id!=2 else 1)
            length=front+(train-front)*cascade
            length+=1.92*sin(3*a+.36*layer)+wave*.54
            if gap:
                length-=5.13*sin(4*a+.33*layer)
            if g.id==2: length+=1.25*sin(5*a)
            z=99.28+(length-99.28)*t
            x=12.14+.31*layer+(r-12.14+wave)*billow
            y=9.53+.29*layer+(d-9.53+wave)*billow
            return V((x*sin(a),y*cos(a),z))
        def shade(t,u,p):
            a=atan2(p.x,p.y)
            crease=folds*(a+.053*t)+.438*layer
            color=blend(tint(dye,.79),dye,smooth(t*1.56))
            color=blend(color,CREAM,g.choose(.36,.26,.15,.49)*smooth((t-.69)/.29))
            return tint(color,.921+.096*cos(crease)+.026*sin(2*crease))
        n=folds*9
        mat='syrup' if g.id==2 and layer==1 else ('cake' if g.id==3 and layer in (2,3) else 'silk')
        g.grid(drape,n,18,shade,mat,closed=not gap)
        border=[drape(1,i/n) for i in range(n+int(bool(gap)))]
        if gap:
            border=[drape(1-i/26,0) for i in range(26,-1,-1)][:-1]+border+[drape(1-i/26,1) for i in range(1,27)]
        g.line(border,.29 if gilt else .166,g.trim if gilt else CREAM,'gold' if gilt else 'silk',6,
               hint=D,loop=not gap)
        if gilt:
            def hem(t,u):
                p=drape(.999-t*(.044+.013*cos(9*tau*u)),u)
                return p+V((p.x,p.y,0)).normalized()*.18
            g.grid(hem,n,3,lambda t,u,p:blend(g.trim,g.pale,t*.82),'silk',closed=not gap,reverse=True)
            g.line([hem(1,i/n) for i in range(n+int(bool(gap)))],.098,LIGHT,'gold',5,hint=Z,loop=not gap)
        if layer==len(cuts)-1 or (g.id==3 and layer==2):
            embroider(g,drape,folds,layer)
    if g.id==1: blossom(g)

def embroider(g,cut,n,layer):
    def outer(t,u):
        p=cut(t,u)
        return p+V((p.x,p.y,.38*p.z)).normalized()*.19
    for i in range(n):
        u=(i+.45)/n
        p=outer(.811,u)
        normal=V((p.x,p.y,23)).normalized()
        if g.id==2:
            for j in range(5):
                t=.65+.28*sin(j*4.76+i)
                q=outer(t,u+.029*sin(j*1.94+i*2.6))
                r=.31+.24*cos(j*2.17+i)
                g.gem(q,(r,r*.81,r*.46),'a7380f','syrup',8,5,axis=normal)
            if i%3==1:
                q=cut(1,u)
                drop(g,q-Z*1.91,.84,'ffb63e')
                g.rod(q,q-Z*1.11,.21,'ffb63e','syrup',6)
            continue
        if g.id==1: continue
        for s in (-1,1):
            pts=[outer(t,u+s*v/n) for v,t in curve([(0,.891),(.106,.84),(.24,.72),(.31,.71),(.32,.77),(.26,.78),(.24,.755)],17)]
            g.line(pts,lambda t:.034+.082*sin(pi*t),g.trim,'gold',5)
        if g.id==3:
            flower(g,p,1.51 if layer==2 else 1.23,n=normal,turn=i*1.34,full=False)
            if layer==4:
                flower(g,outer(.66,u+.0167),.94,n=normal,full=False)
        else:
            for s in (-1,1):
                q=outer(.8,u+.129*s/n)
                leaf(g,p,q-p+Z*1.13,.46,'b4cd58',normal)
            g.gem(p,.36,LIGHT,'gold',7,5)

def blossom(g):
    for layer in range(2):
        count=12-layer*3
        for i in range(count):
            a=tau*(i+(.5 if layer else 0))/count
            def shape(t,u):
                q=2*u-1
                f=.02+sin(pi*(t*.9+.09))**.53
                angle=a+.39*t/count+q*(pi/count)*f*(.62+.84*t)
                h=31+8*(1-cos(a))-layer*10.21+1.73*sin(4*a+.22)
                notch=.119*bell(q-.07,.13)+.051*abs(q)
                z=99.16-h*t+t**4*(3.8*q*q+12.4*notch)+1.92*q*t
                off=(1.91*q*q-1.38*t+1.27*cos(2*pi*q))*t
                r=13.3+(27.69-5.91*layer)*sin(t*1.46)+off-t**6*notch*17
                return V((r*sin(angle),(r*.881-.69)*cos(angle),z))
            def crust(t,u,p):
                f=abs(2*u-1)
                c=blend('ff9da3','ffdbbe',.66*t+.37*f)
                c=blend(c,'cb6325',.89*max(smooth((f-.79)/.22),smooth((t-.85)/.15)))
                return tint(c,.95+.045*sin(t*19+u*12))
            g.grid(shape,15,13,crust,'cake',closed=False)
            edge=[shape(j/15,0) for j in range(15)]+[shape(1,j/16) for j in range(16)]+[shape(1-j/15,1) for j in range(16)]
            for j,c in enumerate(('ffce89','d5843a','ffdf9e')):
                g.line([p-Z*(j*.31) for p in edge],.197 if j==1 else .261,c,'cake',5,hint=Z)
            for j in (-1,1):
                path=[shape(.89-.36*t/12,.5+j*(.11+.071*sin(t*.2)))+Z*.19 for t in range(13)]
                g.line(path,lambda t:.013+.117*sin(pi*t),'ffedc6','cake',5)
