extends RefCounted
# Grass, reeds and stones share one mesh per group. Split transforms once
# so frustum and distance culling operate on short stretches of shoreline.
# Keep the original six batches as the recipe and as a renderer fallback.
const GRASS := &"BankGrasses"
const REEDS := &"ShoreReeds"
const STONES := &"RiverStones"
const STONE_DISTANCE := [52.0,41.0,34.0,24.0]
const GRASS_DISTANCE := [56.0,46.0,36.0,24.0]
const REED_DISTANCE := [82.0,68.0,54.0,44.0]
const GRASS_FRACTION := [1.0,0.82,0.60,0.32]
const CELL_X := 20.0
const CELL_Z := 30.0
# MultiMesh TRANSFORM_3D with colours, without custom data:
# three rows (basis + translation) followed by four colour channels.
const STRIDE := 16

var _originals: Array[MultiMeshInstance3D] = []
var _chunks: Array[MultiMeshInstance3D] = []
var _kind: Array[StringName] = []

func setup(scene) -> void:
	for chunk in _chunks:
		if is_instance_valid(chunk):
			chunk.free()
	for source in _originals:
		if is_instance_valid(source):
			source.show()
	_chunks.clear()
	_kind.clear()
	_originals.clear()
	for source: MultiMeshInstance3D in scene.vegetation_batches:
		if not source.visible or source.name not in [GRASS,REEDS,STONES]:
			continue
		var batch := source.multimesh
		if batch.transform_format!=MultiMesh.TRANSFORM_3D or not batch.use_colors or batch.use_custom_data:
			continue
		_split(source,batch.buffer)
	set_tier(scene.render_budget.tier)

static func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/CELL_X+0.5),floori(p.z/CELL_Z+0.5))

static func _origin(cell: Vector2i) -> Vector3:
	return Vector3(cell.x*CELL_X,0.0,cell.y*CELL_Z)

static func _local_buffer(data: PackedFloat32Array, offsets: Array, pivot: Vector3) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(offsets.size()*STRIDE)
	for i in range(offsets.size()):
		var src: int = offsets[i]
		var dst := i*STRIDE
		for j in range(STRIDE):
			out[dst+j] = data[src+j]
		out[dst+3] -= pivot.x
		out[dst+11] -= pivot.z
	return out

func _split(source: MultiMeshInstance3D, data: PackedFloat32Array) -> void:
	var batch := source.multimesh
	if data.size()!=batch.instance_count*STRIDE:
		return
	var cells := {}
	for offset in range(0,data.size(),STRIDE):
		var p := Vector3(data[offset+3],data[offset+7],data[offset+11])
		if not p.is_finite():
			return
		var cell := _cell(p)
		if not cells.has(cell):
			cells[cell] = []
		cells[cell].append(offset)
	# Dummy renderers can return empty or zeroed GPU buffers. Never hide
	# the original geometry if there is nothing useful to partition.
	if cells.size()<2:
		return
	for cell: Vector2i in cells:
		var offsets: Array = cells[cell]
		var pivot := _origin(cell)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = batch.mesh
		mm.instance_count = offsets.size()
		mm.buffer = _local_buffer(data,offsets,pivot)
		var chunk := MultiMeshInstance3D.new()
		chunk.name = "%sCell%d" % [source.name,_chunks.size()]
		chunk.transform = source.transform*Transform3D(Basis.IDENTITY,pivot)
		chunk.multimesh = mm
		chunk.material_override = source.material_override
		chunk.layers = source.layers
		chunk.cast_shadow = source.cast_shadow
		chunk.extra_cull_margin = 0.54 # Includes the maximum wind displacement.
		chunk.visibility_range_end_margin = 2.0
		source.get_parent().add_child(chunk)
		_chunks.append(chunk)
		_kind.append(source.name)
	source.hide()
	_originals.append(source)

func set_tier(tier: int) -> void:
	var index := clampi(tier,0,3)
	for i in range(_chunks.size()):
		var chunk := _chunks[i]
		var mm := chunk.multimesh
		match _kind[i]:
			GRASS:
				chunk.visibility_range_end = GRASS_DISTANCE[index]
				# Clumps within each cell retain the seeded shuffle.
				mm.visible_instance_count = roundi(mm.instance_count*GRASS_FRACTION[index])
			STONES:
				# Fine gravel lies at the end of the buffer. Distance culling
				# removes whole cells before thinning within the nearby strip.
				chunk.visibility_range_end = STONE_DISTANCE[index]
				mm.visible_instance_count = ceili(mm.instance_count*[1.0,0.94,0.84,0.72][index])
			REEDS:
				chunk.visibility_range_end = REED_DISTANCE[index]
