"""离线塑形。二维草图以入口为图心，输出已经是岛内坐标。没有世界平移。"""
from pathlib import Path
import json,struct,math,random
import numpy as np
BASE=Path(__file__).resolve().parent.parent
ROOT=BASE/'project'/'districts'/'glass_deep'/'33_flamehorn'
# x, 相对入口的 z, 岛内 y。每条路的连接点共用同一剖面。
W=(-792,353,-264);E=(873,286,-261);N=(-83,-732,-258);P=(0,0,-228)
A=(-69,-116,-243);B=(71,-116,-243);C=(0,-189,-230)
roads={
 'west':[P,(-19,19,-228),(-53,28,-228),(-103,55,-231),(-182,103,-238),(-269,95,-246),(-374,129,-249),(-375-98,221,-247),(-546,259,-250),(-643,265,-255),W,(-875,399,-268),(-961,478,-272),(-1051,517,-272),(-1179,524,-266),(-1262,515,-259),(-1353,454,-258),(-1446,463,-261),(-1569,525,-265),(-1622,625,-263),(-1754,697,-258),(-1866,703,-254),(-1957,672,-252),(-2016,672,-252),(-2048,672,-252)],
 'east':[P,(18,18,-228),(57,18,-228),(128,5,-231),(202,38,-237),(244,110,-240),(336,164,-246),(464,145,-250),(549,169,-255),(641,239,-258),(730,268,-259),E,(972,306,-266),(1091,274,-273),(1167,235,-279),(1263,239,-282),(1428,308,-286),(1566,324,-289),(1683,399,-294),(1732,468,-295),(1827,487,-293),(1891,459,-291),(1966,417,-288),(2016,416,-288),(2048,416,-288)],
 'north':[P,(7,-12,-229),(12,-26,-230),(14,-47,-230),(10,-62,-230),(3,-72,-230),(0,-83,-230),(0,-89,-230),(0,-143,-230),(0,-155,-230),C,(-24,-229,-231),(-91,-291,-238),(-152,-366,-245),(-163,-457,-248),(-116,-532,-251),(-61,-618,-254),N,(-111,-843,-263),(-68,-964,-268),(33,-1052,-270),(75,-1163,-270),(37,-1289,-275),(73,-1435,-279),(159,-1524,-284),(237,-1552,-285),(304,-1620,-288),(275,-1732,-291),(193,-1823,-292),(160,-1946,-288),(160,-2016,-288),(160,-2048,-288)],
 'west_link':[W,(-849,210,-262),(-868,51,-260),(-755,-105,-258),(-723,-252,-259),(-651,-332,-267),(-503,-405,-267),(-431,-555,-269),(-319,-638,-265),(-204,-655,-262),N],
 'east_link':[N,(71,-751,-255),(229,-720,-249),(337,-614,-247),(460,-558,-249),(524,-409,-252),(659,-336,-248),(795,-228,-248),(836,-109,-253),(786,33,-257),(845,186,-260),E],
 'south_link':[E,(820,472,-269),(756,671,-274),(715,807,-280),(633,931,-288),(473,997,-294),(339,1101,-300),(289,1255,-306),(160,1377,-312),(4,1436,-314),(-147,1437,-312),(-229,1382,-306),(-358,1355,-300),(-417,1244,-294),(-538,1172,-291),(-562,1021,-285),(-690,943,-281),(-771,784,-273),(-701,579,-269),(-732,457,-266),W],
 'shade':[P,(-13,19,-228),(-42,15,-228),(-52,-15,-230),(-55,-57,-232),(-84,-88,-238),(-87,-112,-242),A,(-27,-116,-243),(0,-116,-243),(34,-116,-243),B,(83,-129,-242),(73,-152,-238),(58,-182,-232),(45,-197,-230),C],
 'bell':[P,(-6,-10,-228.6),(-12,-24,-230),(-14,-43,-230),(-11,-62,-230),(-5,-73,-230),(0,-83,-230)],
 'dyke':[(-546,259,-250),(-420,350,-256),(-346,449,-261),(-249,519,-264),(-133,550,-269),(14,523,-270),(143,442,-265),(211,312,-256),(238,203,-249),(336,164,-246)]}

