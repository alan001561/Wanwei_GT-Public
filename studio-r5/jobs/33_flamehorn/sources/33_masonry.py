"""铺舍以 +Z 为门外，步道边缘在同一份米制剖面上定尺。"""
def lantern():
    for name,cloth,bandcol in [('lantern','honey','velvet'),('teal_lamp','ice','ribbon')]:
        begin(name,'灯影')
        revolve([(.055,.121),(.109,.164),(.21,.232),(.411,.242),(.523,.211),(.621,.127)],cloth,n=14,power=.853)
        for y in [.042,.617]:
            revolve([(y,.123),(y+.02,.161),(y+.063,.16),(y+.085,.116)],bandcol,n=14)
            hoop((0,y+.045,0),.164,.164,.014,'brass',n=14,m=5)
        for j in range(6):
            a=tau*j/6
            sweep([(r*cos(a),y,r*sin(a)) for y,r in [(.087,.144),(.201,.234),(.422,.244),(.519,.217),(.621,.146)]],.008,'braid',5)
        for s in [-1,1]:
            bloom((0,.352,s*.243),.104,('vermilion','core'))
            for j in range(3):sweep([(s*.042,.07,0),(s*.041,.0,.019),(s*(.036+.019*j),-.2+.021*j,.019)],[.017,.024,.011],bandcol,5)
        hoop((0,.73,0),.06,.056,.012,'copper',(pi/2,0,0),10,5)
        finish()
    begin('lamp_post','灯影')
    revolve([(-.145,.326),(.145,.318),(.237,.262),(.329,.236),(.477,.141)],'granite',n=8,power=.6,smooth=False)
    sweep([(0,.316,0),(.037,1.168,-.022),(0,2.219,0),(-.066,2.77,0)],[.102,.085,.079,.054],'oak',9)
    sweep([(-.334,2.53,0),(.166,2.542,0),(.771,2.642,0),(1.053,2.837,0)],[.085,.081,.071,.033],'pine',8)
    for i in range(3):hoop((.001,2.233+i*.071,0),.091,.091,.029,'rope',n=10,m=5)
    sweep([(0,2.148,0),(.356,2.411,0),(.558,2.61,0)],[.067,.056,.046],'umber')
    band((.727,2.637,0),(.727,2.354,0),.015,'brass')
    finish()
lantern()

def pillar(x,z):
    revolve([(-.146,.245),(.128,.251),(.197,.214),(.294,.209),(.353,.164)],'slate',(x,0,z),10,power=.626,smooth=False)
    revolve([(.258,.15),(.449,.156),(2.991,.142),(3.273,.18),(3.43,.183)],'oak',(x,0,z),10)
    for y in [.416,2.972,3.192]:
        hoop((x,y,z),.161,.161,.021,'brass',n=10,m=5)
    for d in [-1,1]:
        sweep([(x,2.904,z),(x+d*.211,3.125,z),(x+d*.7,3.283,z),(x+d*.797,3.426,z)],[.167,.16,.15,.091],'pine',6,.683,(0,0,1))

