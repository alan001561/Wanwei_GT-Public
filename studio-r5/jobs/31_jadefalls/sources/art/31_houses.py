"""六间山房。正面为 +Z，净檐 3.2m，门洞宽 3.2m，两侧可从通窗看到水景。"""
import sys
sys.modules["craft"]=__import__("31_craft")
from craft import *

def carved_wall(m,a,b,outer,variant):
    for filt in range(7):
        p=lerp(a,b,filt/7)
        q=lerp(a,b,(filt+1)/7)
        # 下裙杉板，窗上留一段气口。
        timber(m,shift(p,0,.545),shift(q,0,.545),.137,1.075,
               "714438" if filt%3 else "845948",WOOD,.045)
        timber(m,shift(p,0,2.94),shift(q,0,2.94),.15,.48,
               "578081" if variant%2 else "e7c792",CLOTH,.06)
        if filt in [0,6] or (variant==2 and filt%2):
            timber(m,shift(p,0,1.904),shift(q,0,1.904),.084,1.695,
                   "95b4a5" if (variant+filt)%2 else "edded1",CLOTH,.03)
    for y,t in [(.14,.20),(1.074,.154),(2.637,.169),(3.211,.218)]:
        timber(m,shift(a,0,y),shift(b,0,y),.238,t,BRICK if y>2 else PINE)
    if dist(a,b)>4:
        for i in range(1,10):
            pos=lerp(a,b,i/10)
            timber(m,shift(pos,0,1.097),shift(pos,0,2.612),.082,.074,"653931")
            if i>1 and i%2==0:
                r=lerp(a,b,(i-1)/10)
                for j in range(2):
                    timber(m,shift(pos,0,1.229+j*.917),shift(r,0,1.603+j*.917),.065,.052,REED)
    else:
        for j in range(1,4):
            q=lerp(a,b,j*.25)
            timber(m,shift(q,0,1.097),shift(q,0,2.61),.073,.067)
        timber(m,shift(a,0,1.53),shift(b,0,1.53),.123,.066,GOLD)

