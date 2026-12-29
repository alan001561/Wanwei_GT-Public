"""用角色自己的面部曲面解算闭眼位置；不把整张脸压扁。单位：造型厘米。"""
from mathutils import Vector

TRAVEL = {
    'lidRise': (0, 2, 7),
    'lidFall': (0, 2, -7),
    'lidDepth': (0, -5, 0),
    'lidMask': (0, -6, 0),
}

def joints(create, height):
    for i, label in enumerate(TRAVEL):
        create(label, ((i-1)*1.3,9,height), ((i-1)*1.3,9,height+1.5), 'head')
    for side, x in (('.L',4.2),('.R',-4.2)):
        create('iris'+side, (x,9,height), (x,9,height+1.2), 'head')
    for label, z in (('lipUp',height-5.5),('lipDown',height-6.2)):
        create(label, (0,9,z), (0,9,z+.55), 'head')

def closing(center, half, limits, depth, s, width=1., height=1., offset=0.):
    """上睑划过眼球，下睑小幅迎合，睫毛边线在闭合点保持截面。"""
    def region(part, fade=1.):
        def weights(point):
            x, d, z = point
            x /= width
            z = (z-offset)/height
            a = min(1.,max(-1.,(abs(x)-center)/half))
            lo, hi = limits(a)
            line = lo + (hi-lo)*(.29+.098*a*a) + .18*(1-a*a)
            if part in ('white','iris'):
                cut = abs(z-line)/max(.12, hi-line if z>line else line-lo)
                cover = (d-depth(x,z)+.064)/max(.115,1-cut)/6.
                # Iris is bound independently: tiny saccades only affect the pigment.
                anchor = ('iris.L' if s>0 else 'iris.R') if part=='iris' else 'head'
                k = max(.024,min(.975,cover))
                return {anchor:1.-k,'lidMask':k}
            upper = part=='upper'
            edge = hi if upper else lo
            target = line + (z-edge)*(.91 if upper else .5)
            influence = fade(point) if callable(fade) else fade
            dz = (target-z)*height*influence/7.
            dd = (depth(x,target)+(.175 if upper else .063)-d)*influence
            mass = max(abs(dz),dd/2.)
            sink = (mass*2.-dd)/5.
            values = {'lidRise':(mass+dz)/2,'lidFall':(mass-dz)/2,
                      'lidDepth':sink,'head':1-mass-sink}
            assert min(values.values())>=-1.e-5, (point,values)
            return {key:v for key,v in values.items() if v>1.e-8}
        return weights
    return region

def animate(arm, scale, frame, center):
    # 快合，短暂停留，稍慢地松开。进出循环帧都回到同一张睁眼脸。
    d = frame-1-center
    t = min(1.,max(0.,1.-abs(d)/(3.2 if d<0 else 4.5)))
    closed = t*t*(3.-2.*t)
    for name, (x,y,z) in TRAVEL.items():
        pb = arm.pose.bones[name]
        move = Vector((x,-y,z))*(.01*scale*closed)
        pb.location=pb.bone.matrix_local.to_quaternion().inverted()@move
        pb.keyframe_insert('location',frame=frame,group=name)

def lips(width, upper, lower, sx=1., sz=1., origin=0., edge=None):
    def bind(p):
        half=p.x/(width*sx)
        bottom=lower(half)
        height=max(.025,upper(half)-bottom)
        t=max(0.,min(1.,((p.z-origin)/sz-bottom)/height)) if edge is None else float(edge)
        fade=max(0.,1.-half*half)**.72
        r={'head':1.-fade,'lipUp':t*fade,'lipDown':(1.-t)*fade}
        return {k:v for k,v in r.items() if v>1.e-8}
    return bind
