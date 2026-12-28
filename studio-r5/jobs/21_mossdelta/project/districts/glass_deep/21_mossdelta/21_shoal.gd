extends RefCounted
# 鱼虾群以底床和水面共同限界，包含虾须和鱼鳍的保守外包络。
const Land = preload("21_land.gd")
var land
var swimmers := []
var banks := [
	[1,-50.5,1.60,1.4,2.25,true,7],[1,-56.,-.55,1.7,2.6,false,6],
	[1,-24.,-.10,1.4,2.1,true,5],[0,-39.,.2,1.8,2.6,false,4],
	[2,51.,.8,1.65,3.2,true,5],[2,48.,-.3,2.,3.6,false,4],
	[1,39.,.18,1.4,2.85,false,4],[1,-78.,-.25,1.48,3.17,false,4]
]

func build(parent:Node3D,ground,makers) -> void:
	land=ground
	for i in range(banks.size()):
		var pod:Array=banks[i]
		for j in range(pod[6]):
			var factor := .83+.14*sin(j*9.24+i*.83)
			var shape:MeshInstance3D = makers.prop("shrimp" if pod[5] else "fry",Vector3.ZERO,0.,factor,parent)
			shape.visibility_range_end=41.
			swimmers.append([shape,i,j,factor])
	update(0.,Vector3.ZERO,false,true)

func space_at(x:float,z:float,r:float) -> Vector2:
	var floor_y:float=land.grid(x,z)
	var surface_y:float=land.surface(x,z)
	for off in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN, Vector2(.707,.707),Vector2(.707,-.707),Vector2(-.707,.707),Vector2(-.707,-.707)]:
		var q:Vector2=Vector2(x,z)+r*off
		floor_y=maxf(floor_y,land.grid(q.x,q.y))
		surface_y=minf(surface_y,land.surface(q.x,q.y))
	return Vector2(floor_y,surface_y)

func _center(pod:Array,k:int,t:float) -> Vector2:
	var phase:float = t*(.72 if pod[5] else .54)+k*2.39996
	var z:float = pod[1]+sin(phase)*pod[4]*(.64+.06*(k%5))
	var rel:float = pod[2]+cos(phase)*pod[3]*(.94-.075*(k%5))
	return Vector2(Land.axis(pod[0],z)+rel,z)

func update(t:float,focus:Vector3,low:bool,all:bool=false) -> void:
	for s in swimmers:
		var piece:MeshInstance3D=s[0]
		var pod:Array=banks[s[1]]
		var k:int=s[2]
		if not all and (absf(focus.z-pod[1])>45. or absf(focus.x-Land.axis(pod[0],pod[1]))>44. or (low and k%2==1)):
			piece.visible=false
			continue
		var q := _center(pod,k,t)
		var size:float=s[3]
		var bounds := space_at(q.x,q.y,.32*size)
		var margin := .105*size+.026
		if bounds.y-bounds.x<2.*margin:
			piece.visible=false
			continue
		var y := lerpf(bounds.x+margin,bounds.y-margin,(.24 if pod[5] else .57)+.10*sin(t*3.+k))
		piece.visible=true
		piece.position=Vector3(q.x,y,q.y)
		var tangent := _center(pod,k,t+.031)-q
		piece.rotation.y=-atan2(tangent.y,tangent.x)+.14*sin(t*8.+k)
		piece.rotation.z=.056*cos(t*3.+k)
