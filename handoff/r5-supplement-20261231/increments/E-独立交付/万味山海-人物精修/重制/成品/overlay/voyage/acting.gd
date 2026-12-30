extends RefCounted
## Body language and facial timing for each visitor. No audio track is assumed.
# Eye height, gesture tempo, preferred lean, smile, nod, resting mouth gap (cm), free wrist.
const ROLES={
    "zongzi":[1.680,.96,-.77,.82,.88,0.07,"L"],"guihua":[1.585,.88,.87,1.03,.74,0.09,""],
    "tanghulu":[1.530,1.19,-1.,1.13,1.12,0.83,"R"],"youtiao":[1.640,1.11,1.,1.,.96,1.02,"L"],
    "hongshu":[1.572,1.06,-.76,1.06,1.11,0.4,"L"],"guokui":[1.755,.84,.44,.66,1.06,0.02,""],
    "lvdou":[1.536,.92,-.58,.89,.74,0.07,""],"taohua":[1.500,1.04,1.,1.07,.81,0.21,""],
    "ciba":[1.475,1.08,.66,1.03,.93,0.51,""],"tangyuan":[1.458,.95,-.91,1.,.86,0.09,"L"],
    "hetao":[1.666,.89,.51,.78,.87,0.11,"R"],"xueli":[1.625,.85,-.81,.93,.72,0.035,"R"],
    "tuanzi":[1.397,1.22,.89,1.18,1.17,0.62,"L"],"tangou":[1.564,.97,-.95,.99,.8,0.33,"L"]}
var rate:=1.
var side:=1.
var warmth:=1.
var energy:=1.
var eye_height:=1.55
var resting:=0.
var wrist:=-1
var lower:=-1
var upper:=-1
var brow:=-1
var smile_l:=-1
var smile_r:=-1
var phase:=0.
var seen_at:=-90.
var engaged:=false
var last_line:=""
var beats:Array[Vector3]=[]
var pauses:Array[float]=[]
var word:=0.
var beat:=0.
var nod:=0.
var tip:=0.
var turn:=0.
var grin:=0.
var raise_brow:=0.
var wave:=0.
var lean:=0.
var glance:=Vector2.ZERO
var action:=0.

func setup(rig:Skeleton3D,id:String) -> void:
    var who:="tanghulu" if id.begins_with("tanghulu") else id
    var row:Array=ROLES[who]
    eye_height=row[0]
    rate=row[1]
    side=row[2]
    warmth=row[3]
    energy=row[4]
    resting=row[5]
    if row[6]!="": wrist=rig.find_bone("hand."+str(row[6]))
    lower=rig.find_bone("SpeakLower")
    upper=rig.find_bone("SpeakUpper")
    brow=rig.find_bone("WarmBrow")
    smile_l=rig.find_bone("GrinL")
    smile_r=rig.find_bone("GrinR")
    phase=float(posmod(who.hash(),137))*.059

func pulse(x:float,a:float,b:float,c:float,d:float) -> float:
    return smoothstep(a,b,x)*(1.-smoothstep(c,d,x))

func phrase(text:String) -> void:
    last_line=text
    beats.clear()
    pauses.clear()
    var p:=0.
    for i in text.length():
        var ch:=text.substr(i,1)
        if ch in "，。！？、…· ":
            if i<text.length()-1:
                pauses.append(p)
                p+=1.58
            continue
        var length:=.87+.092*float((text.unicode_at(i)+i)%5)
        var amount:=.47+.1*float((text.unicode_at(i)+i*7)%5)
        if ch in "啊家花海开来糕到好笑拿看糖大靠船潮再": amount=1.
        if ch in "不片半么没米面闭蜜吧碰别美梅": amount=.33
        if ch in "一你里心细时叶听": amount=.48
        beats.append(Vector3(p,length,amount))
        p+=length
    var sec:=minf(3.24/maxf(.1,p),.207/rate)
    for k in beats.size():
        var item:=beats[k]
        beats[k]=Vector3(.33+item.x*sec,item.y*sec,item.z)
    for k in pauses.size(): pauses[k]=.33+pauses[k]*sec

