"""留火渡的四秒手艺。造型空间以厘米计，导出前求解左右手、手腕与道具。"""
import bpy, math
from math import radians, sin, cos, pi, tau, sqrt
from mathutils import Vector as V, Quaternion
X,D,Z=V((1,0,0)),V((0,1,0)),V((0,0,1))

# 手掌中心、器具长轴。镜头看去，执刀的右手位于画面左方。
STANCES={
    'mixian': ((-30,35,114),(.745,.567,-.349)),
    'xiaolong': ((-28,33,109),(.846,.532,.022)),
    'naidou': ((29,32,104),(-.875,.478,.031)),
    'outang': ((29,32,103),(-.851,.519,-.064)),
    'yuebing': ((-28,32,112),(.879,.471,.021)),
}
HANDS={
    'daoxiao': ((-26,28,122),(13,37,107),(.849,.508,-.016)),
    'yuwan': ((-26,31,119),(15,36,122),(.851,.51,.044)),
}

def shape_c(c,role):
    h,axis=STANCES[role];c.hand=V(h);c.axis=V(axis).normalized()

def shape_b(rig,clothing,role):
    def newshaft(g):
        p=V((-7.,38,106 if role=='mapo' else 104))
        a=V((1,.065,.105 if role=='mapo' else -.098)).normalized()
        return p,a,a.cross(D)
    rig.shaft=clothing.shaft=newshaft

def shape_a(joints,arms,role):
    from visage import complexion
    from loom import blend
    right,left,direction=HANDS[role]
    def shaft(c):return V(direction).normalized()
    def arm(c,s):
        a=V((s*(21.25 if role=='daoxiao' else 18),0,136))
        e=V(((s*32 if role=='daoxiao' else s*29),7 if s<0 else 11,109 if s<0 else 111))
        p=V(right if s<0 else left)
        w=p+(e-p).normalized()*(7.4 if role=='daoxiao' else 6.9)
        return a,e,w,p
    joints.arm=arms.arm=arm
    joints.shaft=arms.shaft=shaft
    old=arms.fingers
    def fingers(g,s):
        if s<0:return old(g,s)
        a,e,w,p=arm(g.c,s)
        g.bone='hand.L';skin=complexion(g.c);warm=blend(skin,'ff9787',.36)
        def tip(pts,r,nail):
            pts=[p+V(v) for v in pts]
            g.stroke(pts,lambda t:r*(1-.33*t*t),skin,'skin',10,17)
            g.gem(pts[-1],r*.68,warm,'skin',12,7)
            g.gem(pts[-1]+V(nail),(.55,.18,.76),blend(skin,'fff6df',.47),'skin',9,5)
        if role=='daoxiao':
            # 手掌向上，四指承住面板底部，拇指扣住近端。面板下的浅木梁压在掌心。
            g.stroke([w+(e-w).normalized(),w,p+X*1.4,p-X*1.35],3.7,skin,'skin',14,13,aspect=.79)
            g.gem(p,(5.1,4.64,2.24),skin,'skin',18,11)
            for i in range(4):
                d=-2.7+1.75*i;reach=[9.32,10.04,9.51,8.55][i]
                tip([(-.64,d,-.31),(-4.33,d*1.04,.83),(-reach+2.2,d*1.08,1.47),(-reach,d*1.08,2.96)],1.03,(-.03,.38,.22))
            tip([(1,-1,.5),(3.56,1.1,1.01),(4.65,3.61,2.),(2.3,5.36,3.24)],1.36,(0,.6,.2))
            g.rod(p-X*4+Z*2.31,p-X*4+Z*3.68,7.02,'9a5934','silk',32)
            board=p-X*3.31+Z*3.74
            g.rod(board-Z*.57,board+Z*.88,14.55,'9d5129','silk',56,aspect=.761,hint=X)
            g.rod(board+Z*.83,board+Z*1.19,14.29,'dfaa63','silk',56,aspect=.761,hint=X)
            g.loop(board+Z*1.24,13.68,10.14,.275,'774226','silk',k=48)
            dough=board+Z*4.54
            g.gem(dough,(12.13,9.431,5.87),'ffe8bb','silk',46,20)
            for i in range(3):
                d=(i-1)*2.83
                path=[]
                for t in range(16):
                    x=(t-7.5)*.93;z=5.86*sqrt(max(.01,1-(x/12.14)**2-(d/9.43)**2))
                    path.append(dough+V((x,d,z)))
                g.line(path,.164,'e6bf8b','silk',7)
        else:
            # 虎口向上，食指和拇指之间给鱼浆留出收口。鱼丸由运行时单独承接。
            g.stroke([w+(e-w).normalized(),w,p-X*.81-Z*1.39,p-X*1.21+Z*1.98],3.05,skin,'skin',15,13)
            g.gem(p,(4.2,3.75,4.41),skin,'skin',20,11)
            for i in range(4):
                z=3.53-i*1.894;d=1-i*.072
                tip([(1.03,1.66,z*.79),(-1.25,3.45*d,z),(-4.15,3.76*d,z+.23),(-6.31,2.64*d,z+.13),(-6.67,.59*d,z-.08)],1.12-i*.042,(-.44,.26,.09))
            tip([(2,-2,-1),(-.41,-3.81,1.6),(-3.03,-3.15,3.01),(-5.21,-1.22,3.62),(-5.64,-.26,4.3)],1.48,(-.21,.57,.16))
            g.gem(p+V((-3.18,.35,3.29)),(2.06,1.92,1.96),'fff3d8','silk',18,9)
    arms.fingers=fingers

