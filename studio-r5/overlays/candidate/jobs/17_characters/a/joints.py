"""关节布置、握把约束、逐骨局部动画。"""
from loom import *

def arm(c,s):
    shoulder=V((s*pick(c,18.3,17.25,21.25,18),0,136))
    if s<0:
        elbow=V(pick(c,(-29,-8,111),(-28,8,112),(-34,9,110),(-28,6,111)))
        palm=V(pick(c,(-34,-17.8,87),(-26,27,92),(-33,30,89),(-34,24,92)))
    else:
        elbow=V(pick(c,(29,3,111),(28,2,112),(32,7,110),(27,-1,111)))
        palm=V(pick(c,(34,11,86),(39,12,90),(17,30,102),(30,8,86)))
    wrist=palm+(elbow-palm).normalized()*(8 if c==G else 6.7)
    return shoulder,elbow,wrist,palm

def shaft(c):
    return V(pick(c,(1,-.116,.607),(1,.023,.747),(1,0,.26),(1,.043,-.47))).normalized()

def leg(c,s):
    spacing=pick(c,17.3,10.1,19.2,14.8)
    depth=pick(c,2*s,-7*s,2.5*s,5*s)
    return V((s*(10 if c==G else 8.66),0,86)),V((s*(spacing*.83+(3 if c==G else 0)),depth*.69+3,49)),V((spacing*s,depth,10))

def spine(p):
    if p.z<112: return W('pelvis','spine',smooth((p.z-96)/14))
    return W('spine','chest',smooth((p.z-112)/13))

def create(c):
    data=bpy.data.armatures.new(c+'_skeleton')
    rig=bpy.data.objects.new(c+'_rig',data)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active=rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    def b(name,p,q,parent=None):
        joint=data.edit_bones.new(name)
        joint.head=Q(p)*size(c)
        joint.tail=Q(q)*size(c)
        if parent:
            joint.parent=data.edit_bones[parent]
    b('root',(0,0,0),(0,0,14))
    b('pelvis',(0,0,86),(0,0,101),'root')
    b('spine',(0,0,101),(0,0,116),'pelvis')
    b('chest',(0,0,116),(0,0,139),'spine')
    b('neck',(0,0,139),(0,0,150),'chest')
    b('head',(0,0,150),(0,0,173),'neck')
    import expressions
    expressions.joints(b,160.)
    b('mantle',(0,-9,137),(0,-19,90),'chest')
    b('hem',(0,0,98),(0,0,65),'pelvis')
    for s in [-1,1]:
        a,e,w,p=arm(c,s)
        k=side(s)
        b('shoulder'+k,(s*5,0,136),a,'chest')
        b('upper'+k,a,e,'shoulder'+k)
        b('elbow'+k,e,w,'upper'+k)
        b('hand'+k,w,p,'elbow'+k)
        q,r,t=leg(c,s)
        b('thigh'+k,q,r,'pelvis')
        b('calf'+k,r,t,'thigh'+k)
        b('foot'+k,t,t+V((s*2.3,14,-7)),'calf'+k)
        b('charm'+k,(12*s,10,98),(20*s,12,75),'pelvis')
        if c==Y: b('braid'+k,(9*s,-2,158),(20*s,-4,149),'head')
        if s<0: b('utensil',p,p+shaft(c)*24,'hand.R')
    if c==ZG:
        b('ponytail',(0,-8,173),(21,-21,157),'head')
        b('tail_tip',(21,-21,157),(41,-26,125),'ponytail')
    bpy.ops.object.mode_set(mode='OBJECT')
    data.display_type='STICK'
    return rig

def motion(rig,c):
    import expressions
    scene=bpy.context.scene
    rig.animation_data_create()
    bones=rig.pose.bones
    basis={b.name:b.bone.matrix_local.to_quaternion() for b in bones}
    def angle(name,x=0,y=0,z=0):
        q=basis[name]
        bones[name].rotation_quaternion=q.inverted()@Quaternion(Z,radians(z))@Quaternion(D,radians(y))@Quaternion(X,radians(x))@q
    for title,frames in [('idle',96),('greet',64)]:
        action=bpy.data.actions.new(title)
        action.use_fake_user=True
        action.use_cyclic=title=='idle'
        rig.animation_data.action=action
        for i in range(0,frames+1,2):
            expressions.animate(rig,size(c),i+1,pick(c,48,30,62,38) if title=='idle' else pick(c,18,12,22,16))
            t=i/frames
            a=tau*t
            inhale=.5-.5*cos(a)
            breath=sin(a)
            salute=smooth(t/.34)*smooth((1-t)/.33) if title=='greet' else 0
            wave=sin(3*a+.43)*salute
            bow=salute*(.68+.32*cos(a*2))
            swing=salute*(1-.18*sin(a*1.7))
            angle('spine',.82*breath+pick(c,3,4.6,7.11,2.65)*bow,.63*breath,1.53*inhale+pick(c,-4,5,1,-6)*salute)
            angle('chest',-.98*inhale+pick(c,1,2,3,1.32)*bow,-.54*breath,-.77*breath)
            angle('neck',.42*inhale+3*bow,.83*breath,-1.17*breath)
            angle('head',-.981*inhale+pick(c,6,8.2,10,7.51)*bow,
                  1.46*breath+pick(c,6,-6,1.5,-3.15)*salute,3.31*breath+pick(c,7,-8,1,8)*salute)
            angle('hem',.51*breath,1.03*breath+2.34*salute,1.52*inhale)
            angle('mantle',-1.85*inhale-2.94*swing,2.1*breath,1.47*breath+3.1*wave)
            for s in [-1,1]:
                k=side(s)
                angle('charm'+k,1.34*breath+s*1.7*wave,-s*(1.63*inhale+2.26*swing),s*3*breath)
                if c==Y: angle('braid'+k,3*breath,s*5.41*inhale+s*5.21*wave,s*2.43*breath)
            if c==ZG:
                angle('ponytail',-1.32*inhale,2.32*breath-2.55*salute,2*inhale+3*wave)
                angle('tail_tip',-2.62*breath,-2.69*inhale-3.16*wave,4.21*breath)
            if c!=G:
                h=pick(c,1,.57,0,.82)
                angle('upper.L',-15.31*swing*h-1.17*breath,-pick(c,21,29,0,11)*swing-1.21*inhale,-5*swing)
                angle('elbow.L',-pick(c,95,48,0,79)*swing-.97*inhale,1.76*wave,3*salute)
                angle('hand.L',-9*swing,13.14*wave,15.31*wave*h)
                angle('upper.R',-.38*breath,.57*inhale)
                angle('utensil',0,-1.43*breath-3.61*salute,.631*inhale)
            for b in bones:
                if b.name not in ('root','pelvis') and not b.name.startswith(('thigh','calf','foot')):
                    b.keyframe_insert(data_path="rotation_quaternion",frame=i+1,group=b.name)
        rig.animation_data.action=None
    rig.animation_data.action=bpy.data.actions['idle']
    scene.frame_set(1)