func update(dt:float,clock:float,attention:float,reply:float,text:String) -> void:
    if attention>.56 and not engaged:
        engaged=true
        seen_at=clock
    elif attention<.18: engaged=false
    if text!=last_line and reply>=0.: phrase(text)
    var t:=(clock-seen_at)*rate
    var arrive:=pulse(t,.015,.23,.33,.82)*attention
    var welcome:=pulse(t,.11,.5,.91,1.68)*attention
    var talk:=pulse(reply,.02,.32,3.34,4.09) if reply>=0. else 0.
    var begin:=pulse(reply,.05,.25,.31,.58)
    var answer:=pulse(reply,.53,.83,.95,1.35)
    var phrase_end:=0.
    var aperture:=0.
    if reply>=0.:
        for unit in beats:
            var u:=(reply-unit.x)/unit.y
            if u>=-.16 and u<1.14:
                aperture=maxf(aperture,unit.z*pulse(u,-.16,.38,.51,1.14))
        for rest in pauses: phrase_end=maxf(phrase_end,pulse(reply-rest,-.09,.12,.17,.45))
    var finish:=pulse(reply,2.34,2.72,2.82,3.22)
    var idle:=fposmod(clock*rate+phase,8.34)
    var away:=pulse(idle,.78,.90,1.31,1.52)-.62*pulse(idle,5.07,5.20,5.51,5.71)
    var watch:=pulse(idle,.9,1.22,1.40,1.95)-.57*pulse(idle,5.15,5.37,5.56,6.05)
    var free:=(1.-talk)*(1.-.68*attention)*(1.-welcome)
    var smile:=pulse(idle,2.33,2.96,3.38,4.28)
    var mood:=pulse(idle,3.93,4.55,5.,5.69)
    var mix_fast:=1.-exp(-maxf(dt,.0001)*15.5)
    var mix_slow:=1.-exp(-maxf(dt,.0001)*8.2)
    word=lerpf(word,aperture,1.-exp(-maxf(dt,.0001)*34.))
    action=lerpf(action,talk,mix_fast)
    glance=glance.lerp(Vector2(side*(.31*away*free-.143*phrase_end+.058*answer),-.093*absf(away)*free-.068*phrase_end),mix_fast)
    turn=lerpf(turn,side*(.157*watch*free-.059*phrase_end+.046*finish),mix_slow)
    beat=lerpf(beat,arrive,mix_fast)
    nod=lerpf(nod,energy*(-.066*arrive+.072*welcome+.078*begin-.064*answer+.10*phrase_end+.069*finish+.045*absf(watch)*free),mix_fast)
    tip=lerpf(tip,side*(.076*welcome-.123*answer+.085*phrase_end+.067*finish+.058*mood*(1.-talk)),mix_slow)
    lean=lerpf(lean,energy*(.033*welcome+.037*answer+.026*finish+.013*smile),mix_slow)
    grin=lerpf(grin,warmth*(.18*attention+.46*welcome+.45*smile*(1.-talk)+.19*talk+.48*finish),mix_slow)
    raise_brow=lerpf(raise_brow,.89*arrive-.21*welcome+.50*phrase_end+.33*finish+.28*mood+.22*aperture,mix_fast)
    wave=lerpf(wave,energy*pulse(reply,.50,.80,1.28,1.62)*sin((reply-.72)*rate*12.5)*.148,mix_fast)

func face(rig:Skeleton3D,strength:float) -> void:
    if lower<0 or upper<0: return
    # Existing animated smile and lid tracks remain intact. The two new offsets move the lips and inner sheet together.
    var room:=clampf(resting*.01,.0,.0105)
    var gap:=(word*(.0084+room*.18)-room*.71*action)*strength
    rig.set_bone_pose_position(lower,Vector3(0.,-gap*1.51,-gap*.17))
    rig.set_bone_pose_position(upper,Vector3(0.,gap*.38,gap*.079))
    var lift:=grin*strength
    for i in [smile_l,smile_r]:
        if i<0: continue
        var sign_x:=1. if i==smile_l else -1.
        var original:=rig.get_bone_pose_position(i)
        var add:=minf(maxf(.0,.014-original.y),lift*(1.+side*sign_x*.2)*.011)
        rig.set_bone_pose_position(i,original+Vector3(sign_x*.39*add,add,0.))
    if brow>=0:
        var p:=rig.get_bone_pose_position(brow)
        p.y=clampf(p.y+raise_brow*.0058*strength,-.0018,.0071)
        rig.set_bone_pose_position(brow,p)
