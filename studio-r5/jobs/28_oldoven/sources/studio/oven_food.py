"""窑乡餐桌。直接雕出翻唇、麦粒、焦泡和折饼边，不使用贴片食物。"""
from oven_form import *

def loaf(c=O,s=1,baked=True,scored=True,t=0):
    # 三道斜割在表皮上形成不对称凹槽，出炉时左缘比另一侧高。
    a,b,h=.376*s,.21*s,(.195 if baked else .144)*s
    nx,nz=(48,26) if scored else (25,13)
    def mixshape(u,v):
        f=max(0,1-u*u)**.445
        z=b*f*v
        x=a*u
        dome=(max(0,1-v*v)**.43)*f
        y=s*.048+h*dome
        heat=.46+.24*sin(7*u+v*3)*cos(v*8)+.28*dome
        flesh=0.0
        if scored:
            for cx in (-.47,0,.47):
                dist=(u-cx-v*.18-.029*sin(pi*v))
                neck=max(0,1-(v/.81)**2)
                open_width=(.115 if baked else .057)*(.26+.74*neck)
                d=dist/open_width
                flesh=max(flesh,neck**.39*exp(-1.63*d*d))
                y+=h*neck*(.132*exp(-4*(d+.94)**2)-.281*exp(-2.25*d*d))
                heat-=.54*neck*exp(-3*(d+.93)**2)
        mat=grade(CRUST,HONEY,heat) if baked else tint(DOUGH,.93+.07*heat)
        mat=grade(mat,DOUGH if baked else CRUST,flesh*.97)
        return add(c,turn((x,y,z),t)),mat[1],(x,z)
    nu=[-.99999]+[-cos(pi*i/nx) for i in range(1,nx)]+[.99999]
    nv=[-sin(pi*(.5-i/nz)) for i in range(nz+1)]
    pts=[[mixshape(u,v) for v in nv] for u in nu]
    normals=[]
    for i in range(nx+1):
        ns=[]
        for j in range(nz+1):
            dx=sub(pts[min(nx,i+1)][j][0],pts[max(0,i-1)][j][0])
            dz=sub(pts[i][min(nz,j+1)][0],pts[i][max(0,j-1)][0])
            ns.append(unit(cross(dz,dx)))
        normals.append(ns)
    for i in range(nx):
        for j in range(nz):
            ids=((i,j),(i+1,j),(i+1,j+1),(i,j+1))
            p,colors,uv=map(list,zip(*(pts[k][l] for k,l in ids)))
            face(p,HONEY,Y,normals=[normals[k][l] for k,l in ids],uv=uv,colors=colors)
    for j in (0,nz):
        for i in range(nx):
            first,second=pts[i][j][0],pts[i+1][j][0]
            def base(p):return (p[0]*.88+c[0]*.12,c[1]+s*.006,p[2]*.88+c[2]*.12)
            face([first,second,base(second),base(first)],tint(CRUST,.78) if baked else DOUGH,turn((0,-.45,-1 if j==0 else 1),t))
            face([base(first),base(second),c],CRUST if baked else DOUGH,mul(Y,-1))
    if baked:
        for k in range(34):
            u,v=R.uniform(-.86,.86),R.uniform(-.72,.72)
            p=mixshape(u,v)[0]
            if min(abs(u-cx-.18*v) for cx in (-.47,0,.47))>.105:
                ellipse(add(p,(0,.002*s,0)),(.013*s,.004*s,.005*s),tint(DOUGH,R.uniform(.91,1.1)),5,3,R.uniform(0,pi))