def ease(x):
    u=max(0.,min(1.,x));return u*u*(3-2*u)

def pose(t,keys):
    if t<=keys[0][0]:return V(keys[0][1:])
    for prev,nxt in zip(keys,keys[1:]):
        if t<=nxt[0]:return V(prev[1:]).lerp(V(nxt[1:]),ease((t-prev[0])/(nxt[0]-prev[0])))
    return V(keys[-1][1:])

def cooking(rig,role,group,grip,height):
    bones=rig.pose.bones;anim=rig.animation_data;saved=anim.action
    anim.action=None
    act=bpy.data.actions.new('cook');act.use_fake_user=True;act.use_cyclic=True;anim.action=act
    for p in bones:
        p.rotation_mode='QUATERNION';p.rotation_quaternion=Quaternion();p.location=(0,0,0);p.scale=(1,1,1)
    inv={k:b.bone.matrix_local.to_quaternion().inverted() for k,b in bones.items()}
    origin={k:b.bone.head_local.copy() for k,b in bones.items()}
    def turn(x=0,y=0,z=0):return Quaternion(Z,radians(z))@Quaternion(D,radians(y))@Quaternion(X,radians(x))
    def key(k,q):
        b=bones[k];m=inv[k];q=m@q@m.inverted()
        if q.dot(b.rotation_quaternion)<0:q.negate()
        b.rotation_quaternion=q;b.keyframe_insert(data_path='rotation_quaternion',frame=frame,group=k)
    def to(p):return V((p[0],-p[1],p[2]))*.01*height
    worst=0.
    def reach(s,point,q=Quaternion()):
        nonlocal worst
        suf='.L' if s>0 else '.R';A=('upper' if group=='a' else 'arm')+suf;B=('elbow' if group=='a' else 'forearm')+suf;H='hand'+suf
        a,e,w=origin[A],origin[B],origin[H];h=bones[H].bone.tail_local.copy();l1=(e-a).length;l2=(w-e).length
        start=root_at+trunk@(a-origin['chest'])
        target=to(point)-q@(h-w);line=target-start;length=line.length;d=max(abs(l1-l2)+.0001,min(l1+l2-.0001,length))
        worst=max(worst,abs(d-length)*100)
        v=line.normalized();pole=trunk@(e-a);hint=(pole-v*pole.dot(v)).normalized();k=(l1*l1-l2*l2+d*d)/(2*d)
        elbow=start+v*k+hint*sqrt(max(0,l1*l1-k*k));q1=(e-a).rotation_difference(elbow-start);q2=(w-e).rotation_difference(start+v*d-elbow)
        key(A,trunk.inverted()@q1);key(B,q1.inverted()@q2);key(H,q2.inverted()@q)
    for frame in range(97):
        t=frame/24;u=t*tau/4;lift=.5-.5*cos(u);roll=sin(u*2)*lift
        bend=2.32*lift;twist=2.02*roll
        if role=='daoxiao':bend=1.39*lift;twist=.82*roll
        if role=='mapo':twist=11.28*sin(u)*lift
        if role=='chaotang':twist=-6.32*lift+2.66*roll
        spine=turn(bend,.82*roll,twist*.31);chest=turn(bend*.49,-.39*roll,twist*.69)
        trunk=spine@chest;root_at=origin['spine']+spine@(origin['chest']-origin['spine'])
        key('spine',spine);key('chest',chest);key('head',turn(7.8*lift,-2.64*roll,-5.33*lift*grip))
        if group=='b':
            angle=(-3.8*lift+3.91*roll if role=='mapo' else -15*lift+1.4*roll)
            for item in ('arm.L','arm.R','staff'):key(item,turn(angle))
        elif role=='daoxiao':
            # 两下紧，一下留白。托面手的目标在世界中保持不动。
            reach(1,HANDS[role][1]);h=V(HANDS[role][0]);tilt=0.
            for at in (.72,1.37,2.85):
                if at-.43<=t<=at+.46:
                    h=pose(t,[(at-.43,-26,28,122),(at-.22,-19.75,22.71,121.79),(at,-10.08,31.16,121.96),(at+.094,-9.8,34,125.1),(at+.42,-26,28,122)])
                    tilt=5.15*ease((t-at+.11)/.12)*ease((at+.41-t)/.3)
            reach(-1,h,turn(-tilt))
        elif role=='yuwan':
            squeeze=0.;h=V(HANDS[role][0]);pitch=0.
            for at in (.81,2.56):
                if at-.64<=t<=at+1.04:
                    squeeze=ease((t-at+.64)/.54)*ease((at+.41-t)/.39)
                    h=pose(t,[(at-.64,-26,31,119),(at-.18,-20,32.6,124.5),(at+.05,-16.15,31.5,124.6),(at+.43,-19,39.2,117.85),(at+.68,-21,39.62,114),(at+1.04,-26,31,119)])
                    pitch=32*ease((t-at-.35)/.32)*ease((at+1.02-t)/.3)
            reach(-1,h,turn(pitch));reach(1,V(HANDS[role][1])+V((-1.16*squeeze,1.74*squeeze,1.14*squeeze)),turn(0,-7.61*squeeze))
        elif role=='mixian':
            h=pose(t,[(0,-30,35,114),(.46,-43,37,110.5),(.737,-44,38,111.3),(1.36,-37,36.7,133.81),(2.03,-27,37,141.13),(2.59,-16,39,132.7),(3.06,-11.5,43.1,114.93),(3.36,-11,42.4,116),(4,-30,35,114)])
            reach(-1,h);key('arm.L',turn(-7.15*lift,-4.61*lift,-1.2*roll));key('forearm.L',turn(-15.53*lift,8*lift,0))
        else:
            h=V(STANCES[role][0]);pitch=0.;yaw=0.
            if role=='xiaolong':h+=V((4*lift,6.84*lift,9.3*lift));pitch=3*lift
            if role=='outang':h+=V((5.13*roll,8.71*lift,17.64*lift));pitch=11.87*lift;yaw=-4.3*roll
            if role in ('naidou','yuebing'):
                hit=1.29 if role=='naidou' else 1.63
                push=ease((t-.26)/.58)*ease((3.96-t)/.56)
                press=ease((t-hit+.233)/.22)*ease((hit+.313-t)/.29)
                reveal=ease((t-hit-.12)/.71)*ease((3.97-t)/.75)
                h+=V((4.1*roll,5.1*push,3*push-7.2*press+8.03*reveal));pitch=15.89*reveal;yaw=4.61*roll
            reach(grip,h,turn(pitch,0,yaw));s='.L' if grip<0 else '.R';key('arm'+s,turn(-6*lift,3.61*grip*lift,-3*roll));key('forearm'+s,turn(-17*lift,-8*grip*lift))
    anim.action=saved;bpy.context.scene.frame_set(1)
    print('COOK TARGET RESIDUAL cm',role,round(worst,4),flush=True)
