"""Rest armature and local quaternion performances for the five dessert spirits."""
from cast import *

def skeleton(c):
    arm=bpy.data.armatures.new('Festival')
    rig=bpy.data.objects.new('Spirit_'+c.name,arm)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active=rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    def joint(name,a,b,parent=None):
        bone=arm.edit_bones.new(name)
        bone.head=Q(a)
        bone.tail=Q(b)
        if parent: bone.parent=arm.edit_bones[parent]
    joint('root',(0,0,0),(0,0,10))
    joint('hips',(0,0,80),(0,0,96),'root')
    joint('spine',(0,0,96),(0,0,111),'hips')
    joint('chest',(0,0,111),(0,0,130),'spine')
    joint('neck',(0,0,130),(0,0,138),'chest')
    joint('head',(0,0,138),(0,0,158),'neck')
    joint('hem',(0,0,94),(0,0,43),'hips')
    for s in [-1,1]:
        t=side(s)
        a,b,w,h=joints(c,s)
        joint('shoulder'+t,(4*s,0,128),a,'chest')
        joint('arm'+t,a,b,'shoulder'+t)
        joint('forearm'+t,b,w,'arm'+t)
        joint('hand'+t,w,h,'forearm'+t)
        if c.grip==s:
            joint('staff',h,h+c.axis*23,'hand'+t)
        e,f,r=leg(c,s)
        joint('thigh'+t,e,f,'hips')
        joint('shin'+t,f,r,'thigh'+t)
        joint('foot'+t,r,r+D*14-Z*6,'shin'+t)
        a=c.head(V((4.4*s,9,146.19)))
        joint('blink'+t,a,a+Z*2,'head')
        joint('hair'+t,(9*s,-9,146),(23*s,-14,111),'head')
        joint('wave'+t,(23*s,-14,111),(34*s,-8,88),'hair'+t)
        joint('tassel'+t,(11*s,10,94),(16*s,14,70),'hem')
    bpy.ops.object.mode_set(mode='OBJECT')
    arm.display_type='STICK'
    return rig

def perform(rig,c):
    """World-oriented gestures converted to rest-local rotations. Feet stay planted."""
    poses=rig.pose.bones
    anim=rig.animation_data_create()
    i=c.i
    for name,duration in [('idle',96),('greet',60)]:
        action=bpy.data.actions.new(name)
        action.use_fake_user=True
        anim.action=action
        for b in poses:
            b.rotation_mode='QUATERNION'
            b.rotation_quaternion=Quaternion()
            b.scale=(1,1,1)
        for f in range(0,duration+1,2):
            q=f/duration
            cycle=tau*q
            breath=sin(cycle)
            sway=sin(cycle*2)*.58+.42*breath
            salute=smooth(q/.31)*smooth((1-q)/.31) if name=='greet' else 0
            wave=sin((q-.25)*tau*(3.6 if i==3 else 2.55))*salute
            bow=salute*bell(q-.46,.186)
            def rot(key,rx=0,ry=0,rz=0):
                p=poses[key]
                base=p.bone.matrix_local.to_quaternion()
                v=Quaternion(Z,radians(rz))@Quaternion(D,radians(ry))@Quaternion(X,radians(rx))
                p.rotation_quaternion=base.inverted()@v@base
                p.keyframe_insert(data_path='rotation_quaternion',frame=f,group=key)
            rot('spine',.61*breath-2.1*bow,.37*sway,.71*breath)
            rot('chest',.47*breath-2.12*bow,-.45*sway,c.grip*2.5*salute)
            rot('neck',-.43*breath-2.23*bow,.67*sway)
            rot('head',-.81*sway-[6,4,8,4,6][i]*bow,c.grip*(1.37*breath+salute*[5,1,3,7,4][i]),1.87*breath-2.6*c.grip*salute)
            rot('hem',.18*sway,0,.89*breath)
            for s in [-1,1]:
                t=side(s)
                openhand=(s!=c.grip)
                raise_arm=salute if openhand else 0
                rot('arm'+t,-.54*sway-raise_arm*12,-s*(.66*breath+raise_arm*[26,21,17,32,14][i]),-s*raise_arm*4)
                rot('forearm'+t,-.74*breath-raise_arm*8,
                    -s*(.43*sway+raise_arm*[68,58,65,76,60][i]+(4*wave if openhand else 0)))
                rot('hand'+t,.48*sway,-s*(12*wave+raise_arm*16) if openhand else .32*breath,
                    -s*raise_arm*15)
                rot('hair'+t,1.07*sway+1.24*bow,-s*.92*breath,.87*sway)
                rot('wave'+t,1.11*breath,s*1.22*sway,1.26*breath)
                rot('tassel'+t,.43*breath,s*.82*sway,1.53*breath)
                lid=poses['blink'+t]
                center=(.59 if name=='idle' else .412)*duration
                blink=max(0,1-abs(f-round(center/2)*2)/3.9)
                lid.scale=(1,1-.959*blink,1)
                lid.keyframe_insert(data_path='scale',frame=f,group=lid.name)
        for fc in action.fcurves:
            for key in fc.keyframe_points:
                key.interpolation='LINEAR'
    anim.action=bpy.data.actions['idle']
    bpy.context.scene.frame_set(0)
