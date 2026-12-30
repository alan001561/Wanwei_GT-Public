"""Blender 4.5 background entry. Arguments after -- are model names or all."""
from pathlib import Path
import os,sys
sys.dont_write_bytecode=True
SRC=Path(__file__).resolve().parent
sys.path.insert(0,str(SRC))
OUT=Path(os.environ.get('WANWEI_CAST_REVIEW',SRC.parents[2]/'build'/'characters-c')).resolve()
OUT.mkdir(exist_ok=True,parents=True)
from cast import *
import motion,visage,coiffure

def build(name,heads,fitting=False):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    prefs=bpy.context.preferences.filepaths
    prefs.save_version=0
    prefs.use_auto_save_temporary_files=False
    scene=bpy.context.scene
    scene.unit_settings.system='METRIC'
    scene.render.fps=24
    scene.frame_start,scene.frame_end=0,96
    c=cast(name)
    rig=motion.skeleton(c)
    g=Loom()
    visage.face(g,c)
    coiffure.style(g,c)
    if not heads:
        import tailoring,limbs
        limbs.lower(g,c)
        tailoring.dress(g,c)
        limbs.upper(g,c)
        if not fitting:
            import treasures
            treasures.details(g,c)
    g.finish(rig,c.name)
    if not heads and not fitting:
        motion.perform(rig,c)
        for area in bpy.context.screen.areas:
            if area.type=='VIEW_3D':
                sp=area.spaces.active
                sp.region_3d.view_location=(0,0,.85)
                sp.region_3d.view_distance=2.53
                sp.region_3d.view_rotation=Quaternion((1,0,0),pi/2)
                sp.region_3d.view_perspective='ORTHO'
                sp.overlay.show_overlays=False
                sp.shading.color_type='VERTEX'
        bpy.ops.wm.save_as_mainfile(filepath=str(OUT/(name+'.blend')),compress=True)
    destination=OUT/'study' if heads or fitting else (OUT if 'WANWEI_CAST_REVIEW' in os.environ else SRC)/'models'
    destination.mkdir(exist_ok=True,parents=True)
    result=bpy.ops.export_scene.gltf(filepath=str(destination/(name+'.glb')),export_format='GLB',
        export_yup=True,export_skins=True,export_animations=not (heads or fitting),export_cameras=False,
        export_lights=False,export_materials='EXPORT',export_vertex_color='ACTIVE',
        export_animation_mode='ACTIONS',export_force_sampling=True,export_frame_range=False,
        export_optimize_animation_size=True,export_leaf_bone=False,export_texcoords=False,
        export_extras=False)
    assert 'FINISHED' in result

if __name__=='__main__':
    args=sys.argv[sys.argv.index('--')+1:]
    for name in ('tangyuan','hetao','xueli','tuanzi','tangou'):
        if name in args or 'all' in args: build(name,'--heads' in args,'--fitting' in args)
