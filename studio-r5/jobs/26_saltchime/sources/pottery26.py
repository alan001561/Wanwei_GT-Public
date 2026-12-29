"""器物库。所有高度均以承托面为零，按实物的制法生成器腹、束箍、绳结与釉边。"""
from stone26 import *
from delta26 import bloom,crystal,bedrock

def crock(o,p,scale=1.,tone='57928a',open_top=False,cloth='bd493c',n=18):
    s=scale
    profile=[(0,.28),(.06,.31),(.1,.29),(.19,.362),(.4,.459),(.62,.45),(.74,.397),(.83,.275),(.9,.256),(.932,.29),(.98,.293),(1.,.255),(.975,.226),(.78,.222),(.64,.28),(.61,0)]
    o.lathe(GLAZE,p,[(h*s,r*s) for h,r in profile],lambda j,i:mix(tone,'252c4d',.48 if j<4 or j>=12 else .06),n)
    for y,r,w,c in [(.1,.282,.022,'2f344a'),(.67,.43,.013,'d7cf9c'),(.72,.406,.012,'e4d8af'),(.94,.29,.021,'f2cc85')]:
        o.ring(GLAZE,tr(p,0,y*s),r*s,w*s,c,n,4)
    for d in [-1,1]:
        path=[tr(p,d*x*s,y*s) for x,y in [(.346,.765),(.482,.812),(.54,.762),(.535,.693),(.445,.61)]]
        o.tube(GLAZE,path,.04*s,tone,6)
    if not open_top:
        rows=[]
        for k,(h,r) in enumerate([(1.02,.0),(1.012,.28),(.93,.329),(.805,.369)]):
            rows.append([tr(p,(r+.018*cos(i*TAU/6)*k)*s*cos(i*TAU/24),s*(h+(.047*sin(i*1.32) if k==3 else .0)),(r+.018*cos(i*TAU/6)*k)*s*sin(i*TAU/24)) for i in range(24)])
        o.net(CLOTH,rows,lambda j,i: tint(cloth,.83+.18*cos(i*TAU/6)),True)
        o.ring(LACE,tr(p,0,.905*s),.33*s,.019*s,'e7bc71',n,5)
        for i in [-1,1]:
            o.tube(LACE,[tr(p,0,.91*s,.32*s),tr(p,i*.08*s,.86*s,.349*s),tr(p,i*.153*s,.71*s,.441*s)],.015*s,'f2cc87',4)

def crockery(art):
    for i,color in enumerate(['438482','ab704a','394869','ebc892']):
        o=art.make('26_jar%d'%i)
        crock(o,(0,0,0),tone=color,cloth=['c25040','6d3b39','c86a34','27475b'][i])
    p=art.make('26_pail')
    p.lathe(WOOD,(0,0,0),[(0,.26),(.12,.292),(.58,.345),(.6,.311),(.095,.235),(.09,0)],'a26642',18)
    for i in range(18):
        a=TAU*i/18
        p.tube(WOOD,[(.257*cos(a),.02,.257*sin(a)),(.349*cos(a),.58,.349*sin(a))],.0075,'5d3533',4)
    for y,rad in [(.09,.283),(.48,.337),(.56,.346)]:
        p.ring(BRASS,(0,y,0),rad,.019,'cc9550',18,6)
    p.tube(LACE,[(.334*cos(a),.48+.478*sin(a),0) for a in [pi*i/14 for i in range(15)]],.022,'b5884e',6)
    p.tube(WOOD,[(-.135,.95,0),(.135,.95,0)],.044,'632d29',8)

def leaf(o,p,v,width,tone='458466',dip=.12):
    right=unit(cross(v,(.03,1.,.1)))
    rows=[]
    for i in range(6):
        t=i/5
        mid=tr(lerp(p,add(p,v),t),0,dip*sin(pi*t))
        side=mul(right,width*(.02+sin(pi*t)**.75))
        rows.append([sub(mid,side),tr(mid,0,width*.24),add(mid,side)])
    o.net(LEAF,rows,lambda j,i:tint(tone,[.7,1.24,.94][i]*(.79+.27*j/5)),up=True)

