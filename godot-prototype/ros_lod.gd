extends RefCounted
# Compact CPU transform recipes, shared geometry and a small set of live
# GPU buffers. Nothing here changes collision, depth or the shape of the Ros.
const GRASS := &"BankGrasses"
const REEDS := &"ShoreReeds"
const STONES := &"RiverStones"
const FLOWERS := &"RosWildflowers"
const WOOD := &"TreeTrunks"
const LEAVES := &"BranchFoliage"
const FINE_LAYER := 64
const CELL_X := 20.0
const CELL_Z := 34.0
const STRIDE := 16
const PREFETCH := 5.0
const RELEASE := 10.0
const MAX_SPARE := 6
const UPLOADS_PER_FRAME := 3
const RANGES := {
	GRASS:[46.0,38.0,31.0,22.0], REEDS:[66.0,56.0,48.0,40.0],
	STONES:[38.0,32.0,27.0,21.0], FLOWERS:[40.0,35.0,29.0,21.0],
	WOOD:[41.0,37.0,32.0,26.0], LEAVES:[53.0,47.0,40.0,33.0],
}
const DENSITY := {
	GRASS:[1.0,0.82,0.60,0.32], STONES:[1.0,0.94,0.84,0.72],
	FLOWERS:[1.0,0.82,0.57,0.35], LEAVES:[1.0,0.79,0.53,0.24],
	REEDS:[1.0,0.94,0.81,0.68],
}

class Sector:
	var kind: StringName
	var centre: Vector2
	var tolerance: float
	var data: PackedFloat32Array
	var source: MultiMeshInstance3D
	var node: MultiMeshInstance3D

var _suspended := true
var _last := Vector2.INF
var _tier := 0
var _parts: Array[Sector] = []
var _spare: Array[MultiMeshInstance3D] = []
var _pending: Array[Sector] = []
var _anchors := {}
var _stand: PackedVector2Array
var _eye := Vector2.ZERO
var _branch: CylinderMesh
var _near_grass: ArrayMesh
var _near_reeds: ArrayMesh
var _inland: MultiMeshInstance3D
var _walker: Camera3D
var _blades: ShaderMaterial
var _boot := Vector2.INF
var _trail := Vector2.INF
var _stamp := 0

func prefix(label: StringName, count: int, stand: PackedVector2Array) -> void:
	_anchors[label] = count
	_stand = stand

# Build directly from generation data. Reading a MultiMesh back from the
# renderer stalls mobile drivers and returns blank data on dummy backends.
func capture(label: StringName, poses: Array[Transform3D], tints: Array[Color]) -> int:
	if not RANGES.has(label):
		return poses.size()
	var keep: int = _anchors.get(label,0)
	var cells := {}
	for i in range(keep,poses.size()):
		var p := poses[i].origin
		var root := _stand[i] if i<_stand.size() else Vector2(p.x,p.z)
		var key := Vector2i(roundi(root.x/CELL_X),roundi(root.y/CELL_Z))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(i)
	_stand = PackedVector2Array()
	for key: Vector2i in cells:
		var piece := Sector.new()
		piece.kind = label
		var indices: Array = cells[key]
		var rows := PackedVector4Array()
		rows.resize(indices.size()*4)
		var lo := Vector2.INF
		var hi := -Vector2.INF
		var dst := 0
		for i: int in indices:
			var p := poses[i].origin
			var b := poses[i].basis
			var c := tints[i]
			var point := Vector2(p.x,p.z)
			lo = lo.min(point)
			hi = hi.max(point)
			rows[dst] = Vector4(b.x.x,b.y.x,b.z.x,p.x)
			rows[dst+1] = Vector4(b.x.y,b.y.y,b.z.y,p.y)
			rows[dst+2] = Vector4(b.x.z,b.y.z,b.z.z,p.z)
			rows[dst+3] = Vector4(c.r,c.g,c.b,c.a)
			dst += 4
		piece.centre = (lo+hi)*0.5
		# Godot measures visibility range at the centre of the AABB.
		# Allow for the offset of that centre caused by wide crowns and
		# bent branches. The prefetch margin covers the two-metre range
		# hysteresis plus the change in position between distance checks.
		piece.tolerance = 4.0 if label==LEAVES or label==WOOD else 1.0
		piece.data = rows.to_byte_array().to_float32_array()
		_parts.append(piece)
	return keep

