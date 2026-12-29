"""顺着五段现有崖道接出的歇脚处，斜台口同边共点，末端展平。"""
from halls37 import *
from counter37 import chime

BAYS=[
    (77,1,'听纹坪','木头晒到第三天，敲起来会像钟。摸摸端面，年轮正对着来路。'),
    (92,0,'滴瓦亭','长檐把水送到最末一筒瓦。漏下的三滴水，正好润湿门枢。'),
    (194,1,'回声架','面朝深潭敲一次，会从两岸听到两声回信。'),
    (36,1,'拂叶榭','茶盏都倒扣着。风从岩缝里穿过，卷起最后一缕茶香。'),
    (142,1,'汲雨台','小辘轳每转一圈，便能从岩眼里吊上半桶泉。')]

def landing(P,index,p,q,center):
    j,side,label,note=BAYS[index]
    if not side:p,q=q,p
    o=lerp(p,q,.5)
    yaw=along(p,q)
    half=length(flat(sub(q,p)))/2
    assert half>3.05 and abs(p[1]-q[1])<.52
    depth=6.82
    def at(x,y,z):return pos(o,x,y,z,yaw)
    def pt(x,z):return (x,(q[1]-p[1])*.5*x/half*max(0,1-z/1.44),z)
    def loc(v):return add(o,ry(v,yaw))
    gs=[Geo(l) for l in range(3)]
    # 靠路一边精确接上旧边线。每道木纹沿着承重木梁，横坡收进平台内。
    for z1,z2 in [(0,1.44),(1.44,depth)]:
        corners=[pt(-half,z1),pt(-half,z2),pt(half,z2),pt(half,z1)]
        P.walk([loc(c) for c in corners],'wood')
        P.overhead([loc(move_y(c,-.138)) for c in corners])
        for g in gs:
            base=[move_y(c,-.138) for c in corners]
            for ii in ((0,1,2),(0,2,3)):
                g.face([corners[k] for k in ii],CEDAR if index%2 else NAN,.867,out=Y)
                g.face([base[k] for k in ii],EBONY,.832,out=mul(Y,-1))
            for n in range(4):
                nxt=(n+1)%4
                g.face([corners[n],corners[nxt],base[nxt],base[n]],EBONY)
            if not g.lod and z1>0:
                for h in range(15):
                    z=z1+(z2-z1)*(h+.5)/15
                    g.beam((-half,.001,z),(half,.001,z),.016,.004,EBONY,0,.743)
                    for sign in (-1,1):
                        x=sign*(half-.238)
                        g.tube((x,0,z+.112),(x,.006,z+.112),.022,BRASS,6)
    for a in (-1,1):
        x=half*a
        pin=pt(x,0)
        P.barrier(loc(pin),at(x,0,1.44),.18,1.2)
        P.rails(at(x,0,1.44),at(x,0,depth))
        for g in gs:
            g.beam(pin,move_y(pin,1.221),.169,.169,RED,.012)
            g.beam(move_y(pin,1.066),(x,1.066,1.44),.161,.148,EBONY,.012)
            g.beam((x*.86,-.294,0),(x*.86,-.294,depth),.463,.392,RED,.026)
            g.beam((x*.86,-.418,depth-.427),(x*.86,-11.448,.518),.516,.51,EBONY,.036)
            g.beam((x*.86,-11.48,.4),(x*.86,-.156,.4),.605,.598,RED,.041)
            if not g.lod:
                for h in (.398,.736):
                    g.beam(move_y(pin,h),(x,h,1.44),.068,.069,NAN,.009)
        P.put('rock1',at(x*.858,-16.721,.474),yaw,(3.613,10.863,4.269),5)
        P.road_lamp(at(x*.826,0,2.43),yaw if a<0 else yaw+pi,.932,True)
    P.rails(at(-half,0,depth),at(half,0,depth))
    # 半亭、束木架、钟亭与吊辘轳各有不同的轮廓。柱列落在主桁上。
    if index in (1,3):
        roof=[Geo(n) for n in range(3)]
        width=half*1.46
        for a in (-1,1):
            for b in (-1,1):
                x=a*width*.46
                z=4.44+b*1.414
                P.put('plinth'+str(index),at(x,0,z),yaw)
                P.put('post'+str(index),at(x,.42,z),yaw)
                P.put('cluster'+str(index),at(x,3.102,z),yaw+(pi if b<0 else 0))
                P.block(at(x,1.91,z),(.584,3.82,.584),yaw,'column')
                P.block(at(x,.21,z),(.873,.42,.873),yaw,'base')
            for g in gs:
                g.beam((-width*.54,3.727,4.44+a*1.414),(width*.54,3.727,4.44+a*1.414),.36,.424,RED,.019)
        for g in roof:pitched(g,width,3.231,index,3.956)
        P.overhead([at(c[0],3.77,4.44+c[2]) for c in qr(-width*.5,width*.5,-1.616,1.616)])
        P.handmade('alcove'+str(index),roof,at(0,0,4.44),yaw,kind=5)
        if index==1:
            # 瓦作样架，三排瓦顺着下垫木叠进。
            for k in range(2):
                for g in gs:
                    y=.561+k*.31
                    g.beam((-1.538,y,5.178+k),(1.538,y,5.178+k),.293,.184,CEDAR,.019)
                    for a in (-1,1):g.beam((a*1.251,0,5.178+k),(a*1.251,y,5.178+k),.196,.182,EBONY,.012)
            for k in range(4):P.put('pan'+str(k+1),at((k-1.5)*.72,.653,5.178),yaw+pi)
            P.block(at(0,.522,5.667),(3.078,1.044,1.374),yaw,'furniture')
        else:
            P.fixture('feast',at(0,0,5.283),(3.505,1.22,1.621),yaw+pi)
            for a in (-1,1):P.fixture('seat',at(a*1.14,0,3.842),(.751,.911,.536),yaw)
    elif index==0:
        for a in (-1,1):P.fixture('pile',at(1.484*a,0,5.611),(2.279,.891,1.126),yaw)
        for g in gs:
            for k in range(9):
                x=(k-4)*.535
                g.beam((x,.021,4.946),(x,2.241-.171*sin(k),6.048),.226,.112,[EBONY,NAN,RED][k%3],.015)
            g.beam((-2.59,1.148,5.631),(2.59,1.148,5.631),.192,.221,CEDAR,.014)
        P.block(at(0,1.166,5.513),(4.811,2.332,1.277),yaw,'furniture')
    elif index==2:
        frame=[Geo(n) for n in range(3)]
        for g in frame:
            chime(g,Geo(g.lod),Geo(g.lod))
        P.handmade('landing_chime',frame,at(0,0,5.574),yaw,kind=5)
        P.block(at(0,1.461,5.574),(2.623,2.922,1.21),yaw,'furniture')
        P.chime=[xyz(at(0,2.514,5.574)),round(yaw,7)]
    else:
        for g in gs:
            for a in (-1,1):
                g.beam((a*1.32,0,5.83),(a*1.32,2.566,5.83),.263,.234,EBONY,.017)
                g.beam((a*1.32,.11,5.078),(a*1.32,1.572,5.83),.155,.138,CEDAR,.011)
            g.tube((-1.856,2.316,5.83),(1.616,2.316,5.83),.112,BRASS,g.n)
            g.tube((-.693,2.316,5.83),(.693,2.316,5.83),.279,NAN,g.n)
            for a in (-1,1):g.arc((a*.696,2.316,5.83),Y,Z,.364,.067,RED,n=g.n)
            for j in range(13):
                g.arc((-.616+.066*j,2.316,5.83),Y,Z,.304,.031,EBONY,n=g.n)
            g.tube((.177,2.316,5.54),(.177,1.207,5.54),.037,EBONY,7)
            g.arc((.177,1.036,5.54),X,Y,.228,.031,BRASS,n=g.n)
            g.lathe((.177,.47,5.54),[(0,.294),(.59,.361),(.591,.292),(.121,.247)],CEDAR,g.n,cap=False)
            g.lathe((.177,.955,5.54),[(0,.299),(.018,.302)],WATER,g.n)
            g.beam((-1.716,2.316,5.83),(-1.716,1.757,5.83),.117,.126,RED,.008)
            g.tube((-1.716,1.766,5.83),(-2.174,1.766,5.83),.072,NAN,8)
        P.block(at(0,1.29,5.764),(4.328,2.58,1.42),yaw,'furniture')
    P.handmade('landing'+str(index),gs,o,yaw,kind=5)
    P.mark('landing_'+str(index),at(0,.9,3.158),'view',label,note,2.711)
    P.landings.append([index,label,xyz(center),xyz(o),xyz(at(0,0,3.166)),j,side])