def house():
    begin('hall','坊舍')
    # 石槛平于门内旧砖，门柱间距 4.1 米。两侧开有望得见来客的窗。
    for s in [-1,1]:
        for z in [-3.74,0,3.74]:pillar(s*4.638,z)
        for z in [-3.74,3.74]:pillar(2.05*s,z)
        for level,thick,col in [(.223,.62,'granite'),(.958,.843,'oak'),(1.423,.113,'pine'),(2.845,.189,'umber'),(3.158,.443,'oak')]:
            beam((s*4.627,level,-3.843),(s*4.627,level,3.848),.185,thick,col)
            beam((2.045*s,level,3.738),(4.65*s,level,3.738),.192,thick,col)
        for j in range(16):
            x=4.637*s;z=-3.444+j*.45
            beam((x,1.426,z),(x,2.865,z),.044,.044,'grain')
            if j%2==0:
                for h in [-1,1]:beam((x,2.115,z-.4),(x,2.115+.553*h,z),.038,.046,'pine')
        for j in range(6):
            a=(2.191+.461*j)*s
            beam((a,1.412,3.721),(a,2.822,3.721),.052,.049,'grain')
        for j in [.515,.84,1.181]:
            beam((s*4.742,j,-3.714),(s*4.742,j,3.708),.036,.039,'pine')
        beam((-4.994,3.342,s*3.749),(4.994,3.342,s*3.749),.31,.241,'umber')
        for x in [-4.642,0,4.642]:beam((x,3.502,-4.611),(x,3.502,4.623),.214,.241,'oak')
    for j in range(12):
        beam((-4.726,.106+j*.283,-3.76),(4.712,.106+j*.283,-3.76),.176,.281,'oak' if j%3 else 'umber')
    for s in [-1,1]:
        for x in [1.156,3.293]:beam((x*s,.013,-3.622),(x*s,3.364,-3.622),.16,.134,'pine')
        beam((-5.259,3.629,4.253*s),(5.259,3.629,4.253*s),.23,.217,'vermilion')
    beam((-2.248,3.121,3.747),(2.248,3.121,3.747),.232,.215,'pine')
    # 石地采用低矮嵌片，不在门内增加跨步高度。
    for i in range(9):
        z=-3.28+i*.821
        beam((-4.587,-.057,z),(4.587,-.057,z),.81,.121,'granite' if i%3==0 else 'slate',.032)
    finish()
    for family,roof,accent,lift in [('kiln','navy','vermilion',.414),('mist','lake','jade',.531),('ember','garnet','brass',.322)]:
        begin('roof_'+family,'坊舍')
        def skin(x,t,s):
            return V((x*(1-.136*t),3.746+1.99*t**1.64+lift*(abs(x)/5.417)**5*(1-t)**2,s*4.7*(1-t)))
        for s in [-1,1]:
            for j in range(7):
                t=j/7;u=(j+1)/7
                rows=[]
                for i in range(17):
                    x=5.465*(i/8-1);a=skin(x,t,s);b=skin(x,u,s);d=V((0,.152,0))
                    rows.append([a,b,b+d,a+d] if s<0 else [b,a,a+d,b+d])
                rings(rows,roof,smooth=False)
            for i in range(23):
                x=5.472*(i/11-1)
                path=[skin(x,t/8,s)+V((0,.162,0)) for t in range(9)]
                sweep(path,.073,roof if i not in [0,22] else accent,7)
                puff(path[0],(.083,.087,.047),'brass' if i%3==0 else 'copper',n=7,m=4)
            sweep([skin(5.477*(i/10-1),0,s)+V((0,.018,0)) for i in range(21)],.097,accent,8)
            for x in [-5.427,5.427]:
                p=skin(x,0,s)
                sweep([p,p+V((x*.044,.071,s*.194)),p+V((x*.063,.286,s*.234)),p+V((x*.067,.571,s*.213))],[.137,.125,.077,.009],'gold',8)
                band(p,p-V((0,.437,0)),.017,'brass',6)
                revolve([(-.628,.13),(-.589,.136),(-.441,.062),(-.403,.052)],'brass',p,n=9)
        sweep([(-5.116,6.524,0),(-5.052,6.123,0),(-4.677,5.978,0),(0,5.965,0),(4.677,5.978,0),(5.052,6.123,0),(5.116,6.524,0)],[.022,.143,.201,.177,.201,.143,.022],accent,10)
        for s in [-1,1]:
            # 山墙
            for j in range(7):
                t=(j+.318)/7;w=max(.128,4.61*(1-t**.611));x=(4.62+.099*(1-t))*s
                beam((x,3.79+t*1.91,-w),(x,3.79+t*1.91,w),.156,.285,'oak')
        finish()
    for color in ['silk','ribbon','indigo']:
        begin('eaves_'+color,'坊舍')
        for j in range(7):
            x=(j-3)*.531;h=.616+.106*cos(j+.617)
            rows=[]
            for k in range(5):
                a=k/4;y=3.19-h*a;z=3.986+.016*sin(j*2.412)+.07*a*a
                rows.append([(x-.253,y,z-.021),(x+.253,y,z-.021),(x+.253,y,z+.022),(x-.253,y,z+.022)])
            rings(rows,color,smooth=False,reverse=True)
            band((x-.25,3.255-h,z+.027),(x+.25,3.255-h,z+.027),.021,'mist',5)
            if j%2==1:bloom((x,3.192-.43*h,z+.023),.173,('mist','gold'))
        finish()
house()

