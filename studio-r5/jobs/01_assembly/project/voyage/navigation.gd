extends RefCounted
## 领航与手航共用 helm，不直接改船位。西海界留下超过一整船长的回旋水域。

static func point(pair: Array) -> Vector3:
	return Vector3(pair[0],0,pair[1])

static func outbound(manifest: Dictionary, id: int, mooring: Vector3, include_ring:=true) -> PackedVector3Array:
	var trip: Dictionary = manifest.excursions[id]
	var routes := {}
	for route in manifest.routes:
		routes[route.id]=route.points
	var west: Array = routes[manifest.harbor.channel]
	var passage := PackedVector3Array([mooring])
	var branch: Array = trip.leave if trip.trunk==manifest.harbor.channel else manifest.harbor.deep_junction
	for i in range(west.size()-2,west.find(branch)-1,-1):
		passage.append(point(west[i]))
	if trip.trunk!=manifest.harbor.channel:
		var main: Array = routes[trip.trunk]
		for i in range(1,main.find(trip.leave)+1):
			passage.append(point(main[i]))
	for p in trip.approach:
		passage.append(point(p))
	if include_ring and trip.has("loop"):
		var ring: Array = routes[trip.loop]
		for i in range(1,ring.size()):
			passage.append(point(ring[i]))
	return passage

static func helm(position: Vector3, heading: float, target: Vector3, dt: float) -> Vector2:
	var d := target-position
	var gap := angle_difference(heading,atan2(-d.x,-d.z))
	var rudder := clampf(-gap/(dt*1.16),-1.0,1.0)
	var thrust := smoothstep(.12,.94,cos(gap))
	# Account for the sail's inertia (1/1.6s) when approaching the end of a leg.
	thrust *= clampf(d.length()/42.0,.025,1.0)
	return Vector2(rudder,thrust)
