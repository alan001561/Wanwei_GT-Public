extends SceneTree
const Harbor=preload("res://districts/glass_tide/modules/02_harbor/harbor_module.gd")
const Street=preload("res://districts/glass_tide/modules/03_streets/street_module.gd")
const Room=preload("res://rooms.gd")
const Guest=preload("res://guest.gd")
var harbor=Harbor.new()
var street=Street.new()
var rooms=Room.new()
var guests=Guest.new()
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
    for idx in [13,0]:
        var post:Vector3=guests.POSTS[idx]
        var checks:Array=[]
        for direction:Vector3 in [Vector3.ZERO,Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
            var sample:Vector3=post+.25*direction
            primes.append(sample)
            checks.append(floor_near(sample))
        var feet:=Vector3(post.x,checks[0].y,post.z)
        var ring:={}
        for distance:float in [.65,1.,1.5,2.,2.8,3.]:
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
                sides[side]={"min_mm":lows,"max_mm":highs,"support":patches}
            models[label]={"feet":sides,"eye_light":light_at(feet+Vector3.UP*float(kit[label].eye_y))}
        out.survey[guests.IDS[idx]]={"five":checks,"ring":ring,"models":models}
    var all_steps:={}
    for stride in [4,8,16]:
        harbor._grids.clear()
        harbor.terrain_step_m=stride
        var original:=[]
        for p in primes:original.append(harbor.floor_height(p))
        var key:=Vector2i(63,64)
        var tiles:Array[Dictionary]=[{"ix":63,"iz":64,"xs":harbor._axis(63,true),"zs":harbor._axis(64,false)}]
        Harbor._sample_tile(0,tiles)
        harbor._grids[key]=tiles[0]
        var peak:=0.
        for j in primes.size():
            var y:float=harbor.floor_height(primes[j])
            peak=maxf(peak,absf(y-original[j])*1000.)
        all_steps[str(stride)]={"delta_mm":peak,"points":primes.size(),"vertices":tiles[0].vertices.size()}
    out["cold_hot"]=all_steps
    print("HARBOR_RESULT ",JSON.stringify(out))
    guests.free()
    rooms.free()
    street.free()
    harbor.free()
    quit()
