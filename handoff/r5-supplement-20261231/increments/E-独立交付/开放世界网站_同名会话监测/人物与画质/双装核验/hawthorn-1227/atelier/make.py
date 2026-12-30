"""Blender background entry. Each invocation builds one variant in a clean file."""
import sys
from pathlib import Path
sys.dont_write_bytecode=True
HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
EVIDENCE=HERE.parent/'masters'
from atelier import *
import portrait, rigging, filigree

def simplify(mesh):
    """Keep the authored mesh in .blend, reduce only the runtime export."""
    group=mesh.vertex_groups.new(name='InteriorBudget')
    keep=set()
    # Preserve small closed components (buds, sparks, stamens, tassel ends).
    adj=[[] for _ in mesh.data.vertices]
    for edge in mesh.data.edges:
        i,j=edge.vertices
        adj[i].append(j)
        adj[j].append(i)
    visited=set()
    for first in range(len(adj)):
        if first in visited:
            continue
        part=[first]
        visited.add(first)
        for i in part:
            for j in adj[i]:
                if j not in visited:
                    visited.add(j)
                    part.append(j)
        if len(part)<=36:
            keep.update(part)
    for poly in mesh.data.polygons:
        if poly.material_index in (5,6) or not poly.use_smooth:
            keep.update(poly.vertices)
    hold=mesh.vertex_groups.get('hand.L')
    spear=mesh.vertex_groups.get('spear')
    if spear is not None and hold is not None:
        import costume
        grip=Q(costume.GRIP)
        axis=Q(costume.SHAFT).normalized()
        for v in mesh.data.vertices:
            for binding in v.groups:
                if binding.weight<=.999:
                    continue
                if binding.group==hold.index or (binding.group==spear.index and abs((v.co-grip).dot(axis))<.145):
                    keep.add(v.index)
                    break
    for v in mesh.data.vertices:
        x,y,z=v.co
        if z<.029 or (1.352<z<1.511 and y<-.05 and abs(x)<.093):
            keep.add(v.index)
        if 1.15<z<1.344 and y<-.045 and abs(x)<.121:
            keep.add(v.index)
        if .057<z<.27 and abs(x)<.20:
            keep.add(v.index)
        if .717<z<.9 and abs(x)>.33 and y<-.072:
            keep.add(v.index)
        if .421<z<.756 and (abs(x)>.195 or abs(y)>.177):
            keep.add(v.index)
    group.add([v.index for v in mesh.data.vertices if v.index not in keep],1.,'REPLACE')
    bpy.context.view_layer.objects.active=mesh
    mesh.select_set(True)
    dec=mesh.modifiers.new('Runtime','DECIMATE')
    dec.ratio=.775
    dec.vertex_group=group.name
    dec.vertex_group_factor=1.
    bpy.ops.object.modifier_move_to_index(modifier=dec.name,index=0)
    bpy.ops.object.modifier_apply(modifier=dec.name)
    if 'InteriorBudget' in mesh.vertex_groups:
        mesh.vertex_groups.remove(mesh.vertex_groups['InteriorBudget'])
    mesh.data.update()
    assert not mesh.data.validate(verbose=True), 'Runtime topology invalid after reduction'
    print('Runtime triangles',sum(len(p.vertices)-2 for p in mesh.data.polygons))

def build(style,preview):
    winter=style=='winter'
    assert style in ('winter','spring')
    assert HERE.drive.upper()=='E:' and HERE.parent.name=='hawthorn-1227'
    EVIDENCE.mkdir(exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    prefs=bpy.context.preferences.filepaths
    prefs.save_version=0
    prefs.use_auto_save_temporary_files=False
    scene=bpy.context.scene
    scene.unit_settings.system='METRIC'
    scene.render.fps=24
    scene.frame_start=0
    scene.frame_end=96
    title='tanghulu_'+style
    arm=rigging.rigging(winter)
    g=Loom()
    portrait.face(g,winter)
    portrait.mane(g,winter)
    filigree.pins(g,winter)
    if not preview:
        import costume
        costume.dress(g,winter)
    mesh=g.finish(arm,title)
    if not preview:
        rigging.animate(arm,winter)
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            sp=area.spaces.active
            sp.region_3d.view_location=(0,0,.87)
            sp.region_3d.view_distance=2.46
            sp.region_3d.view_rotation=Quaternion((1,0,0),pi/2)
            sp.region_3d.view_perspective='ORTHO'
            sp.overlay.show_overlays=False
            sp.shading.color_type='VERTEX'
    if not preview:
        bpy.ops.wm.save_as_mainfile(filepath=str(EVIDENCE/(title+'.blend')),compress=True)
        # Godot strips "-loop" during scene import and sets LOOP_LINEAR.
        bpy.data.actions['idle'].name='idle-loop'
        simplify(mesh)
    path=(EVIDENCE/preview if preview else HERE.parent/'studio'/'cast')
    path.mkdir(parents=True,exist_ok=True)
    result=bpy.ops.export_scene.gltf(filepath=str(path/(title+'.glb')),
        export_format='GLB',export_yup=True,export_skins=True,
        export_cameras=False,export_lights=False,export_materials='EXPORT',
        export_vertex_color='ACTIVE',export_animations=not preview,
        export_animation_mode='ACTIONS',export_force_sampling=True,
        export_frame_range=False,export_optimize_animation_size=True,
        export_leaf_bone=False,export_texcoords=False,export_extras=False)
    assert 'FINISHED' in result

if __name__=='__main__':
    opts=sys.argv[sys.argv.index('--')+1:]
    build(opts[0],opts[2] if '--portrait' in opts else '')