func setup(scene) -> void:
	# The outer meanders stay visible from both ends of the walk. Their
	# trunks need no fine bevels, and two crossed cards retain the skyline.
	var flora := preload("res://ros_flora.gd")
	var trunk: CylinderMesh = scene.world.get_node("TreeTrunks").multimesh.mesh.duplicate()
	# Keep the extra rings on the permanent curved trunks only. Crossing
	# a sector boundary never uploads or redraws a full trunk for each twig.
	trunk.radial_segments = 4
	trunk.rings = 0
	trunk.top_radius = 0.27
	_branch = trunk.duplicate()
	_branch.radial_segments = 5
	_near_grass = flora._blades(false,true)
	_near_reeds = flora._blades(true,true)
	var crown_mesh := flora._clump(5,0.16)
	var tuft_mesh := flora._sprays(true)
	_inland = scene.world.get_node("InlandCanopy")
	_inland.multimesh.mesh = tuft_mesh
	for prefix: String in ["Outer","Upper"]:
		var wood: MultiMeshInstance3D = scene.world.get_node(prefix+"TreeTrunks")
		wood.multimesh.mesh = trunk
		var crowns: MultiMeshInstance3D = scene.world.get_node(prefix+"TreeAndShrubCrowns")
		crowns.multimesh.mesh = crown_mesh
		var tips: MultiMeshInstance3D = scene.world.get_node(prefix+"BranchFoliage")
		tips.multimesh.mesh = tuft_mesh
		tips.layers = FINE_LAYER
	var leaves: MultiMeshInstance3D = scene.world.get_node("BranchFoliage")
	# Reflect the permanent tree silhouettes. Additional off-axis leaf
	# sprays stream on the main camera layer only.
	leaves.layers = scene.MIRROR_LAYER
	leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for piece in _parts:
		piece.source = scene.world.get_node(NodePath(String(piece.kind)))
		if piece.source.multimesh.instance_count==0:
			piece.source.hide()
	_walker = scene.camera
	_blades = scene.blades
	_eye = Vector2(scene.camera.position.x,scene.camera.position.z)
	set_tier(scene.render_budget.tier)

func suspend() -> void:
	# Retain CPU recipes for a return trip. Release the GPU buffers and
	# the entire spare pool, including any partially prefetched neighbours.
	_suspended = true
	_boot = Vector2.INF
	_last = Vector2.INF
	_pending.clear()
	for piece in _parts:
		if piece.node:
			piece.node.free()
			piece.node = null
	for node in _spare:
		node.free()
	_spare.clear()

func set_tier(tier: int) -> void:
	_tier = clampi(tier,0,3)
	if _suspended:
		return
	for piece in _parts:
		if piece.node:
			_density(piece)
	_last = Vector2.INF
	follow(Vector3(_eye.x,0.0,_eye.y))

func _density(piece: Sector) -> void:
	var chunk := piece.node
	var mm := chunk.multimesh
	var fraction := 1.0
	if DENSITY.has(piece.kind):
		fraction = DENSITY[piece.kind][_tier]
	mm.visible_instance_count = ceili(mm.instance_count*fraction)
	chunk.visibility_range_end = RANGES[piece.kind][_tier]

	if piece.kind==GRASS or piece.kind==REEDS:
		_blade_detail(piece,_eye.distance_to(piece.centre))

