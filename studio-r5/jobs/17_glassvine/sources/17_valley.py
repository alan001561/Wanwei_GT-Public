"""按岩脉和水路布置地坪。除冻结口外均用出生点相对坐标，游戏根始终在岛内原点。"""
GATES={
    'D16_17':((-2048,-36,-544),(-1,0,0)),
    'D17_18':((2048,-72,672),(1,0,0)),
    'D17_22':((416,-84,2048),(0,0,1)),
}
SECTION=[(-6,0),(-6,7),(-4,9),(0,10),(4,9),(6,7),(6,0)]
DOC={'gates':{},'routes':{},'hulls':[],'rooms':[],'stories':[],'stations':[],'lights':[],'details':[],'views':[]}
RIBBONS={}
LAND=0.
DEEP=-13.5
UPPER=5.2
for label,(pos,normal) in GATES.items():
    DOC['gates'][label]={'position':add(pos,ORIGIN),'normal':normal,'section':SECTION,'material':'deep_slate_01'}

def hull(label,center,dims):
    assert min(dims)>0
    DOC['hulls'].append([label,center,dims])

def story(label,pos,title,line):
    DOC['stories'].append([label,pos,title,line])

def station(key,kind,pos,title):
    DOC['stations'].append([key,kind,pos,title])

def lamp(pos,energy=1.,radius=8.,color='ffbc65'):
    DOC['lights'].append([pos,energy,radius,color])

def patches(m,xs,zs,y,col,k):
    for i,(a,b) in enumerate(zip(xs,xs[1:])):
        for j,(p,q) in enumerate(zip(zs,zs[1:])):
            m.floor(a,p,b,q,y,shade(col,1+.048*sin((a+b)*2.43+(q+p)*.35)),k)

def central_floor(m):
    # 南北台地故意保留两峡挑空，全套走面均在同一 mesh 中。
    patches(m,[-52,-42,-34,-27,-14,-6,6,14,27,34,42,52],[-8,-6,0,6,15,23,28],0,'716d6b',STONE)
    ax=[-52,-44,-35,-29,-25,-21,-15,-7,0,7,15,21,25,29,35,44,52]
    for a,b in zip(ax,ax[1:]):
        if abs(a+b)==54:
            patches(m,[a,b],[-110,-103,-98,-94],0,'82786e',STONE)
            patches(m,[a,b],[-74,-72,-65,-60],0,'82786e',STONE)
        else:
            patches(m,[a,b],[-110,-103,-98,-94,-87,-79,-74,-72,-65,-60],0,'82786e',STONE)
    patches(m,[-6,-3,0,3,6],[-36,-34,-32],0,'8d7662',STONE)
    # 两侧有天然树根的上桥和切入岩体的下窖坡道。
    for side in (-1,1):
        x=side*47
        for i in range(26):
            a=-60+2*i
            lift=lambda t: (2.8 if side<0 else 1.64)*max(0.,sin(pi*t/26))**1.45
            m.floor(x-3,a,x+3,a+2,lift(i),'91634c',BARK,lift(i+1))
        if side==-1:
            m.floor(-41,-56,-35,-49,DEEP,SHALE)
            m.floor(-41,-49,-35,-8,DEEP,'63736e',STONE,0.)
        else:
            m.floor(35,-60,41,-19,0.,'7c7d68',STONE,DEEP)
            m.floor(35,-19,41,-12,DEEP,SHALE)
        # 窖中木坡，外侧在正负 29 米，坡顶与上廊连续。
        x0,x1=sorted((25*side,29*side))
        m.floor(x0,-94,x1,-74,UPPER,'ac7653',WOOD,0.)
        below=lambda a,b: sorted((a*side,b*side))
        lo,hi=below(6,25)
        m.floor(lo,-98,hi,-86,UPPER,'a16a48',WOOD)
        m.floor(lo,-78,hi,-72,UPPER,'a16a48',WOOD)
        for a,b in ((6,12),(21,25)):
            lo,hi=below(a,b)
            m.floor(lo,-86,hi,-78,UPPER,'a16a48',WOOD)
        lo,hi=below(25,30)
        m.floor(lo,-98,hi,-94,UPPER,'946548',WOOD)
        # 封住下层坡腹，避免在不足一人高的窄缝里切层。
        hull('窖坡侧板'+str(side),(side*24.91,2.6,-84.5),(.18,5.2,19))
    # 下层两岸，只有三处横跨流水的石步。
    patches(m,[-35,-28,-16,-7,0,8,16,28,35],[-56,-51,-44,-37],DEEP,'486364',STONE)
    patches(m,[-35,-28,-16,-7,0,8,16,28,35],[-31,-27,-21,-16,-12],DEEP,'526d68',STONE)
    for a,b in [(-35,-30),(-4,4),(30,35)]:
        for i in range(6):m.floor(a,-37+i,b,-36+i,DEEP,shade(OAK,.92+.05*(i%3)),WOOD)
    DOC['routes'].update({
        'bridge':[(0,0,0),(0,0,-8),(0,0,-32),(0,0,-36),(0,0,-60),(0,0,-67)],
        'undercroft':[(0,0,0),(-38,0,0),(-38,0,-8),(-38,DEEP,-49),(-38,DEEP,-52),(0,DEEP,-52),(0,DEEP,-14.5),(38,DEEP,-14.5),(38,DEEP,-19),(38,0,-60),(38,0,-67),(0,0,-67)],
        'left_root':[(0,0,0),(-47,0,0)]+[(-47,2.8*max(0.,sin(pi*i/26))**1.45,-8-2*i) for i in range(27)]+[(-47,0,-67),(0,0,-67)],
        'right_root':[(0,0,-67),(47,0,-67)]+[(47,1.64*max(0.,sin(pi*i/26))**1.45,-60+2*i) for i in range(27)]+[(47,0,0),(0,0,0)],
    })
    # 地坪下方压边只有厚度，碰撞顶面来自本函数的三角网格。
    for sign in (-1,1):
        DOC['routes']['loft_'+str(sign)]=[(18*sign,0,-69),(18*sign,0,-73.4),(27*sign,0,-73.4),(27*sign,0,-74),(27*sign,UPPER,-94),(27*sign,UPPER,-95.16),(10*sign,UPPER,-95.16),(10*sign,UPPER,-88),(9*sign,UPPER,-75)]