def shelf_rocks():
    # 岩柱半径一米、高一米的局部归一化母件。刻蚀层、软硬层回缩与偏心沿高度变化。
    for name,steps,n,colors in [('stack',13,15,['ridge','oxide','band','ash']),('tower',17,11,['schist','granite','ridge','band']),('butte',9,13,['oxide','ridge','band','sand']),('spur',6,10,['granite','slate','ash','oxide']),('stack_far',6,8,['oxide','band','ridge','ash'])]:
        begin(name,'石庭')
        phase=rng.random()*tau
        def impact(a,h):
            return .976+.084*sin(a*3+phase+h*.299)+.073*cos(a*5-phase*.731+h*.11)+.038*sin(a*11-3*h)
        def ring(y,scale):
            row=[]
            for i in range(n):
                a=tau*i/n;v=scale*impact(a,y)
                row.append((v*cos(a)+.094*sin(y*5+phase),y+.012*cos(3*a+y*5)+.011*sin(a+phase),v*sin(a)+.131*sin(y*3+phase)))
            return row
        w=1.166
        for j in range(steps):
            q=j/steps;u=(j+1)/steps;h=(1.05/steps);y=1.05*q-.05
            v=1.101-.543*u+.113*sin(8*u+phase)+rng.uniform(-.046,.046)
            if name=='butte':v+=.52*u**3
            if j==steps-1:v*=.853
            rings([ring(y,w),ring(y+h*.126,w+.029),ring(y+h*.236,w+.046),ring(y+h*.934,v+.024),ring(y+h,v)],colors[(0,1,0,2,1,3,0)[j%7]],smooth=False)
            w=v
        finish()
    for j in range(3):
        begin('talus_'+str(j),'石庭')
        def rough(p,a,i):return p*(1+.073*cos(a*3+j)*sin(i*1.1)+.04*cos(a*7+i))
        puff((0,.192,0),(.92,.638,.738),['ridge','granite','band'][j],(.031*j,.37*j,.193*j),9,5,power=.52,delta=rough)
        finish()
    begin('lotus','石庭')
    revolve([(-.334,.31),(-.292,.409),(-.191,.62),(-.164,.648),(-.16,.843),(-.048,.984),(.025,1.001),(.026,.894),(-.086,.708),(-.118,.328)],'lake',n=36,closed=True)
    for y,r in [(-.27,.468),(-.148,.854),(.022,.991)]:hoop((0,y,0),r,r,.019,'gold',n=36,m=6)
    for i in range(13):
        a=tau*i/13
        sweep([(r*cos(a),h,r*sin(a)) for r,h in [(.636,-.141),(.977,.031),(1.117,.241),(1.057,.411)]],[.081,.203,.149,.009],('gold' if i%2 else 'vermilion'),9,.386,(-sin(a),0,cos(a)))
        sweep([(r*cos(a),h,r*sin(a)) for r,h in [(.938,-.036),(1.047,.036),(1.17,.247),(1.063,.396)]],[.019,.023,.018,.006],'magma',6)
    puff((0,-.034,0),(.924,.085,.924),'honey',n=30,m=7)
    finish()
    begin('cascade','石庭')
    for k in range(7):
        sweep([(.131*(k-3)+.038*sin(j*.721+k),1-j*.101,.072*cos(k*7.6+j)*.474+.533*sqrt(j/10)) for j in range(11)],[.127-.045*sin(j*.35+k*.41) for j in range(11)],'water' if k%3 else 'spray',6,.374)
    finish()
    begin('reed','石庭')
    for j in range(11):
        a=j*tau/11;h=.461+rng.random()*.474;w=.32+rng.random()*.284
        sweep([(r*w*cos(a),y*h,r*w*sin(a)) for r,y in [(.13,-.092),(.339,.411),(.74,.82),(1,.972)]],[.029,.087,.062,.003],['mint','fern','tip','fern'][j%4],5,.276,(-sin(a),0,cos(a)))
        if j%4==0:
            q=(cos(a)*.241,h+.087,sin(a)*.241)
            sweep([(0,0,0),(.145*cos(a),.41,.145*sin(a)),q],[.012,.012,.006],'fern',5)
            bloom(q,.096,('petal','saffron'),rot=(.367,0,.23))
    finish()
    begin('fungus','石庭')
    for j in range(6):
        x=.323*cos(j*2.11);z=.27*sin(j*2.11);r=rng.uniform(.136,.33);h=r*1.48
        sweep([(x,-.053,z),(x*.917,h*.523,z),(x*1.12,h,z)],[.079,.043,.067],'mist',7)
        revolve([(h-.074,r*.561),(h,r),(h+.081,r*.793),(h+.129,r*.264)],'lip' if j%3 else 'gold',(x*1.12,0,z),8)
        hoop((x*1.12,h,z),r,r,.013,'magma',n=8,m=4)
    finish()
    begin('tree','石庭')
    sweep([(0,-.41,0),(-.172,1.102,0),(.35,2.536,.091),(.229,3.814,.05),(.826,4.224,-.87)],[.482,.335,.268,.153,.066],'bark',9)
    for i in range(9):
        a=tau*i/9;y=1.22+i*.278;d=1.687+.207*cos(i*7)-.047*i
        q=V((d*cos(a),y+1.36,d*sin(a)))
        sweep([(.094,y,0),(.627*cos(a),y+.637,.446*sin(a)),q-V((0,.492,0)),q],[.171,.127,.083,.042],'oak',7)
        for j in range(3):
            a1=a+(j-1)*.239;p=q+V((.512*cos(a1+j),.143*j,.55*sin(a1+j)))
            puff(p,(.944,.518,.677),['rust','petal','saffron','teak','caramel'][int((i+j)%5)],(.121,a1,.092),8,4,power=.751)
        sweep([(0,.237,0),(.595*cos(a),.084,.467*sin(a)),(cos(a),-.123,sin(a))],[.19,.124,.013],'bark',6)
    finish()
