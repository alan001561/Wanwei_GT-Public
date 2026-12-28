extends RefCounted

## 水市牌楼的结构与瓦脊分别在 city 和 trim 的首段，来自 h23_craft.start_feast。
## 只移动这两段及对应门柱、匾字。母件中若改变了分块，必须复核首段边界。
const OLD_Z := 99.0
const NEW_Z := 109.35
const SHIFT := NEW_Z-OLD_Z
const PARTS := {
	"city":["d8740acce3a1dd494568cc7479a7bfc02554fb20e420bc91bc2ae228110d42a2",3950,5886],
	"trim":["47dc125e801b59dec3e3ba416f47f0c5bf826f217500bbdfda5a390231e7962f",6000,9000]}

static func align_indices(data: Dictionary) -> bool:
	var parts := 0
	for group in data.groups:
		if PARTS.has(group.kind) and group.digest == PARTS[group.kind][0]:
			parts += 1
	var posts := 0
	var letters := 0
	for b in data.blocks:
		if b[3] == "pillar" and b[0][2] == OLD_Z and absf(absf(b[0][0]+32.0)-5.35) < .001:
			b[0][2] = NEW_Z
			posts += 1
	for cue in data.cues:
		if cue[0] == "arch" and absf(cue[1][2]-(OLD_Z+.697)) < .001:
			cue[1][2] = NEW_Z+.697
			letters += 1
	return posts == 2 and letters == 1 and parts == 2

static func shift(group: Dictionary, arrays: Array) -> bool:
	if not PARTS.has(group.kind):
		return true
	var spec: Array = PARTS[group.kind]
	if group.digest != spec[0]:
		return true
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if idx.find(int(spec[1])) != int(spec[2]):
		return false
	for i in range(int(spec[1])):
		if absf(points[i].z - OLD_Z) > 2.61:
			return false
		points[i].z += SHIFT
	arrays[Mesh.ARRAY_VERTEX] = points
	return true