def bent(points,steps=11.):
    """弧长约束的 Hermite 插值。首尾切线严格沿第一和最后一条边。"""
    out=[]
    for i,(a,b) in enumerate(zip(points,points[1:])):
        l=mag(sub(b,a))
        d1=mul(unit(sub(b,points[max(0,i-1)])),l)
        d2=mul(unit(sub(points[min(len(points)-1,i+2)],a)),l)
        count=max(1,math.ceil(l/steps))
        for j in range(count):
            t=j/count
            u=1-t
            out.append(add(add(mul(a,(1+2*t)*u*u),mul(b,(1+2*u)*t*t)),add(mul(d1,u*u*t),mul(d2,-u*t*t))))
    return out+[points[-1]]

def joined(*parts):
    result=[]
    for part in parts:
        if result:
            assert mag(sub(result[-1],part[0]))<.00001
            result.pop()
        result.extend(part)
    return result

def gate_path(key):
    c,n=GATES[key]
    return [sub(c,mul(n,d)) for d in [40,32,24,16,12,10,8,4,0]]

def routes():
    RIBBONS['D16_17']=joined(
        bent([(-52,0,0),(-90,0,0),(-180,-1,-18),(-278,-9,-66),(-366,-8,-70),(-512,-15,-40),(-618,-13,-88),(-668,-13,-94),(-684,-13,-94)]),
        [(-684,-13,-94),(-706,-13,-94),(-718,-13,-94),(-746,-13,-94)],
        bent([(-746,-13,-94),(-782,-13,-94),(-913,-19,-112),(-1036,-24,-218),(-1166,-27,-321),(-1298,-23,-368),(-1402,-25,-433),(-1570,-32,-451),(-1714,-30,-522),(-1835,-35,-572),(-1940,-36,-544),(-1978,-36,-544),(-2008,-36,-544)]),
        gate_path('D16_17'))
    RIBBONS['D17_18']=joined(
        bent([(52,0,0),(93,0,0),(157,-6,24),(288,-9,118),(397,-18,146),(511,-22,136),(628,-27,104),(696,-29,122),(736,-29,122)]),
        [(736,-29,122),(768,-29,122),(780,-29,122),(805,-29,122)],
        bent([(805,-29,122),(841,-29,122),(943,-36,153),(1098,-43,275),(1246,-44,311),(1385,-50,387),(1458,-57,489),(1598,-61,548),(1758,-64,573),(1874,-71,656),(1969,-72,672),(2008,-72,672)]),
        gate_path('D17_18'))
    RIBBONS['D17_22']=joined(
        bent([(0,0,28),(0,0,78),(-29,-4,165),(-18,-13,288),(85,-19,437),(172,-16,576),(171,-24,677),(130,-34,771),(130,-34,804)]),
        [(130,-34,804),(130,-34,834),(130,-34,846),(130,-34,888)],
        bent([(130,-34,888),(130,-34,917),(96,-42,1024),(110,-46,1164),(252,-51,1327),(288,-54,1496),(354,-60,1630),(373,-68,1763),(430,-78,1862),(416,-84,1968),(416,-84,2008)]),
        gate_path('D17_22'))
    RIBBONS['west_sill']=bent([(-712,-13,-88),(-712,-13,-45),(-766,-21,84),(-731,-31,204),(-623,-36,269),(-549,-34,423),(-442,-39,531),(-330,-48,579),(-231,-45,703),(-75,-41,814),(50,-34,840),(124,-34,840)])
    RIBBONS['east_sill']=bent([(136,-34,840),(201,-34,840),(305,-37,807),(392,-41,702),(592,-39,680),(682,-35,599),(797,-28,538),(827,-24,388),(774,-29,203),(774,-29,128)])
    DOC['routes'].update(RIBBONS)

