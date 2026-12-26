import bpy
import math
import os
from mathutils import Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
OUT_DIR = os.path.join(ROOT, "assets", "generated")
os.makedirs(OUT_DIR, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)

def material(name, base, metallic=0.0, roughness=0.5, emission=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*base, 1.0)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*base, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat

steel = material("Brushed Steel", (0.11, 0.16, 0.18), metallic=0.82, roughness=0.27)
edge = material("Oxidized Edge", (0.24, 0.18, 0.13), metallic=0.45, roughness=0.5)
dark = material("Carbon Gasket", (0.018, 0.027, 0.032), metallic=0.15, roughness=0.62)
cyan = material("Cyan Relay", (0.04, 0.32, 0.34), metallic=0.25, roughness=0.2, emission=(0.05, 0.92, 0.95), emission_strength=6.0)
amber = material("Amber Warning", (0.6, 0.2, 0.03), metallic=0.15, roughness=0.25, emission=(1.0, 0.24, 0.04), emission_strength=4.5)

def apply_bevel(obj, width=0.06, segments=3):
    mod = obj.modifiers.new("Micro bevel", "BEVEL")
    mod.width = width
    mod.segments = segments
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=mod.name)

def cube(name, loc, scale, mat, bevel=0.04, rotation=None):
    bpy.ops.mesh.primitive_cube_add(location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    if rotation:
        obj.rotation_euler = rotation
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel:
        apply_bevel(obj, bevel)
    obj.data.materials.append(mat)
    return obj

def cylinder(name, loc, radius, depth, mat, vertices=48, rotation=None, bevel=0.03):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=loc)
    obj = bpy.context.object
    obj.name = name
    if rotation:
        obj.rotation_euler = rotation
    if bevel:
        apply_bevel(obj, bevel)
    obj.data.materials.append(mat)
    return obj

def torus(name, loc, major, minor, mat, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=64, minor_segments=16, location=loc, rotation=rotation)
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(mat)
    return obj

# Base plate and layered industrial housing.
cube("Relay_Base", (0, 0, 0.12), (1.72, 1.28, 0.12), dark, 0.08)
cube("Relay_Steel_Plate", (0, 0, 0.28), (1.52, 1.08, 0.10), steel, 0.06)
cube("Relay_Raised_Core", (0, 0.06, 0.68), (0.92, 0.62, 0.32), steel, 0.1)
cube("Relay_Core_Gasket", (0, 0.06, 0.98), (0.70, 0.42, 0.055), dark, 0.035)
cube("Relay_Core_Light", (0, 0.06, 1.045), (0.52, 0.24, 0.022), cyan, 0.018)

# Side arms, cable housings and warning lights.
for side in (-1, 1):
    x = side * 1.18
    cube("Relay_Arm_%s" % side, (x, 0.06, 0.48), (0.28, 0.82, 0.22), steel, 0.05, rotation=(0, 0, side * math.radians(4)))
    cube("Relay_Arm_Gasket_%s" % side, (x, 0.06, 0.73), (0.22, 0.62, 0.035), dark, 0.025)
    cylinder("Relay_Warning_%s" % side, (x, -0.72, 0.67), 0.09, 0.08, amber, vertices=32, rotation=(math.radians(90), 0, 0), bevel=0.015)

for x in (-1.35, -0.45, 0.45, 1.35):
    for y in (-0.92, 0.92):
        cylinder("Relay_Bolt", (x, y, 0.42), 0.055, 0.06, edge, vertices=24, bevel=0.01)

# Structural rings and a suspended relay coil.
torus("Relay_Coil_Outer", (0, 0.06, 1.35), 0.54, 0.045, edge, rotation=(math.radians(90), 0, 0))
torus("Relay_Coil_Inner", (0, 0.06, 1.37), 0.39, 0.035, cyan, rotation=(math.radians(90), 0, 0))
for angle in range(0, 360, 45):
    rad = math.radians(angle)
    loc = Vector((math.cos(rad) * 0.54, 0.06 + math.sin(rad) * 0.54, 1.35))
    cylinder("Relay_Coil_Pin", loc, 0.03, 0.16, edge, vertices=16, rotation=(0, math.radians(90), rad), bevel=0.01)

# Cables as beveled curves, giving the prop a believable industrial silhouette.
def cable(name, points, bevel, mat):
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = bevel
    curve.bevel_resolution = 4
    spline = curve.splines.new("BEZIER")
    spline.bezier_points.add(len(points) - 1)
    for point, coord in zip(spline.bezier_points, points):
        point.co = coord
        point.handle_left_type = "AUTO"
        point.handle_right_type = "AUTO"
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    return obj

cable("Relay_Cable_Left", [(-1.2, -0.76, 0.4), (-0.92, -0.48, 0.32), (-0.52, -0.42, 0.38)], 0.055, dark)
cable("Relay_Cable_Right", [(1.2, -0.76, 0.4), (0.92, -0.48, 0.32), (0.52, -0.42, 0.38)], 0.055, dark)
cable("Relay_Cable_Glow", [(-0.5, 0.34, 0.9), (0.0, 0.58, 1.12), (0.5, 0.34, 0.9)], 0.025, cyan)

# Ground contact slab used only for the render, not exported as the prop.
ground = cube("Render_Ground", (0, 0, -0.08), (2.2, 1.65, 0.04), dark, 0.02)

# Export the real mesh asset for the engine asset library.
for obj in bpy.context.scene.objects:
    obj.select_set(obj.type in {"MESH", "CURVE"})
bpy.context.view_layer.objects.active = bpy.data.objects.get("Relay_Base")
bpy.ops.export_scene.gltf(
    filepath=os.path.join(OUT_DIR, "salvage_relay.glb"),
    export_format="GLB",
    use_selection=True,
    export_apply=True,
)

# Render a transparent sprite so the 2D vertical slice visibly uses the Blender result.
render_scene = bpy.context.scene
render_scene.render.engine = "BLENDER_EEVEE_NEXT"
render_scene.render.resolution_x = 512
render_scene.render.resolution_y = 512
render_scene.render.resolution_percentage = 100
render_scene.render.film_transparent = True
render_scene.render.image_settings.file_format = "PNG"
render_scene.render.filepath = os.path.join(OUT_DIR, "salvage_relay.png")

bpy.ops.object.select_all(action="DESELECT")
for obj in bpy.data.objects:
    obj.hide_render = obj.name == "Render_Ground"

bpy.ops.object.camera_add(location=(4.8, -6.4, 4.6))
camera = bpy.context.object
camera.data.lens = 58
target = Vector((0.0, 0.0, 0.7))
camera.rotation_euler = (target - camera.location).to_track_quat("-Z", "Y").to_euler()
render_scene.camera = camera

bpy.ops.object.light_add(type="AREA", location=(2.6, -3.0, 5.2))
key = bpy.context.object
key.data.energy = 1150
key.data.shape = "DISK"
key.data.size = 4.0
key.data.color = (0.42, 0.82, 1.0)
key.rotation_euler = (target - key.location).to_track_quat("-Z", "Y").to_euler()

bpy.ops.object.light_add(type="AREA", location=(-3.0, 1.5, 3.2))
fill = bpy.context.object
fill.data.energy = 700
fill.data.size = 3.0
fill.data.color = (1.0, 0.38, 0.12)
fill.rotation_euler = (target - fill.location).to_track_quat("-Z", "Y").to_euler()

bpy.ops.object.light_add(type="POINT", location=(0, 0.2, 2.5))
rim = bpy.context.object
rim.data.energy = 180
rim.data.color = (0.05, 0.9, 1.0)

bpy.ops.render.render(write_still=True)

