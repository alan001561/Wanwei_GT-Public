"""Both suits share bone names. Bind pose is tailored to the hand-held prop."""
from atelier import *
from mathutils import Euler
from portrait import suffix

def joints(winter,s):
    shoulder=V((15.56*s,0,127.3))
    elbow=V((25*s,3.5,103.8))
    wrist=V((35.5*s,10.1,87.9))
    palm=V((39.15*s,12.21,82.28))
    if winter and s==1:
        elbow=V((28.41,6.6,105.6))
        wrist=V((23.66,25.2,109.4))
        palm=V((22.42,30.21,111.58))
    return shoulder,elbow,wrist,palm

def leg(winter,s):
    return V((8.3*s,0,81)),V(((10.63 if winter else 6.87)*s,1.,47)),V(((13.12 if winter else 6.39)*s,-2,9.6))

def rigging(winter):
    data=bpy.data.armatures.new('Hawthorn')
    arm=bpy.data.objects.new('Tanghulu',data)
    bpy.context.collection.objects.link(arm)
    bpy.context.view_layer.objects.active=arm
    arm.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    def bone(name,p,q,parent=''):
        b=data.edit_bones.new(name)
        b.head,b.tail=Q(p),Q(q)
        if parent:
            b.parent=data.edit_bones[parent]
    bone('root',(0,0,0),(0,0,12))
    bone('hips',(0,0,81),(0,0,96),'root')
    bone('spine',(0,0,96),(0,0,111),'hips')
    bone('chest',(0,0,111),(0,0,130.5),'spine')
    bone('neck',(0,0,130.5),(0,0,139),'chest')
    bone('head',(0,0,139),(0,0,158),'neck')
    for i,label in enumerate(('lidRise','lidFall','lidDepth','lidMask')):
        bone(label,((i-1)*1.4,9,145),((i-1)*1.4,9,146.5),'head')
    for s in (-1,1):
        bone('iris'+suffix(s),(4.18*s,9,145.86),(4.18*s,9,147.06),'head')
    bone('lipUp',(0,9,140.2),(0,9,140.75),'head')
    bone('lipDown',(0,9,139.7),(0,9,140.25),'head')
    bone('skirt',(0,0,96),(0,0,65),'hips')
    for s in (-1,1):
        t=suffix(s)
        a,b,c,d=joints(winter,s)
        bone('clavicle'+t,(4*s,0,127.8),a,'chest')
        bone('arm'+t,a,b,'clavicle'+t)
        bone('forearm'+t,b,c,'arm'+t)
        bone('hand'+t,c,d,'forearm'+t)
        e,f,h=leg(winter,s)
        bone('thigh'+t,e,f,'hips')
        bone('shin'+t,f,h,'thigh'+t)
        bone('foot'+t,h,h+V((1*s,14,-6)),'shin'+t)
        tail=V(((30 if winter else 14)*s,-13,116 if winter else 134))
        bone('tail'+t,(15*s,-4,147),tail,'head')
        bone('curl'+t,tail,((39 if winter else 19)*s,-8,89 if winter else 119),'tail'+t)
        bone('pendant'+t,(13*s,6,94),(17*s,12,71),'skirt')
    if winter:
        bone('spear',d,d+V((12,-3,24)),'hand.L')
    bpy.ops.object.mode_set(mode='OBJECT')
    data.display_type='STICK'
    return arm

def animate(arm,winter):
    anim=arm.animation_data_create()
    poses=arm.pose.bones
    def setrot(name,x=0,y=0,z=0):
        pb=poses[name]
        rest=pb.bone.matrix_local.to_quaternion()
        target=rest.inverted()@Euler(tuple(map(radians,(x,y,z))),'XYZ').to_quaternion()@rest
        if target.dot(pb.rotation_quaternion)<0:
            target.negate()
        pb.rotation_quaternion=target
        pb.keyframe_insert('rotation_quaternion',frame=frame,group=name)
    for name,duration in [('idle',96),('greet',60)]:
        act=bpy.data.actions.new(name)
        anim.action=act
        act.use_fake_user=True
        act.use_cyclic=(name=='idle')
        for pb in poses:
            pb.rotation_mode='QUATERNION'
            pb.rotation_quaternion=Quaternion()
        for i in range(0,duration+1,2):
            frame=i
            t=i/duration
            wave=0
            if name=='idle':
                breath=sin(t*tau)
                shift=sin(t*tau*2)
                ease=nod=0.
            else:
                ease=smooth(t/.31)*smooth((1-t)/.28)
                wave=sin((t-.3)*tau*4.7)*ease
                nod=sin(pi*smooth((t-.11)/.45))
                breath=sin(t*tau)
                shift=sin(t*tau*2)
            setrot('spine',-.96*breath+2.1*nod,-1.5*ease,.6*breath-3.3*ease)
            setrot('chest',-.63*breath+2.31*nod,-.5*breath,1.73*ease)
            setrot('neck',.53*breath-1.31*ease,.5*shift-2.8*ease,-.75*breath)
            setrot('head',.8*shift+6.61*nod-2.1*ease,-1.52*breath-4.68*ease,1.6*breath+2.1*ease)
            blink_frame=42 if name=='idle' else 18
            shut=smooth(1-abs(i-blink_frame)/(3.1 if i<blink_frame else 4.9))
            for label,move in [('lidRise',(0,1.7,6)),('lidFall',(0,1.7,-6)),('lidDepth',(0,-4,0)),('lidMask',(0,-5.3,0))]:
                pb=poses[label]
                pb.location=(pb.bone.matrix_local.to_quaternion().inverted()@Q(move))*shut
                pb.keyframe_insert('location',frame=frame,group=label)
            # A short glance to her own sugar spear while unoccupied. Subsequent
            # live gaze comes from Attention; author no double turn into greet.
            side_glance = .108*smooth((i-51)/5)*smooth((74-i)/8) if winter and name=='idle' else 0.
            smile = smooth((i-1)/8)*smooth((57-i)/14) if name=='greet' else 0.
            for label,move in [('iris.L',(side_glance,0,-.24*side_glance)),
                               ('iris.R',(side_glance,0,-.24*side_glance)),
                               ('lipUp',(0,0,.047*smile)),('lipDown',(0,0,-.138*smile))]:
                pb=poses[label]
                pb.location=pb.bone.matrix_local.to_quaternion().inverted()@Q(move)
                pb.keyframe_insert('location',frame=frame,group=label)
            setrot('skirt',.14*shift,.59*breath,1.14*breath)
            for s in (-1,1):
                a=suffix(s)
                hello=smooth((i-3)/15)*smooth((60-i)/16) if name=='greet' and s==-1 else 0.
                cast=wave if s==-1 else 0.
                setrot('clavicle'+a,.35*breath,-s*.57*breath+6.32*hello,1.45*hello)
                setrot('arm'+a,1.12*breath-15*hello,(-s)*.71*breath+29*hello,5.48*hello)
                setrot('forearm'+a,.57*shift-18.5*hello,98.1*hello+4.86*cast,8.31*hello)
                setrot('hand'+a,.48*shift+11.1*hello,11.56*hello+17.31*cast,-7.1*hello)
                setrot('tail'+a,1.35*shift-4.3*nod,s*1.65*breath+2.6*ease,s*2.14*breath)
                follow=sin(t*tau*2-.39-.13*s)
                setrot('curl'+a,2.6*sin(t*tau-.43),s*2*follow+1.34*cast,-1.86*follow)
                setrot('pendant'+a,-.71*breath,.88*follow+s*1.31*ease,1.21*follow)
    anim.action=bpy.data.actions['idle']
    bpy.context.scene.frame_set(0)