def spline(src,gap=7):
    r=[];p=np.array(src,float)
    for j in range(len(p)-1):
        a,b,c,d=p[max(0,j-1)],p[j],p[j+1],p[min(len(p)-1,j+2)]
        cells=max(2,math.ceil(np.linalg.norm(b-c)/gap))
        for i in range(cells):
            t=i/cells
            point=.5*((2*b)+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t**3)
            if j>=len(p)-2 and np.max(np.abs(c[:2]))==2048:point=b+(c-b)*t
            r.append(tuple(point))
    return r+[tuple(p[-1])]

def axis(dir):
    uv=set(range(-2048,2049,4))
    uv.update(range(-256,257,2))
    uv.update(range(-96 if dir==0 else -208,97 if dir==0 else 49))
    for center in ([160] if dir==0 else [672,416]):
        uv.update(center+i for i in [-6,-3,0,3,6])
    return np.array(sorted(uv),np.float64)
xs=axis(0);zs=axis(1)
X,Z=np.meshgrid(xs,zs)
def smooth(a,b,p):
    t=np.clip((p-a)/(b-a),0,1);return t*t*(3-2*t)
# 经横向应力折弯的褐红层理，水磨谷偏向南低地。
def strata(x,z):
    s=np.sin;c=np.cos
    twist=x*.88+z*.42+28*s(z*.013)+31*c(x*.009)
    l=-241-34*s(.0037*z-.06)*c(.0046*x)+16*c(.006*x+.007*z)+22*s(.012*twist)
    l+=11*s(.024*z-.009*x)+6*c(.051*twist)+4*s(.076*x+.051*z)+2*s(.137*x-.101*z)
    l+=.93*np.tanh(s(l*.67)*3.1)-51*smooth(1060,1550,z)
    l+=46*smooth(1768,2024,np.maximum(np.abs(x),np.abs(z)))
    return np.clip(l,-381,-154)
F=strata(X,Z)
H=np.zeros_like(F);D=np.full_like(F,200);M=np.full_like(F,200)
paths={}
def dvec(x,z,a,b):
    dx,dz,dy=b[0]-a[0],b[1]-a[1],b[2]-a[2]
    t=np.clip(((x-a[0])*dx+(z-a[1])*dz)/(dx*dx+dz*dz),0,1)
    d=np.hypot(x-a[0]-t*dx,z-a[1]-t*dz)
    return d,a[2]+t*dy
for key,knots in roads.items():
    dense=spline(knots,5.0)
    paths[key]=[[round(x,4),round(y,4),round(z+8192,4)] for x,z,y in dense]
    for a,b in zip(dense,dense[1:]):
        i,j=xs.searchsorted([min(a[0],b[0])-51,max(a[0],b[0])+51]);k,l=zs.searchsorted([min(a[1],b[1])-51,max(a[1],b[1])+51]);zone=np.s_[k:l,i:j]
        d,y=dvec(X[zone],Z[zone],a,b); mask=d<D[zone]
        if not (key=='north' and -149<a[1]<-86):
            H[zone][mask]=y[mask];D[zone][mask]=d[mask]
        if key in ['west','east','north','shade','bell','south_link','west_link','east_link','dyke']:
            M[zone]=np.minimum(M[zone],d)