def flatbread(c=O,s=1,t=0,fold=1):
    # 半月饼皮，两层弓面沿直边相接，边上有受热翻卷的焦痕。
    n,m=36,12
    def point(i,k,bottom=False):
        a=pi*i/n
        r=k/m
        scallop=1+.021*sin(a*19+.4)+.014*sin(a*31+1.4)
        x=.345*cos(a)*r*scallop
        v=.42*sin(a)*r*scallop
        y=.022+.019*(1-r*r)+(.043+.014*sin(a*7))*(r**6)+.007*sin(x*55+v*21)
        y+=.042*exp(-(v/.057)**2)
        y+=.028*exp(-((x-.47*v+.092)*17)**2)
        y+=.019*exp(-((x+.62*v-.113)*35)**2)
        if bottom:y=.32*y-.002
        if not bottom and fold:y+=.014*sin(16*a+.5)*r**4
        q=turn((s*x,s*y,s*(v-.18)),t)
        toast=.79-.44*r**3-.24*cos(6*a+r*17)-.27*sin(45*x-v*12)
        mat=grade(tint(CRUST,.86),DOUGH,toast)
        if r>.965:mat=tint(CRUST,.53+.17*cos(a*27))
        return add(c,q),mat[1],(x,v)
    for bottom in (True,False):
        for i in range(n):
            for k in range(m):
                items=[point(i,k,bottom),point(i+1,k,bottom),point(i+1,k+1,bottom),point(i,k+1,bottom)]
                if k==0:items.pop(1)
                p,colours,uv=map(list,zip(*items))
                face(p,DOUGH,mul(Y,-1) if bottom else Y,colors=colours,uv=uv)
    for i in range(n):
        face([point(i,m)[0],point(i+1,m)[0],point(i+1,m,True)[0],point(i,m,True)[0]],tint(CRUST,.65),turn((cos(pi*i/n),0,sin(pi*i/n)),t))
    for i in (0,n):
        for j in range(m):
            face([point(i,j)[0],point(i,j+1)[0],point(i,j+1,True)[0],point(i,j,True)[0]],HONEY,turn((0,0,-1),t))
    for k in range(20):
        i,j=R.randrange(2,n-1),R.randrange(3,m)
        p=point(i,j)[0]
        size=R.uniform(.008,.024)*s
        ellipse(p,(size,.008*s,size*.77),tint(CRUST,R.uniform(.58,.93)),6,3)

def create_food():
    for key,title,params in (('loaf','麦叶刀花 · 出炉',{}),('cut','斜割面坯',dict(baked=False)),('dough','胀起的生面',dict(scored=False,baked=False))):
        start(key,title,'食物')
        loaf(**params); end()
    start('fold','卷唇焦边的双折薄饼','食物')
    flatbread();end()
    start('tray','回礼柳木盘','食物')
    spin(O,[(.001,0),(.40,.006),(.465,.043),(.467,.067),(.442,.068),(.392,.024),(.001,.022)],[CEDAR,OAK,BEAM,GOLD,BOARD,BOARD],32)
    for i in range(3):
        hoop((0,.024+.006*i,0),.392+.014*i,.0032,BEAM,steps=28,cuts=4)
    end()
    start('feast','两双陶碗与蒜叶','食物')
    table(O,2.35,.88,.82)
    cloth_panel((-.48,.821,.45),(.48,.821,.45),.33,TEAL,10,.21)
    block((0,.827,0),(.96,.015,.889),TEAL,0)
    for x in (-.77,.77):
        bowl((x,.827,.11),.85,COPPER if x>0 else KILN)
        for i in range(2):
            tube((x-.196,.842,-.18+i*.044),(x+.21,.842,-.24+i*.038),.014,BOARD,.008,steps=5)
    end()
    start('kneaded','揉面案上的余粉','食物')
    ellipse((0,.014,.013),(.467,.026,.286),(FLOUR,'ffe6b0'),24,5)
    for k in range(17):
        ellipse((R.uniform(-.52,.52),.007,R.uniform(-.32,.32)),(.026,.009,.012),(FLOUR,'fff1ce'),5,3)
    tube((-.63,.058,-.205),(-.53,.058,.218),.062,OAK,steps=12)
    tube((-.66,.058,-.322),(-.5,.058,.331),.024,BEAM,steps=8)
    block((.504,.023,-.075),(.127,.011,.23),METAL,.003,.31)
    tube((.54,.031,.012),(.591,.042,.182),.023,BEAM,steps=8)
    end()
    start('basket','藤箩与麻布衬里','食物')
    for i in range(9):
        hoop((0,.011+i*.034,0),.349+.075*sin(i*pi/17),.021,tint(DRY,R.uniform(.79,1.1)),steps=20,cuts=5)
    tube((0,0,0),(0,.026,0),.331,CEDAR,steps=20)
    for i in range(13):
        a=i*TAU/13
        tube(ringpoint(.363,a,.009),ringpoint(.436,a,.295),.023,OAK,.018,5)
    spin(O,[(.429,.283),(.399,.325),(.32,.18),(.001,.115)],CLOTH,22,rough=.02)
    end()