def fruit(o,p,kind,scale=1.,yaw=0):
    s=scale
    if kind==0:
        # 霜瓜，深浅相间的八棱外皮、瓜蒂和一卷须。
        o.lathe(FRUIT,p,[(h*s,r*s) for h,r in [(0,.047),(.018,.124),(.107,.162),(.202,.142),(.244,.114),(.267,.047),(.25,0)]],lambda j,i: mix('5d9555','d5dd90',.35+.35*cos(pi*i)),16,yaw,1.13,flutes=8,groove=.045)
        o.tube(WOOD,[tr(p,0,.252*s),tr(p,.018*s,.304*s),tr(p,-.004*s,.34*s)],[.019*s,.016*s,.009*s],'876132',6)
        leaf(o,tr(p,0,.29*s),rotate((.14*s,-.05*s,0),yaw),.046*s,'64884b',.035*s)
    else:
        o.bead(FRUIT,tr(p,0,.105*s),(.111*s,.11*s,.108*s),lambda j,i:mix('99a747','edce77',j/5),10,5)
        o.tube(WOOD,[tr(p,0,.21*s),tr(p,-.015*s,.253*s)],[.009*s,.004*s],'71523a',4)
        leaf(o,tr(p,0,.22*s),rotate((-.09*s,-.04*s,.08*s),yaw),.032*s,'5d974d',.028*s)

def basket(o,p,scale,kind,seed):
    r=rnd(seed)
    s=scale
    o.lathe(LACE,p,[(h*s,w*s) for h,w in [(0,.395),(.024,.43),(.18,.505),(.32,.562),(.34,.527),(.115,.432),(.1,.0)]],'bea060',18)
    for i in range(6):
        o.ring(LACE,tr(p,0,(.055+i*.05)*s),s*(.45+i*.021),.013*s,'a56b38' if i%2 else 'dbc589',18,4)
    for i in range(18):
        a=TAU*i/18
        o.tube(WOOD,[tr(p,w*s*cos(a),h*s,w*s*sin(a)) for w,h in [(.398,.012),(.519,.209),(.557,.331)]],.012*s,'e5be79',4)
    for i in range(9 if not kind else 12):
        a=TAU*i/(6 if not kind else 8)
        lower=i<(6 if not kind else 8)
        d=(.336 if lower else .156)*s
        h=(.13 if lower else .336)*s
        fruit(o,tr(p,d*cos(a),h+(r.random()*.043)*s,d*sin(a)),kind,s*r.uniform(.85,1.12),r.random()*TAU)

def foods(art):
    for k in range(2):
        o=art.make('26_basket%d'%k)
        basket(o,(0,0,0),1.,k,620+k)
    for i in range(4):
        o=art.make('26_dish%d'%i)
        o.lathe(GLAZE,(0,0,0),[(0,.124),(.027,.157),(.034,.139),(.09,.223),(.112,.294),(.149,.34),(.163,.332),(.13,.289),(.076,.155),(.079,0)],'f6e8c1',24)
        for y,rad in [(.027,.146),(.114,.295),(.162,.331)]:
            o.ring(GLAZE,(0,y,0),rad,.006,'3a6872',24,4)
        # 盘底一汪清卤，瓷口用青釉点花。青梅有果沟，瓜片补出切面与浅色籽房。
        o.lathe(WELL,(0,.092,0),[(0,.189),(0,.107),(0,0)],'c08b55' if i%2 else 'bdc37a',24)
        for j in range(12):
            theta=TAU*j/12.
            pos=(.32*cos(theta),.157,.32*sin(theta))
            o.bead(GLAZE,pos,(.005,.004,.016),'548789',6,3,-theta)
        for j in range(7):
            a=TAU*j/6
            pos=(.167*cos(a),.097,.167*sin(a)) if j<6 else (0,.083,0)
            if i%2==1:
                o.bead(FRUIT,tr(pos,0,.071),(.072,.077,.072),['97a85a','c5a95b','e0b875','ee9853'][i],10,6)
                o.tube(FRUIT,[add(pos,rotate((.071*sin(t),.071+.076*cos(t),0),a))
                    for t in [pi*k/9 for k in range(8)]],.0036,'a56a38',4)
                o.tube(WOOD,[tr(pos,0,.142),tr(pos,.009,.171)],[.007,.004],'594734',4)
            else:
                arcs=[]
                for h,rad in [(0,.061),(.065,.079),(.079,.084)]:
                    arcs.append([add(pos,rotate((rad*cos(t),h,rad*sin(t)),-a)) for t in [pi*(j/7-.5) for j in range(8)]])
                o.net(FRUIT,arcs,'6e954f' if i==0 else '99b566')
                flesh='dfdf9b' if i==0 else 'f5dfaa'
                o.face(FRUIT,arcs[2],flesh,up=True)
                o.net(FRUIT,[[row[0],row[-1]] for row in arcs],flesh)
                for j in [-1,0,1]:
                    center=add(pos,rotate((.036-.007*abs(j),.081,j*.034),-a))
                    o.bead(FRUIT,center,(.014,.003,.006),'fff1bb',6,3,-a+j*.58)
            if i>=2:
                for k in range(4):
                    o.bead(PEARL,tr(pos,.03*cos(k*2.4),.142 if i%2 else .08,.037*sin(k*2.4)),.009,'f0f1d7',5,3)
            else:
                crystal(o,tr(pos,.012,.125 if i%2 else .067),.013,.035,(.002,.009),a,'f5eee1',4)
        leaf(o,(.01,.226 if i%2 else .168,0),(.163,.016,.028),.048,'74a445',.049)
        leaf(o,(-.012,.228 if i%2 else .168,0),(-.148,.014,.073),.044,'488454',.042)