# Two shared meshes, no extra batches. A four-metre overlap prevents
# repeated swaps at a sector boundary when walking or circling a spot.
func _blade_detail(piece: Sector, distance: float) -> void:
	var mm := piece.node.multimesh
	var close := _near_reeds if piece.kind==REEDS else _near_grass
	var radius := 19.0 if mm.mesh==close else 15.0
	var wanted := close if _tier<2 and distance<radius else piece.source.multimesh.mesh
	if mm.mesh!=wanted:
		mm.mesh = wanted

func _release(piece: Sector) -> void:
	var chunk := piece.node
	piece.node = null
	chunk.hide()
	chunk.multimesh.visible_instance_count = -1
	chunk.multimesh.instance_count = 0
	if _spare.size()<MAX_SPARE:
		_spare.append(chunk)
	else:
		chunk.free()

func _load(piece: Sector) -> void:
	var source := piece.source
	var chunk: MultiMeshInstance3D
	if _spare.is_empty():
		chunk = MultiMeshInstance3D.new()
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		chunk.multimesh = batch
		chunk.extra_cull_margin = 0.54
		chunk.visibility_range_end_margin = 2.0
		source.get_parent().add_child(chunk)
	else:
		chunk = _spare.pop_back()
	var mm := chunk.multimesh
	mm.mesh = _branch if piece.kind==WOOD else source.multimesh.mesh
	mm.instance_count = floori(float(piece.data.size())/STRIDE)
	mm.buffer = piece.data
	chunk.material_override = source.material_override
	chunk.layers = source.layers if piece.kind==REEDS else FINE_LAYER
	chunk.cast_shadow = source.cast_shadow if piece.kind==REEDS else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.node = chunk
	_density(piece)
	chunk.show()

# The main eye remains attached to the angler even in third-person view.
# Upload only while walking and briefly afterwards. Never drag a flattened
# path across the whole map on a camera reset or return from another spot.
func _track_feet() -> void:
	var point := Vector2(_walker.position.x,_walker.position.z)
	if point==_boot and point==_trail:
		return
	var now := Time.get_ticks_msec()
	var elapsed := now-_stamp
	_stamp = now
	if elapsed>500 or point.distance_squared_to(_boot)>1.0:
		_trail = point
	else:
		_trail = _trail.lerp(_boot,1.0-exp(-0.0045*elapsed))
		_trail = point+(_trail-point).limit_length(0.47)
		if point==_boot and _trail.distance_squared_to(point)<0.0004:
			_trail = point
	_boot = point
	_blades.set_shader_parameter("foot_track",Vector4(point.x,point.y,_trail.x,_trail.y))

func follow(eye: Vector3) -> void:
	_suspended = false
	_track_feet()
	# The long ridge AABB overlaps the rear corners of the orbit lens even
	# with the entire canopy behind it. Reject that single batch early.
	var lens := _walker.get_viewport().get_camera_3d()
	var show_ridge := lens!=null and lens.basis.z.z<0.59
	if _inland.visible!=show_ridge:
		_inland.visible = show_ridge
	_eye = Vector2(eye.x,eye.z)
	var step := _last.distance_squared_to(_eye)
	var instant := step>36.0
	if step>=1.0:
		_last = _eye
		_pending.clear()
		for piece in _parts:
			var gap := _eye.distance_to(piece.centre)-piece.tolerance
			var limit: float = RANGES[piece.kind][_tier]
			if piece.node:
				if gap>limit+RELEASE:
					_release(piece)
				elif piece.kind==GRASS or piece.kind==REEDS:
					_blade_detail(piece,gap+piece.tolerance)
			elif gap<=limit+PREFETCH:
				_pending.append(piece)
	# Extra cells are loaded just ahead of their visibility range.
	# Walking uploads a bounded number per frame. A camera
	# teleport, the initial load or a manual tier switch is atomic.
	var budget := _pending.size() if instant else mini(UPLOADS_PER_FRAME,_pending.size())
	for i in range(budget):
		_load(_pending.pop_back())
