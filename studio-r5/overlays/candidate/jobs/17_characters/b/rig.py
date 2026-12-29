from atelier import *
import expressions
from mathutils import Euler

def shaft(g):
    slope=g.choose(29,-34,31,28)*pi/180
    a=X*cos(slope)+Z*sin(slope)
    p=V((0,g.choose(29.8,32.8,32,30.6),g.choose(95,105.3,95.2,98.4)))
    return p,a,a.cross(D)

def joints(g,s):
    p,a,b=shaft(g)
    top=a.z*s>0
    distance=g.choose(24,22,25,21) if top else g.choose(31,23,32,32)
    grip=p+a*(distance*s)
    across=b*(-1 if top else 1)
    wrist=grip-D*5.32+across*3.91+X*1.4*s
    elbow=V(((28.34 if top else 23.56)*s,6.72 if top else 9.12,103.61 if top else 102.3))
    shoulder=V((15.35*s,0,127.1))
    return shoulder,elbow,wrist,grip,across

def fingers(g,s):
    _,_,w,p,v=joints(g,s)
    a=shaft(g)[1]*s
    for j,name in enumerate(('index','middle','ring','little')):
        start=p+a*((j-1.5)*1.645)
        points=[start+v*x+D*y for x,y in [(2.87,-.87),(2.63,.65),(1.79,1.78),
            (.14,2.26),(-1.31,2),(-2.09,1.22),(-2.24,.09),(-1.71,-1.28)]]
        if j==3: points.pop()
        yield name,points
    yield 'thumb',[w-a*1.12,p+v*.86-D*2.64-a*2.33,p-D*2.17-a*3.32-v*.74,
              p-D*1.33-a*3.93-v*1.83,p-D*.19-a*3.6-v*2.68,p+D*.86-a*2.72-v*3.03]

def leg(g,s):
    x,off,k=g.choose((7.26,3.2,6.84),(8.43,-3.41,6.29),(6.98,2.88,6.16),(6.94,-3.91,6.45))
    return V((8.35*s,0,81)),V((k*s,1.45+off*.5*s,47.41)),V((x*s,-1.56+off*s,9.7))

def build(g):
    data=bpy.data.armatures.new('Festival')
    arm=bpy.data.objects.new(g.kind+'_rig',data)
    bpy.context.collection.objects.link(arm)
    bpy.context.view_layer.objects.active=arm
    arm.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    def bone(name,start,end,parent=''):
        b=data.edit_bones.new(name)
        b.head,b.tail=Q(start)*g.scale,Q(end)*g.scale
        if parent: b.parent=data.edit_bones[parent]
    bone('root',(0,0,0),(0,0,14))
    bone('hips',(0,0,81),(0,0,96),'root')
    bone('spine',(0,0,96),(0,0,111),'hips')
    bone('chest',(0,0,111),(0,0,130),'spine')
    bone('neck',(0,0,130),(0,0,139),'chest')
    bone('head',(0,0,139),(0,0,158),'neck')
    expressions.joints(bone,146.)
    bone('skirt',(0,0,96),(0,0,67),'hips')
    bone('staff',(0,0,127.1),shaft(g)[0],'chest')
    for s in (-1,1):
        t=side(s)
        a,b,c,d,v=joints(g,s)
        bone('clavicle'+t,(5*s,0,128),a,'chest')
        bone('arm'+t,a,b,'clavicle'+t)
        bone('forearm'+t,b,c,'arm'+t)
        bone('hand'+t,c,d,'forearm'+t)
        for name,path in fingers(g,s):
            parent='hand'+t
            for i in range(3):
                key=name+str(i+1)+t
                bone(key,spline(path,i/3),spline(path,(i+1)/3),parent)
                parent=key
        e,f,h=leg(g,s)
        bone('thigh'+t,e,f,'hips')
        bone('shin'+t,f,h,'thigh'+t)
        bone('foot'+t,h,h+V((s,14,-6)),'shin'+t)
        q=V((23*s,-13,128))
        if g.id==2: q=V((25+s*5,-17,133))
        bone('tail'+t,(11*s,-4,149),q,'head')
        bone('curl'+t,q,q+V((s*10,-4,-22)),'tail'+t)
        bone('pendant'+t,(10*s,9,96),(15*s,15,76),'skirt')
    bpy.ops.object.mode_set(mode='OBJECT')
    data.display_type='STICK'
    return arm

def animate(arm,g):
    anim=arm.animation_data_create()
    poses=arm.pose.bones
    def turn(name,x=0,y=0,z=0):
        pb=poses[name]
        basis=pb.bone.matrix_local.to_quaternion()
        rotation=Euler(tuple(map(radians,(x,y,z))),'XYZ').to_quaternion()
        target=basis.inverted()@rotation@basis
        if target.dot(pb.rotation_quaternion)<0: target.negate()
        pb.rotation_quaternion=target
        pb.keyframe_insert('rotation_quaternion',frame=frame,group=name)
    for name,duration in [('idle',96),('greet',g.choose(64,56,48,72))]:
        act=bpy.data.actions.new(name)
        anim.action=act
        act.use_fake_user=True
        act.use_cyclic=name=='idle'
        for pb in poses:
            pb.rotation_mode='QUATERNION'
            pb.rotation_quaternion=Quaternion()
        for i in range(0,duration+1,2):
            frame=i+1
            expressions.animate(arm,g.scale,frame,g.choose(38,50,68,32) if name=='idle' else g.choose(16,14,12,22))
            t=i/duration
            breath=sin(t*tau)
            sway=sin(t*tau*2)
            nod=wave=raise_prop=ease=0.
            if name=='greet':
                ease=smooth(t/.3)*smooth((1-t)/.32)
                nod=sin(pi*smooth((t-.13)/.56))
                wave=sin((t-.19)*tau*2.11)*ease
                raise_prop=g.choose(5.4,8,13,5.8)*ease+g.choose(0,1.4,2.9,0)*wave
            bow=g.choose(7.6,4.1,2.4,9.2)*nod
            turn('spine',-.76*breath+.58*bow,.48*breath,-1.9*ease)
            turn('chest',-.52*breath+.42*bow,-.64*breath,1.26*ease)
            turn('neck',.41*breath+.88*nod,.46*sway,g.choose(.7,-1.5,1.2,-1.2)*breath)
            turn('head',.73*sway+g.choose(7.6,4.3,3,8.6)*nod-2.1*ease,
                 -1.39*breath+g.choose(2.3,-7.57,5.7,-2.69)*ease,g.choose(-3.4,3.7,-4.1,2.1)*ease+1.6*breath)
            turn('skirt',.11*sway,.48*breath,1.08*breath+.79*ease)
            lift=-raise_prop+.85*breath
            # Both shoulders and the shaft pivot lie on the same transverse axis.
            turn('staff',lift)
            for s in (-1,1):
                f=side(s)
                turn('arm'+f,lift)
                turn('tail'+f,1.28*sway-3.9*nod,s*1.56*breath+2.42*ease,s*1.94*breath)
                turn('curl'+f,2.16*breath+2.1*wave,s*1.87*sway,-1.51*sway)
                turn('pendant'+f,-.58*breath,.9*sway+s*1.42*ease,1.32*sway)
    anim.action=bpy.data.actions['idle']
    bpy.context.scene.frame_set(1)