shelf_rocks()

def routes():
    begin('bridge','木石桥')
    # 每跨四米，两侧桥耳、排板、横梁和扶手。零点是板面中央。
    for j in range(8):
        z=-1.75+.5*j
        beam((-3.33,-.096,z),(3.33,-.096,z),.5,.192,['oak','pine','oak','umber','pine','oak','oak','pine'][j],.026)
        for s in [-1,1]:puff((s*2.64,.004,z),(.061,.01,.057),'brass',n=7,m=3)
    for s in [-1,1]:
        x=3.128*s
        beam((x,-.331,-2),(x,-.331,2),.541,.386,'umber')
        sweep([(x,-.519,-1.817),(x,1.231,-1.817)],[.161,.127],'vermilion',8)
        revolve([(1.134,.15),(1.219,.174),(1.31,.143),(1.398,.031)],'brass',(x,0,-1.817),9)
        for y in [.381,1.006]:sweep([(x,y,-2),(x,y,2)],.076 if y<.8 else .109,'oak',8)
        for z in [-.877,.984]:
            hoop((x,.676,z),.303,.294,.052,'brass',(0,0,pi/2),12,5)
            for sign in [-1,1]:
                beam((x,.359,z+sign*.254),(x,1.029,z+sign*.768),.068,.085,'pine')
    beam((-3.344,-.549,-1.813),(3.344,-.549,-1.813),.318,.324,'pine')
    finish()
    begin('brace','木石桥')
    for s in [-1,1]:
        x=s*2.448
        sweep([(x,-14.466,0),(x,-11.63,0),(x,-4.761,0),(x,-1.124,0),(x,-.412,0)],[.644,.53,.376,.412,.476],'granite',9,smooth=False)
        for j in [-1,1]:
            sweep([(x,-7.531,0),(x,-4.351,j*1.05),(x,-2.047,j*3.651),(x,-.486,j*8.441)],[.326,.309,.333,.243],'oak',8)
        for y in [-2.5,-3.2,-6.7,-8.11]:hoop((x,y,0),.487,.487,.069,'brass',n=10,m=5)
    beam((-3.444,-1.1,0),(3.444,-1.1,0),.724,.536,'umber')
    finish()
    begin('threshold','木石桥')
    # 终点软栅，中心可交互。开口时整件移除。
    for s in [-1,1]:
        x=5.61*s
        sweep([(x,-.071,0),(x,.342,0),(x,1.78,0)],[.23,.191,.139],'oak',9)
        puff((x,1.775,0),(.203,.194,.207),'brass',n=10,m=5)
    for y in [.76,1.41]:
        sweep([(x,y-.446*cos(pi*x/11.23),0) for x in [-5.61,-4,-2,0,2,4,5.61]],.041,'rope',7)
    for j in range(-4,5):
        x=1.119*j;y=1.411-.446*cos(pi*x/11.23)
        sweep([(x,y,0),(x-.049,y-.284,.047),(x+.054,y-.547,.091)],[.15,.204,.143],'ribbon' if j%2 else 'silk',6,.166)
        bloom((x,y-.199,.111),.116,('mist','honey'))
    finish()
    begin('chime','留迹')
    for x in [-.784,.784]:band((x,-.071,0),(x,2.141,0),.074,'pine')
    sweep([(-1.22,2.246,0),(-.757,2.121,0),(.734,2.167,0),(1.08,2.287,0)],[.046,.093,.089,.048],'oak')
    for j in range(5):
        x=.286*(j-2);d=.278+.148*sin(j*.99)
        band((x,2.162,0),(x,1.837-d,0),.013,'cord',5)
        revolve([(-.246,.141),(-.172,.118),(.018,.096),(.071,.043)],'jade' if j%2 else 'brass',(x,1.837-d,0),10)
        sweep([(x,1.594-d,0),(x,1.385-d,.025),(x+.069,1.176-d,.076)],[.032,.078,.061],'mist',5,.231)
    finish()
    begin('sled','留迹')
    for x in [-.487,.487]:
        sweep([(x,.082,-1.411),(x,.075,.798),(x,.154,1.008),(x,.447,1.303),(x,.623,1.39)],[.077,.077,.083,.076,.057],'pine',8)
    for j in range(7):beam((-.694,.221,j*.284-1.047),(.694,.221,j*.284-1.047),.268,.128,'oak')
    for j in range(7):puff((.334*cos(j*2.31),.472+.132*(j%3),.339*sin(j*2.31)),(.359,.259,.323),'soot' if j%2 else 'coal',n=8,m=4,power=.647)
    for z in [-.348,.348]:sweep([(-.668,.271,z),(-.492,.724,z),(.019,1.039,z),(.489,.763,z),(.668,.271,z)],.037,'rope',6)
    finish()
    begin('spout','留迹')
    revolve([(-.059,.501),(.112,.64),(.467,.691),(.493,.576),(.182,.502)],'ash',n=12,power=.638,closed=True)
    puff((0,.344,0),(.57,.061,.559),'water',n=15,m=5)
    sweep([(0,-.014,-.759),(0,1.306,-.792),(0,1.873,-.732)],[.161,.135,.161],'oak',8)
    band((0,1.493,-.913),(0,1.269,-.153),.103,'grain')
    sweep([(0,1.256,-.151),(.043,1.16,-.081),(.018,.963,0),(.036,.373,.026)],[.046,.036,.034,.06],'spray',7)
    finish()
    begin('tracks','留迹')
    for j in range(6):
        x=.223*(-1)**j+.098*sin(j);z=.427*(j-2.5)
        puff((x,.008,z),(.161,.013,.123),'clay',n=9,m=4)
        for s in [-1,0,1]:puff((x+.102*s,.009,z-.139+.024*abs(s)),(.041,.012,.075),'clay',(0,-s*.266,0),8,4)
    finish()
    begin('nest','留迹')
    for j in range(8):
        r=.34+.033*j
        hoop((0,.04+j*.054,0),r,r*.858,.054,'rope' if j%3 else 'grain',(.044*cos(j),0,.069*sin(j)),13,6)
    for j in range(3):puff((.24*cos(j*2.094),.296,.176*sin(j*2.094)),(.167,.227,.154),'cream' if j%2 else 'sky',(.24,.3,j*.38),11,6)
    finish()
    begin('potclip','留迹')
    for j in range(3):
        x=.397*cos(j*2.11);z=.36*sin(j*2.11)
        jar(x,0,z,[.764,1.004,.621][j],['vermilion','lake','celadon'][j])
        sweep([(x-.11,.214,z+.221),(x+.023,.323,z+.321),(x-.036,.429,z+.327),(x+.088,.575,z+.282)],[.018,.016,.02,.01],'gold',6)
    finish()
routes()
# 短时离散的火星和花瓣沿轴压薄，受光与其他器件一致。
for name,col,glow in [('petal','silk','gold'),('spark','core','honey')]:
    begin(name,'灯影')
    sweep([(0,0,0),(.018,.071,.01),(.016,.146,.041),(0,.174,.033)],[.003,.052,.044,.008],col,6,.25)
    sweep([(0,.013,.007),(.018,.067,.026),(.016,.136,.052)],[.002,.007,.002],glow,5)
    finish()
