extends RefCounted
## Separate runtime materials for each wearer, with cloth charts and dyed contact shading in the GLB.
const SATIN:=preload("res://voyage/costume.gdshader")
const THEMES:={
    "youtiao":[0,"fac782","774757"],"hongshu":[1,"f49f66","713549"],"guokui":[2,"ffdf9d","744b50"],
    "zongzi":[3,"edda99","34526b"],"lvdou":[4,"f5e8ad","556f67"],"taohua":[5,"ffcdc2","985880"],
    "ciba":[6,"f7b952","7d3542"],"guihua":[7,"d79e4d","95777a"],"tangyuan":[8,"f5d5a2","544d72"],
    "hetao":[9,"f3b469","6b3457"],"xueli":[10,"d4f8ee","4d788d"],"tuanzi":[11,"dfe69a","506753"],
    "tangou":[12,"ffd9a8","8e5672"],"tanghulu_winter":[13,"f9c475","783554"],"tanghulu_spring":[14,"ffe2a1","932e58"]}
var detailed:Array[ShaderMaterial]=[]
var initialized:=false
var close:=false
var sections:=0

func _init(actor:Node3D,who:String) -> void:
    var theme:Array=THEMES[who]
    for mesh:MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
        if not mesh.mesh: continue
        for i in mesh.mesh.get_surface_count():
            var original:=mesh.mesh.surface_get_material(i) as StandardMaterial3D
            if not original: continue
            var id:=original.resource_name
            var zone:=-1
            if id.ends_with("Brocade") or id.ends_with("Silk_Damask"): zone=0
            elif id.ends_with("Bamboo_Leaf"): zone=1
            elif id.ends_with("Gilt") or id.ends_with("Hammered_Gold"): zone=2
            elif id.ends_with("HardCandy") or id.ends_with("Sugar_Heart"): zone=3
            elif id.ends_with("Moon_Jade") or id.ends_with("Glaze") or id.ends_with("Glazed_Jewel"): zone=4
            elif id.ends_with("Pastry") or id.ends_with("Toasted_Crust"): zone=5
            elif id.ends_with("Oiled_Leather") or id.ends_with("Sandalwood") or id.ends_with("Burnished"): zone=6
            if zone<0: continue
            var mat:=ShaderMaterial.new()
            mat.resource_name="Atelier_"+id
            mat.shader=SATIN
            mat.set_shader_parameter("zone",zone)
            mat.set_shader_parameter("design",int(theme[0]))
            mat.set_shader_parameter("thread_color",Color(theme[1]))
            mat.set_shader_parameter("shade_color",Color(theme[2]))
            mat.set_shader_parameter("wrapped",(zone==0 or zone==1) and int(theme[0])<=3)
            if original.albedo_texture:
                mat.set_shader_parameter("cloth_map",original.albedo_texture)
                mat.set_shader_parameter("textured",true)
            if zone!=2: detailed.append(mat)
            mesh.set_surface_override_material(i,mat)
            sections+=1

func sync_distance(dist:float) -> void:
    var next:=dist<8.5
    if initialized and next==close: return
    for mat in detailed: mat.set_shader_parameter("fine",next)
    initialized=true
    close=next
