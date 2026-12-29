"""Blender 4.5 background generator.  -- [--heads] [lvdou taohua ciba guihua]"""
from pathlib import Path
import os
import sys
sys.dont_write_bytecode=True
HERE=Path(__file__).resolve().parent
OUT=Path(os.environ.get('WANWEI_MASTERS',HERE.parents[2]/'build'))/'characters-b'
OUT.mkdir(parents=True,exist_ok=True)
sys.path.insert(0,str(HERE.parent))
sys.path.insert(0,str(HERE))
from atelier import *
import rig, portrait, hair

def build(kind,heads):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    prefs=bpy.context.preferences.filepaths
    prefs.save_version=0
    prefs.use_auto_save_temporary_files=False
    scene=bpy.context.scene
    scene.unit_settings.system='METRIC'
    scene.render.fps=24
    scene.frame_start=1
    scene.frame_end=97
    g=Loom(kind)
    arm=rig.build(g)
    portrait.face(g)
    hair.mane(g)
    if not heads:
        import wardrobe, props
        wardrobe.dress(g)
        props.staff(g)
    g.finish(arm,kind)
    if not heads:
        rig.animate(arm,g)
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            sp=area.spaces.active
            sp.region_3d.view_location=(0,0,.87)
            sp.region_3d.view_distance=2.54
            sp.region_3d.view_rotation=Quaternion((1,0,0),pi/2)
            sp.region_3d.view_perspective='ORTHO'
            sp.overlay.show_overlays=False
            sp.shading.color_type='VERTEX'
    if not heads:
        bpy.ops.wm.save_as_mainfile(filepath=str(OUT/(kind+'.blend')),compress=True)
    dest=OUT/'heads' if heads else Path(os.environ.get('WANWEI_MODELS',HERE/'models'))
    dest.mkdir(parents=True,exist_ok=True)
    result=bpy.ops.export_scene.gltf(filepath=str(dest/(kind+'.glb')),
        export_format='GLB',export_yup=True,export_skins=True,
        export_cameras=False,export_lights=False,export_materials='EXPORT',
        export_vertex_color='ACTIVE',export_animations=not heads,
        export_animation_mode='ACTIONS',export_force_sampling=True,
        export_frame_range=False,export_optimize_animation_size=True,
        export_leaf_bone=False,export_texcoords=True,export_extras=False)
    assert 'FINISHED' in result
    print('BUILT',kind,'portrait' if heads else 'full')

opts=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
for name in [opt for opt in opts if not opt.startswith('--')] or NAMES:
    assert name in NAMES
    build(name,'--heads' in opts)