def house(label,i):
    m=new(label)
    beam_color=["975336","8f4a38","643c30","477374","804931","be5d36"][i]
    roof=["325d65","4c666e","483c4b","37676b","2d4655","407981"][i]
    banner=[BRICK,TEAL,"d88946","668a96","e68938","eee2b5"][i]
    # 正门开口与试走数据共用尺寸。
    for x in (-3.4,3.4):
        for z in (-3.05,0,3.05):
            post(m,(x,0,z),3.48,.167)
        carved_wall(m,(x,0,-3.05),(x,0,3.05),(x/3.4,0,0),i)
        carved_wall(m,(x,0,3.05),(x/3.4*1.72,0,3.05),Z,i)
        post(m,(x/3.4*1.72,0,3.05),3.383,.127)
    carved_wall(m,(-3.4,0,-3.05),(3.4,0,-3.05),(0,0,-1),i)
    for x in (-3.4,-1.74,0,1.74,3.4):
        timber(m,(x,3.373,-3.908),(x,3.373,3.908),.236,.258,PINE)
        for sign in (-1,1):
            if x:
                timber(m,(x,2.821,sign*3.04),(x,3.514,sign*3.98),.158,.139,beam_color)
                board(m,(x,3.468,sign*3.64),(.553,.163,.403),GOLD,LACQUER)
    for s in (-1,1):
        board(m,(0,3.473,3.076*s),(8.18,.32,.287),beam_color)
        for x in (-2.797,2.797):
            timber(m,(s*3.406,2.798,x),(s*4.06,3.711,x),.203,.166,beam_color)
    # 檐口起翘，手切筒瓦的水线沿梁向下。
    crown=[1.52,1.11,1.85,1.27,1.91,1.59][i]
    flare=[.45,.31,.19,.42,.55,.61][i]
    def eave(x,t,s):
        f=abs(x)**3
        return (x*(3.92+.689*t),3.769+crown*(1-t)**1.77+
                flare*f*(.46+t*t)+.133*f, s*4.251*t)
    for sign in (-1,1):
        for x in range(-14,14):
            a=x/14
            b=(x+1)/14
            for j in range(6):
                t=j/6
                t2=(j+1)/6
                pts=[eave(a,t,sign),eave(b,t,sign),eave(b,t2,sign),eave(a,t2,sign)]
                m.face(pts,palette(roof,1+.045*((x+j)%3-1)),GLAZE,UP)
            path=[shift(eave(a,j/6,sign),0,.031) for j in range(7)]
            pipe(m,path,.064,palette(roof,1.27),GLAZE,5,False)
            q=path[-1]
            rod(m,shift(q,0,0,-.18*sign),shift(q,0,0,.068*sign),.078,roof,GLAZE,8)
            if x%3==0: rod(m,shift(q,0,0,.073*sign),shift(q,0,0,.094*sign),.042,GOLD,BRONZE,7)
        pipe(m,[shift(eave(x/14,1,sign),0,-.091) for x in range(-14,15)],.109,beam_color,WOOD,7)
        for x in (-1,1):
            pipe(m,[eave(x,j/6,sign) for j in range(7)],.13,INK,GLAZE,8)
            pipe(m,[shift(eave(x,j/6,sign),0,.135) for j in range(7)],.039,GOLD,BRONZE,5)
    path=[shift(eave(x/12,0,1),0,.105) for x in range(-12,13)]
    pipe(m,path,.147,INK,GLAZE,9)
    for s in (-1,1):
        tip=path[-1 if s==1 else 0]
        pipe(m,[tip,shift(tip,s*.315,.1),shift(tip,s*.46,.297),shift(tip,s*.431,.55)],
             [.19,.134,.096,.022],GOLD,BRONZE,8)
        # 山墙收口。
        pts=[eave(s,j/6,1) for j in range(6)]+[eave(s,j/6,-1) for j in range(5,0,-1)]
        for a,b in zip(pts,pts[1:]+[pts[0]]):
            m.face([(s*3.4,3.39,0),a,b],palette(beam_color,.74),WOOD,(s,0,0))
    # 门帘下缘留净高，纹样按行当更换。
    for j in range(5):
        x=(j-2)*.575
        y=2.657-.058*cos(j*1.194+i)
        m.face([(x-.277,3.332,3.258),(x+.277,3.332,3.258),
                (x+.281,y,3.298),(x-.277,y+.026,3.32)],banner,CLOTH,Z)
        m.face([(x,3.249,3.353),(x+.149,2.984,3.353),(x,2.789,3.353),(x-.149,2.984,3.353)],
               GOLD if i==5 else SHELL,CLOTH,Z)
    for x in (-2.36,2.36):
        rod(m,(x,3.413,3.639),(x,3.049,3.639),.021,IRON,BRONZE,6)
        lantern(m,(x,2.364,3.631),.789)
    # 有包边的草席，底略抬出石面，留出室内转身空间。
    board(m,(0,.019,.311),(4.61,.038,4.041),"ae9567",CLOTH,0)
    for x in (-2.18,2.18):
        timber(m,(x,.042,-1.663),(x,.042,2.287),.124,.008,TEAL,CLOTH,0)
    for x in (-2.6,2.6):
        jar(m,(x,0,-2.34),1.571 if x>0 else 1.183,TEAL if i%2 else "c99457")
    return m