# 填方与削方相遇处有缓冲带，主路附近有可以跑动和驻足的岩肩。
w=smooth(8.5,47,D);F=F*w+H*(1-w)
center_y=-228-2*smooth(4,22,-Z)
center_y-=13*(1-smooth(10,28,np.abs(Z+116)))
zone=np.maximum(np.abs(X)/98,np.abs(Z+82)/139)
mixture=smooth(.84,1.284,zone)
F=F*mixture+center_y*(1-mixture)
# 西缓坡从南岸下谷，东缓坡从北岸上行。桥下直线绕过两排排架。
for a,b in zip(paths['shade'][:-1],paths['shade'][1:]):
    if max(abs(a[0]),abs(b[0]))<39 or a[2]>8195:continue
    a=(a[0],a[2]-8192,a[1]);b=(b[0],b[2]-8192,b[1])
    i,j=xs.searchsorted([min(a[0],b[0])-22,max(a[0],b[0])+22]);k,l=zs.searchsorted([min(a[1],b[1])-22,max(a[1],b[1])+22]);zone=np.s_[k:l,i:j]
    d,y=dvec(X[zone],Z[zone],a,b);r=smooth(4,17,d)
    old=F[zone];mask=d<17
    # 保持曲线端点投影连续，最终以最近路径为准。
    delta=(1-r)*.23;old[mask]=(old*(1-delta)+y*delta)[mask]
for x0,x1,z0,z1 in [(-102,-39,-131,3),(38,98,-211,-106)]:
    mask=(X>x0)&(X<x1)&(Z>z0)&(Z<z1)
    f=smooth(5,18,D[mask]);edge=smooth(0,12,np.minimum(np.minimum(X[mask]-x0,x1-X[mask]),np.minimum(Z[mask]-z0,z1-Z[mask])))
    F[mask]+=(H[mask]-F[mask])*(1-f)*edge
# 手作街坊外沿铺砖，绝不让柜台或门柱偏浮。
halls=[[-16.5,0,1,'dinner','合席食舍'],[17,-11,-1,'fans','引风铺'],[-26,-57,1,'tea','醒汤间'],[27,-57,-1,'ledger','听铃阁'],[-21,-169,1,'incense','存香棚'],[21,-169,-1,'tongs','拾炭坊']]
for x,z,side,_,_ in halls:
    y=-228 if z==0 else (-229 if z==-11 else -230)
    w=smooth(0,6.35,np.maximum(np.abs(X-x)-4.99,np.abs(Z-z)-5.62))
    F=F*w+y*(1-w)
    M=np.minimum(M,np.hypot(np.maximum(0,np.abs(X-x+(-side*6))-4),np.abs(Z-z)))
# 三个冻结口与边缘多留一圈同高顶点，保证法线为 +Y。
for along,inside,target in [(Z-672,X+2048,-252),(Z-416,2048-X,-288),(X-160,Z+2048,-288)]:
    t=smooth(0,18,np.maximum(np.abs(along)-11,inside-26));F=F*t+target*(1-t)
# 下层道路的物理剖面与路面颜色分开，避免在底面叠画桥面。
M[(abs(X)<4)&(abs(Z+116)<23)]=np.abs(Z[(abs(X)<4)&(abs(Z+116)<23)]+116)
ink=np.rint(255*(1-smooth(.95,3.922,M))).astype('u1')
F=F.astype('<f4')
with (ROOT/'33_strata.bin').open('wb') as stream:
    stream.write(b'F33L'+struct.pack('<III',2,len(xs),len(zs)))
    for arr in [xs.astype('<f4'),(zs+8192).astype('<f4'),F,ink]:stream.write(arr.tobytes())
# 连接线与平面图只写岛内数值。
meta={'routes':paths,'halls':[[x,z+8192,s,k,n] for x,z,s,k,n in halls]}
(ROOT/'33_paths.json').write_text(json.dumps(meta,ensure_ascii=False,separators=(',',':')),encoding='utf8')
print('33_STRATA',F.shape,round(float(F.min()),2),round(float(F.max()),2),sum(map(len,paths.values())))
for k,vals in paths.items():
    a=np.diff(np.array(vals),axis=0);print(k,round(float(np.linalg.norm(a,axis=1).sum()),3))