def kettle(art):
    o=art.make('26_hearth')
    for i in range(3):
        y=i*.21
        for k in range(12):
            a=TAU*(k+.5*(i%2))/12
            if sin(a)>.68 and i<2: continue
            o.board(SLATE,(.813*cos(a),y,.813*sin(a)),(.415,.204,.35),tint('7e7581',.9+.18*cos(a*5)),pi/2-a,.039)
    o.block((0,0,0),.987,.63,16)
    o.lathe(SAND,(0,0,0),[(0,.7),(.072,.72),(.12,.0)],'4d3138',16)
    for i in range(4):
        o.tube(WOOD,[(-.38+i*.19,.114,.92),(-.08+i*.08,.174,.2)],.079,'582d2d',7)
    o=art.make('26_salt_pan')
    for d in [-1,1]:
        o.tube(BRASS,[(d*.85,.87,0),(d*1.04,1.08,0),(d*1.21,1.11,0),(d*1.24,.95,0),(d*.97,.92,0)],.038,'d3974d',7)
    o.lathe(BRASS,(0,0,0),[(.54,.0),(.54,.46),(.607,.648),(.75,.852),(.874,1.),(.94,1.04),(.954,1.002),(.816,.86),(.63,.52),(.594,0)],lambda j,i:['854438','66363b','865344','c78345','c48550','ebc77e','eed19b','985d44','5e4250','48383c'][j],32)
    o.ring(BRASS,(0,.94,0),1.035,.021,'f6c587',32,6)
    o=art.make('26_pan_liquid')
    o.lathe(WELL,(0,.82,0),[(0,.85),(0,0)],'7cafaa',22)
    for i in range(3):
        o.ring(FOAM,(0,.823+i*.001,0),.28+i*.24,.011,'bbd7ca',19,4)
    o=art.make('26_pan_salt')
    o.lathe(PEARL,(0,.711,0),[(0,.72),(.12,.597),(.21,.36),(.245,.17),(.266,0)],'e7e6cb',22)
    r=rnd(61)
    for i in range(24):
        a=TAU*r.random()
        d=r.uniform(.01,.558)
        crystal(o,(d*cos(a),.916-d*.21,d*sin(a)),.05,.118,(.018,-.012),a,'eae6dc',4)
    for i in [0,1]:
        o=art.make('26_fire%d'%i)
        for j in range(10+8*i):
            a=TAU*j/12
            p=(r.uniform(.24,.49)*cos(a),.11,r.uniform(.26,.47)*sin(a)+.31)
            s=r.uniform(.19,.3)*(.93+.49*i)
            o.lathe(FLAME,p,[(.01,.07),(.08,.125),(.19,.07),(s,.004)],lambda t,k: ['f26921','ffca5e','ffc653','d95419'][t],7,drift=(.23*sin(a),.14*cos(a)))
        for j in range(16):
            o.bead(EMBER,(r.uniform(-.46,.46),.155,r.uniform(.59,.806)),(.05,.025,.046),'f27832',5,3)
    vapor=art.make('26_simmer')
    for j in range(7):
        a=TAU*j/7
        rows=[]
        for k in range(11):
            y=k/10
            w=.032+.113*y
            c=(.39*cos(a)+.09*sin(5*y+j),y*(1.2+.46*sin(a*2)),.39*sin(a)+.07*cos(4*y+j))
            rows.append([tr(c,-w),tr(c,w)])
        vapor.net(STEAM,rows,'e3f0e8')

def build(art):
    crockery(art)
    foods(art)
    kettle(art)