def equipment():
    m=new("晶簇")
    lathe(m,O,[(0,.56),(.138,.72),(.27,.515),(.631,.376),(.691,.957),(.76,.985),(.898,.99),(.94,.842),(.803,.804)],
          "839792",TRAV,20,{5:(TEAL,GLAZE),7:(GOLD,BRONZE)})
    for j in range(17):
        t=2.412*j
        r=.037*j
        a=pol(t,r,.806)
        b=shift(a,.189*cos(t),.22+.658*(1-j/18),.192*sin(t))
        rod(m,a,b,.132,MINT if j%2 else SHELL,CRYSTAL,5,.073)
        rod(m,b,shift(b,0,.152),.074,SHELL,CRYSTAL,5,.004)
    m=new("温瓮")
    lathe(m,O,[(0,.905),(.161,1.01),(.702,.934),(1.169,.751),(1.664,.436),(1.791,.47),(1.851,.37)],
          "ab6045",CLAY,16,{2:("78463d",CLAY),5:(GOLD,GLAZE)})
    for i in range(3):
        torus(m,(0,.322+i*.392,0),.987-i*.109,.031,IRON,BRONZE,18)
    for x in (-.34,0,.34):
        a=(x,.43,.784)
        rod(m,a,shift(a,0,0,.227),.178,INK,CLAY,10)
        rod(m,shift(a,0,0,.221),shift(a,0,0,.245),.117,SUN,LIT,10)
    jar(m,(0,1.849,0),.968)
    m=new("织架")
    for x in (-.976,.976):
        post(m,(x,0,0),2.289,.091)
        timber(m,(x,0,.65),(x,1.229,0),.085,.08)
    for y in (.563,2.103):
        rod(m,(-1.267,y,0),(1.267,y,0),.116,REED,WOOD,10)
    for j in range(19):
        x=.08*(j-9)
        pts=[(x+.047*sin(t*1.638+j*.46),.568+t*.154,.118+.044*cos(t*1.638+j*.46)) for t in range(11)]
        pipe(m,pts,.027,[BRICK,REED,SILK,TEAL,SILK][j%5],CORD,5)
    m=new("风铎")
    for x in (-.917,.917): post(m,(x,0,0),2.72)
    board(m,(0,2.47,0),(2.69,.243,.264),BRICK)
    torus(m,(0,2.199,0),.23,.066,GOLD,BRONZE,16,6,Z)
    lathe(m,(0,.59,0),[(0,.701),(.073,.727),(.18,.588),(.982,.454),(1.241,.319),(1.374,.074)],
          "427574",BRONZE,20,{1:(GOLD,BRONZE),4:("477262",BRONZE)})
    for y,r in [(.83,.58),(1.409,.496),(1.53,.469)]:
        torus(m,(0,y,0),r,.034,GOLD,BRONZE,22)
    bead(m,(0,.543,0),(.151,.168,.151),IRON,BRONZE)
    m=new("石磨")
    lathe(m,O,[(0,.722),(.11,.786),(.229,.57),(.601,.484),(.649,.918),(.766,.952),(.817,.852),
               (.768,.829),(.786,.713),(.866,.717),(1.062,.708),(1.104,.609),(1.106,.192),(1.023,.169)],
          "839c91",TRAV,28,{5:(JADE,GLAZE),6:(GOLD,BRONZE),9:(INK,WET),12:("afbfaa",TRAV)})
    timber(m,(.334,1.123,0),(1.239,1.124,0),.101,.115)
    rod(m,(1.16,1.06,0),(1.16,1.636,0),.057,REED,WOOD,8,.082)
    for j in range(23):
        t=tau*j/23
        rod(m,pol(t,.305,1.107),pol(t+.213,.592,1.107),.009,INK,WET,4)
    bowl(m,(-.489,1.106,.108),.214)

def build():
    roster=__import__("31_layout").HOUSES
    make_all()
    if "石磨" not in models:
        for j,row in enumerate(roster): house(row[0],j)
        equipment()
        for name in ("歇脚凳","茶盐筛","风干麻","织架"):
            mesh=models[name]
            for i in range(1,len(mesh.v),3):
                if mesh.v[i]<.029: mesh.v[i]=0
            for a,b,c in zip(mesh.indices[0::3],mesh.indices[1::3],mesh.indices[2::3]):
                if all(mesh.v[x*3+1]==0 for x in (a,b,c)):
                    for x in (a,b,c):
                        mesh.n[x*3:x*3+3]=array("f",(0,-1,0))
    return models

if __name__=="__main__":
    m=build()
    print("独立母件",len(m),"三角形",sum(len(o.indices)//3 for o in m.values()))
