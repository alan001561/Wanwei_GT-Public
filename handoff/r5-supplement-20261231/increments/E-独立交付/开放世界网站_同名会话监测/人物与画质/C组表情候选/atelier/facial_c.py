"""C 组专用。面部网格在头型缩放前计算权重，绑定和运动均按各人头型、身高换算。"""
from cast import V, Q, smooth
from expressions import TRAVEL, closing, lips


def add_bones(create, c):
    def at(x,d,z):
        return c.head(V((x,d,z)))
    def place(name,x,z,length):
        create(name,at(x,9,z),at(x,9,z+length),'head')
    for j,key in enumerate(TRAVEL):
        place(key,(j-1)*1.3,146.01,1.5)
    for label,s in (('iris.L',1),('iris.R',-1)):
        place(label,s*4.39,146.27,1.2)
    place('lipUp',0,140.14,.55)
    place('lipDown',0,139.48,.55)


def amount(name,f,duration):
    # 保留每个动作原先的闭眼时点。0 起帧，偶数帧采样。
    center=2*round((.59 if name=='idle' else .412)*duration/2)
    return smooth(1.-abs(f-center)/(3.2 if f<center else 4.5))


def animate(poses,c,name,f,duration):
    closed=amount(name,f,duration)
    for key,(x,d,z) in TRAVEL.items():
        b=poses[key]
        move=Q((x*c.hx,d*c.hx,z*c.hz))*closed
        b.location=b.bone.matrix_local.to_quaternion().inverted() @ move
        b.keyframe_insert(data_path='location',frame=f,group=key)
    # 追视和唇形留给当前游戏的 attention.gd，不与待机动画重复施加。
