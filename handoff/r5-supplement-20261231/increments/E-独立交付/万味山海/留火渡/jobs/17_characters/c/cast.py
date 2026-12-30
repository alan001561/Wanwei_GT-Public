"""Tailoring chart. x is screen right, depth towards the audience, z vertical."""
from loom import *
from types import SimpleNamespace

def side(s):
    return '.L' if s>0 else '.R'

def bell(x,r):
    return exp(-(x/r)**2)

def ramp(colors,t):
    a=clamp(t)*(len(colors)-1)
    i=min(int(a),len(colors)-2)
    return blend(colors[i],colors[i+1],a-i)

def cast(name):
    i=['tangyuan','hetao','xueli','tuanzi','tangou'].index(name)
    c=SimpleNamespace(name=name,i=i)
    c.scale=(.951,1.094,1.066,.908,1.024)[i]
    stature(c.scale)
    c.hx=(1.065,.901,.923,1.118,.965)[i]
    c.hz=(1.024,.925,.935,1.064,.966)[i]
    c.waist=(1.,1.04,.94,.97,.99)[i]
    c.head=lambda p:V((p.x*c.hx,p.y*c.hx,136+(p.z-136)*c.hz))
    c.hair,c.mid,c.end,c.sheen=[
        ('665a60','c4baba','fff2de','fff9ef'),
        ('280f22','732535','d3563e','ff9d77'),
        ('345471','8dbfc5','fff1bf','edffff'),
        ('43542c','a2b75c','fff2cb','fff9c8'),
        ('7b3745','d98f98','ffe4c7','fff1ce')][i]
    c.main,c.dark,c.pale,c.accent,c.trim=[
        ('fff2dc','26202b','fffaf1','b4652e','d2a462'),
        ('9f1f31','3f2027','ffedda','d55938','e7af60'),
        ('75b7c2','32657d','fff9f1','ffcd75','e6c18d'),
        ('97b553','446439','fff4d8','f398a0','ffdb92'),
        ('eda5a5','8d432b','ffeed9','f59834','efbd62')][i]
    c.grip=(-1,1,1,-1,-1)[i]
    c.axis=V([(.849,0,.529),(.705,-.09,.704),(.451,-.048,.891),
              (-.45,-.035,.893),(-.687,-.025,.727)][i]).normalized()
    c.hand=V([(-34,31,85),(32,25,79),(37,29,84),(-36,29,96),(-30,31,103)][i])
    return c

def joints(c,s):
    a=V((s*(15.3*c.waist),0,127.7))
    if s==c.grip:
        h=c.hand.copy()
        b=V([( -25,9,102),(23,5,102),(25,8,102),(-27,7,106),(-23,8,102)][c.i])
        w=h+(b-h).normalized()*7.1
    else:
        b=V((s*[25,24,26,28,22][c.i],4,104 if c.i!=3 else 107))
        h=V([(34,14,83),(-38,13,87),(-38,16,83),(43,15,95),(20,24,87)][c.i])
        w=h+(b-h).normalized()*6.7
    return a,b,w,h

def leg(c,s):
    x=(7.2,9.1,7.1,6.4,9.6)[c.i]
    step=(2.4,4.4,4.6,2.7,4.2)[c.i]*s
    return V((8.1*s,0,80)),V(((x+.35)*s,2+step*.62,46)),V((x*s,step-.9,9))

def torso(p):
    if p.z<102: return W('hips','spine',smooth((p.z-88)/14))
    if p.z<125: return W('spine','chest',smooth((p.z-102)/13))
    if p.z<133: return W('chest','neck',smooth((p.z-129)/4))
    return W('neck','head',smooth((p.z-133)/6))
