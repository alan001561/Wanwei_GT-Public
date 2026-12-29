"""在 Blender 4.5.16 内从空场景构造。-- all 或 -- <角色名> [--study --hair]。"""
from pathlib import Path
import os
import sys
sys.dont_write_bytecode=True
HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
sys.path.insert(0,str(HERE.parent))
from loom import *
import joints,visage
OUT=Path(os.environ.get('WANWEI_MASTERS',HERE.parents[2]/'build'))/'characters-a'
OUT.mkdir(parents=True,exist_ok=True)

def build(c,options):
    assert c in NAMES
    study='--study' in options
    bpy.ops.wm.read_factory_settings(use_empty=True)
    prefs=bpy.context.preferences.filepaths
    prefs.use_auto_save_temporary_files=False
    prefs.save_version=0
    scene=bpy.context.scene
    scene.unit_settings.system='METRIC'
    scene.render.fps=24
    scene.frame_start=1
    scene.frame_end=97
    rig=joints.create(c)
    g=Loom(c)
    visage.sculpt(g)
    if not study or '--hair' in options:
        import hair
        hair.coiffure(g)
    if not study:
        import clothes,arms,regalia
        clothes.outfit(g)
        arms.sleeves(g)
        regalia.complete(g)
    g.finish(rig,c+'_silhouette')
    if not study:
        joints.motion(rig,c)
        for area in bpy.context.screen.areas:
            if area.type=='VIEW_3D':
                sp=area.spaces.active
                sp.region_3d.view_location=(0,0,.92)
                sp.region_3d.view_rotation=Quaternion((1,0,0),pi/2)
                sp.region_3d.view_distance=2.65
                sp.region_3d.view_perspective='ORTHO'
                sp.overlay.show_overlays=False
                sp.shading.color_type='VERTEX'
        bpy.ops.wm.save_as_mainfile(filepath=str(OUT/(c+'.blend')),compress=True)
    path=OUT/'lab'/'models' if study else Path(os.environ.get('WANWEI_MODELS',HERE/'models'))
    path.mkdir(exist_ok=True,parents=True)
    result=bpy.ops.export_scene.gltf(filepath=str(path/(c+'.glb')),export_format='GLB',
        export_yup=True,export_skins=True,export_materials='EXPORT',export_vertex_color='MATERIAL',
        export_animations=not study,export_animation_mode='ACTIONS',export_force_sampling=True,
        export_frame_range=False,export_optimize_animation_size=True,export_leaf_bone=False,
        export_texcoords=True,export_cameras=False,export_lights=False,export_extras=False)
    assert 'FINISHED' in result
    print('BUILT',c,flush=True)

if __name__=='__main__':
    opts=sys.argv[sys.argv.index('--')+1:]
    for name in (NAMES if opts[0]=='all' else [x for x in opts if x in NAMES]):
        build(name,opts)
