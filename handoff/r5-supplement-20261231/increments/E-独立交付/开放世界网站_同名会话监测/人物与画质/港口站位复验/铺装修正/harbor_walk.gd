extends SceneTree
const Harbor=preload("res://districts/glass_tide/modules/02_harbor/harbor_module.gd")
const Street=preload("res://districts/glass_tide/modules/03_streets/street_module.gd")
const Room=preload("res://rooms.gd")
const Guest=preload("res://guest.gd")
var harbor=Harbor.new()
var street=Street.new()
var rooms=Room.new()
var guests=Guest.new()
var island
var allow_streets:=true
func get_module_by_id(key:String) -> Node:
    return street if key=="03" and allow_streets else null
var primes:Array=[]
var maximum_delta:=0.

func _initialize():
    call_deferred("measure")

func floor_near(p:Vector3) -> Dictionary:
    var base:float=harbor.floor_height(p)
    var surface:float=street.floor_height(p)
    var inside:float=rooms.floor_height(p)
    var y:=base
    var owner:="02"
    for data in [[surface,"03"],[inside,"04"]]:
        var h:float=data[0]
        if (p.y>.04 and absf(h-p.y)<=.90) or (h<=p.y+.90 and absf(h-p.y)<=absf(y-p.y)):
            owner=data[1]
            y=h
    var top:float=base
    var name:="地形"
    for rec in street.drawn:
        var n:Vector3=rec.basis.y
        var level:float=rec.mid.y-(n.x*(p.x-rec.mid.x)+n.z*(p.z-rec.mid.z))/n.y
        if level<=top:continue
        var local:Vector3=rec.inv*(Vector3(p.x,level,p.z)-rec.mid)
        if absf(local.x)<=rec.half.x+.00001 and absf(local.z)<=rec.half.y+.00001:
            top=level
            name=rec.name
    return {"x":p.x,"z":p.z,"base":base,"y":y,"owner":owner,"visible":top,"paving":name,"buried_mm":(top-y)*1000.,"has_room":is_finite(inside),"has_street":is_finite(surface)}

func light_at(point:Vector3) -> Dictionary:
    street.set_focus(point)
    var nearest:=INF
    var record:={}
    for lamp:OmniLight3D in street._lights:
        var d:float=point.distance_to(lamp.position)
        if d<nearest:
            nearest=d
            record={"dist":d,"x":lamp.position.x,"y":lamp.position.y,"z":lamp.position.z,"range":lamp.omni_range}
    var masks:={}
    for low in [false,true]:
        street.set_low_detail(low)
        for night:float in [0.,.02,.021,1.]:
            street.set_night(night)
            var hits:=0
            for lamp:OmniLight3D in street._lights:
                if lamp.visible and lamp.light_energy>0 and point.distance_to(lamp.position)<lamp.omni_range:hits+=1
            masks[("low" if low else "high")+str(night)]=hits
    record["cover"]=masks
    return record

func measure():
    harbor.build_runtime_mesh=false
    root.add_child(harbor)
    root.add_child(street)
    root.add_child(rooms)
    root.add_child(guests)
    for post:Vector3 in guests.POSTS:
        var stand=post
        stand.y=floor_near(post).y
        guests.feet.append(stand)
    var kit:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://soles.json"))
    var out:={"lights":street._lights.size(),"segments":street._street_segments.size(),"planes":street.drawn.size(),"survey":{}}
    island=self
    guests.game=self
    var original: Array=guests.feet.duplicate()
    allow_streets=false
    for idx in guests.POSTS.size():
        if guests._model_origin(idx)!=guests.feet[idx]:push_error("缺失街道时修改了原坐标")
    allow_streets=true
    for idx in guests.POSTS.size():
        var post:Vector3=guests.POSTS[idx]
        var checks:Array=[]
        for direction:Vector3 in [Vector3.ZERO,Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
            var sample:Vector3=post+.25*direction
            primes.append(sample)
            checks.append(floor_near(sample))
        var feet:=Vector3(post.x,checks[0].y,post.z)
        var ring:={}
        var corrected:Vector3=guests._model_origin(idx)
        if corrected.x!=feet.x or corrected.z!=feet.z:push_error("平面坐标变化")
        var rise:float=corrected.y-feet.y
        if rise<0 or rise>.030001:push_error("越出铺装范围")
        if idx==13 and absf(rise-.019)>.00001:push_error("未修正主街")
        if idx==0 and absf(rise)>.00001:push_error("石坪不应改变")
        if street.actor_paving_lift(feet+Vector3.UP*2.)!=0:push_error("上层误用下层铺装")
        for distance:float in []:
            var permitted:=0
            var front:=0
            var steepest:=0.
            var last:=INF
            for k in 73:
                var angle:=TAU*k/72.
                var dir:=Vector3(sin(angle),0,cos(angle))
                var at:=feet+dir*distance
                var sample:=floor_near(at)
                at.y=sample.y
                if k>0:steepest=maxf(steepest,absf(at.y-last))
                last=at.y
                if k==72:continue
                if street.blocked(at+Vector3.UP*.95) or guests.blocked(at):continue
                permitted+=1
                var delta:=at-feet
                if delta.length()<2.86 and absf(delta.y)<.76 and absf(angle_difference(guests.FACING[idx],angle))<1.91:front+=1
            ring[str(distance)]={"samples":72,"clear":permitted,"angle_distance_pass":front,"max_dy_mm":steepest*1000.}
        var models:={}
        for label:String in kit:
            if kit[label].id!=idx:continue
            var sides:={}
            for side:String in kit[label].sides:
                var lows:=INF
                var highs:=-INF
                var patches:={}
                for raw in kit[label].sides[side]:
                    var pos:=feet+Vector3(raw[0],raw[1],raw[2]).rotated(Vector3.UP,guests.FACING[idx])
                    var data:=floor_near(pos)
                    var gap:float=(pos.y-data.visible)*1000.
                    lows=minf(lows,gap)
                    highs=maxf(highs,gap)
                    patches[data.paving]=int(patches.get(data.paving,0))+1
                sides[side]={"min_mm":lows,"max_mm":highs,"after_min_mm":lows+rise*1000.,"after_max_mm":highs+rise*1000.,"support":patches}
            models[label]={"feet":sides,"eye_light":light_at(feet+Vector3.UP*float(kit[label].eye_y))}
        out.survey[guests.IDS[idx]]={"five":checks,"rise_mm":rise*1000.,"models":models}
    if original!=guests.feet:push_error("站立坐标被修改")
    out["unchanged"]=original==guests.feet
    out["fallback_count"]=guests.POSTS.size()
    out["wrong_floor_count"]=guests.POSTS.size()
    print("HARBOR_RESULT ",JSON.stringify(out))
    guests.free()
    rooms.free()
    street.free()
    harbor.free()
    quit()
