"""Blender 4.5 LTS, metres, right-handed Z up. Export one mesh per finish."""
import bpy
import bmesh
from math import pi, sin, cos
from mathutils import Matrix, Vector
from pathlib import Path

bpy.ops.wm.read_factory_settings(use_empty=True)
out = Path(__file__).resolve().parents[1] / "jobs/01_assembly/project/voyage/art"
if not out.is_dir():
    out = Path(__file__).resolve().parents[1] / "play/voyage/art"
palette = {
    "Cedar": ("A66542", .52, 0), "Lacquer": ("642C17", .32, 0),
    "Brass": ("E99D3C", .29, .68), "Jade": ("197678", .21, .05),
    "Silk": ("11626B", .76, 0), "Paper": ("FFE19B", .56, 0),
    "Coral": ("C74820", .43, 0), "Rice": ("FFF0D3", .54, 0)
}
meshes = {name:bmesh.new() for name in palette}
tau = 2*pi


def piece(mat, center, size, shape="box", rotation=0, bevel=.008):
    bm = meshes[mat]
    if shape == "box":
        verts = bmesh.ops.create_cube(bm, size=1)["verts"]
    elif shape == "round":
        verts = bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=12, radius=.5)["verts"]
    else:
        verts = bmesh.ops.create_cone(bm, cap_ends=True, segments=32, radius1=.5, radius2=.5, depth=1)["verts"]
    transform = Matrix.Translation(center) @ Matrix.Rotation(rotation,4,"Z") @ Matrix.Diagonal((*size,1))
    bmesh.ops.transform(bm,matrix=transform,verts=verts)
    if shape == "round":
        for v in verts:
            for face in v.link_faces:
                face.smooth=True
    elif bevel:
        edges = list({ed for v in verts for ed in v.link_edges})
        bmesh.ops.bevel(bm,geom=edges,offset=min(bevel,min(size)*.24),segments=2,affect="EDGES")


def tube(mat, path, radius=.01, closed=False):
    bm=meshes[mat]
    pts=list(map(Vector,path))
    rings=[]
    for i,p in enumerate(pts):
        d=(pts[(i+1)%len(pts) if closed else min(i+1,len(pts)-1)]-pts[i-1 if closed else max(0,i-1)]).normalized()
        u=d.cross(Vector((0,0,1)) if abs(d.z)<.96 else Vector((1,0,0))).normalized()*radius
        v=d.cross(u)
        rings.append([bm.verts.new(p+u*cos(j*tau/8)+v*sin(j*tau/8)) for j in range(8)])
    for i in range(len(pts) if closed else len(pts)-1):
        a,b=rings[i],rings[(i+1)%len(pts)]
        for j in range(8):
            bm.faces.new((a[j-1],a[j],b[j],b[j-1])).smooth=True


def ring(mat,x,y,z,r,width):
    tube(mat,[(x+r*cos(t*tau/40),y+r*sin(t*tau/40),z) for t in range(40)],width,True)


# Curved copper-edged awning, tensioned silk, exposed joinery and six drawers.
for x in (-1.12,1.12):
    for y in (-.41,.41):
        piece("Lacquer",(x,y,1.24),(.108,.108,2.48))
        for z in (.08,.24,.88,1.06,2.22,2.42):
            piece("Brass",(x,y,z),(.132,.132,.038))
    tube("Cedar",[(x,-.73+i*.073,2.36+.24*sin(pi*i/20)) for i in range(21)],.052)
for z in (.19,.94):
    piece("Cedar",(0,0,z),(2.54,1.09,.105),bevel=.025)
    piece("Brass",(0,-.55,z),(2.49,.018,.024))
piece("Jade",(0,0,.56),(2.22,.86,.65))
for i in range(6):
    x=(i-2.5)*.35
    piece("Cedar",(x,-.445,.56),(.329,.052,.56))
    piece("Lacquer",(x,-.477,.56),(.26,.025,.48))
    piece("Brass",(x,-.51,.59),(.12,.042,.12),"cylinder")
    for j in range(5):
        piece("Brass",(x+(j-2)*.044,-.496,.38+.027*cos(j*pi/2)),(.021,.016,.026),"round")
for i in range(26):
    y=-.8+i*.064
    z=2.38+.25*cos(y*pi/1.6)
    piece("Silk",(0,y,z),(2.79,.076,.043))
    if i in (0,25):
        piece("Brass",(0,y,z-.04),(2.84,.056,.055))
for i in range(7):
    x=(i-3)*.39
    piece("Silk",(x,-.804,2.21),(.377,.026,.33))
    piece("Brass",(x,-.822,2.085),(.376,.012,.017))
    for r in (.067,.086):
        tube("Paper",[(x+r*cos(j*tau/32),-.825,2.217+r*sin(j*tau/32)) for j in range(32)],.0045,True)
    for a in (0,pi/3,2*pi/3):
        tube("Paper",[(x-.049*cos(a),-.825,2.217-.049*sin(a)),(x+.049*cos(a),-.825,2.217+.049*sin(a))],.005)
for x in (-1.13,1.13):
    y=-.64
    piece("Paper",(x,y,1.803),(.35,.35,.484),"round")
    for z in (1.56,2.044):
        piece("Brass",(x,y,z),(.152,.152,.068),"cylinder")
    for j in range(12):
        a=j*tau/12
        tube("Coral",[(x+.175*cos(a)*sin(pi*t/16),y+.175*sin(a)*sin(pi*t/16),1.803+.242*cos(pi*t/16)) for t in range(1,16)],.005)
    for j in range(14):
        a=j*tau/14
        tube("Coral",[(x,y,1.55),(x+.043*cos(a),y+.043*sin(a),1.332+.026*cos(a*3))],.004)
    for j in range(3):
        ring("Brass",x,y,1.805+(j-1)*.101,.177 if j==1 else .161,.005)
for i in range(3):
    x=(i-1)*.62
    piece("Jade",(x,0,1.138),(.504,.504,.261),"round")
    ring("Brass",x,0,1.204,.232,.014)
    ring("Brass",x,0,1.02,.136,.012)
    for j in range(29):
        a=2.4*j
        r=.032*j**.5
        piece(("Rice","Coral","Paper")[(i+j//12)%3],(x+r*cos(a),r*sin(a),1.31-r*.38),(.083,.064,.052),"round",a)
    for sign in (-1,1):
        tube("Lacquer",[(x+.052*sign,.086,1.235),(x+.088*sign,.265,1.54)],.011)

for name,(hexcolor,rough,metal) in palette.items():
    mat=bpy.data.materials.new(name)
    mat.use_nodes=True
    shader=mat.node_tree.nodes.get("Principled BSDF")
    rgb=[(int(hexcolor[i:i+2],16)/255)**2.2 for i in (0,2,4)]
    shader.inputs["Base Color"].default_value=(*rgb,1)
    shader.inputs["Roughness"].default_value=rough
    shader.inputs["Metallic"].default_value=metal
    if name=="Paper":
        shader.inputs["Emission Color"].default_value=(*rgb,1)
        shader.inputs["Emission Strength"].default_value=1.55
    bm=meshes[name]
    bm.normal_update()
    mesh=bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
print("FEAST",sum(len(m.vertices) for m in bpy.data.meshes),"vertices")
bpy.ops.export_scene.gltf(filepath=str(out/"feast.glb"), export_format="GLB", export_yup=True)