def sideways(points,j):
    d=sub(points[min(j+1,len(points)-1)],points[max(j-1,0)])
    return unit((-d[2],0,d[0]))

def ribbon(m,key,points):
    # 四道连片的岩板。口部五个顶点以沿边自然正轴定位，材质编号 0。
    distance=0.
    rows=[]
    for i,p in enumerate(points):
        n=sideways(points,i)
        if i:distance+=mag(sub(p,points[i-1]))
        front=unit(sub(points[min(i+1,len(points)-1)],points[max(i-1,0)]))
        normal=unit(cross(n,front))
        row=[]
        # 岛内路把纵向板缝偏到车道旁，避免大坐标下射线恰好落在共边。
        # 三段平接区和交叉口保留冻结的五个剖面采样点。
        joint=0. if i==0 or i==len(points)-1 or (key in GATES and i>=len(points)-9) else .863
        for u in (-6,-3,joint,3,6):
            pos=add(p,mul(n,u))
            fade=0. if key in GATES and i>=len(points)-9 else 1.
            color=shade(SLATE,1.+fade*(.19*sin(.035*distance)+.086*cos(.28*distance+u)-.038*abs(u)))
            row.append(m.v(pos,normal,(u,distance),color,STONE))
        if rows:m.strip(rows[-1],row)
        rows.append(row)

def vaulted_mouth(m,key):
    c,n=GATES[key]
    along=Z if n[0] else X
    last=None
    for depth in (0,4,8,12,16,24,32,40,51,64):
        center=sub(c,mul(n,depth))
        row=[]
        for off,h in SECTION:
            scale=1.+max(0.,depth-32.)*.018
            p=add(center,add(mul(along,off*scale),mul(UP,h*scale)))
            row.append(p)
        if last:
            for j in range(len(SECTION)-1):
                midway=mix(row[j],row[j+1],.5)
                m.quad(last[j],last[j+1],row[j+1],row[j],SLATE,STONE,sub(add(center,(0,3.3,0)),midway))
        last=row
    # 口内的铜箍、挂灯均在 16 米剖面以里。
    for d in (19,30,43):
        center=sub(c,mul(n,d))
        path=[add(center,add(mul(along,x*.97),mul(UP,y*.963))) for x,y in SECTION]
        m.tube(path,.19,BRASS,COPPER,9,rib=.028)
        for sign in (-1,1):
            p=add(center,add(mul(along,5.27*sign),mul(UP,3.65)))
            m.drop(p,(.27,.53,.27),SUN,GLASS,n=9,q=6)
            m.hoop(p,.29,.037,BRASS,COPPER,n=9)
            if d==19:lamp(p,1.8,9.)
    for sign in (-1,1):
        p=add(sub(c,mul(n,8)),mul(along,6.24*sign))
        hull('接应段壁'+key+str(sign),add(p,(0,3.5,0)),(.48,7,16) if n[2] else (16,7,.48))

def main_floors():
    routes()
    m=Form('ground')
    central_floor(m)
    for key,points in RIBBONS.items():ribbon(m,key,points)
    yield m
    m=Form('portal')
    for key in GATES:vaulted_mouth(m,key)
    yield m
