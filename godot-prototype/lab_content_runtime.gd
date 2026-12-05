extends RefCounted
# Runtime consumer of versioned, signed visual resources only.
# CI embeds only the content public key into the APK build metadata.
# Never fetch a trust key from the network or user storage.
const BASE_METADATA: String = "res://assets/lab-build.json"
const Pack = preload("res://lab_content_pack.gd")
const Boot = preload("res://lab_content_boot.gd")
const MAX_VISUAL_BYTES: int = 2048
const SHORE_SIDE: int = 64
const SHORE_BYTES: int = SHORE_SIDE * SHORE_SIDE * 3
const MAX_MESH_TRIANGLES: int = 2048
const TRIANGLE_BYTES: int = 36
var boot: Boot
var revision: int = 0
var visual: Dictionary = {}

static func pinned_key() -> CryptoKey:
	if not FileAccess.file_exists(BASE_METADATA):
		return null
	var file := FileAccess.open(BASE_METADATA,FileAccess.READ)
	if file == null or file.get_length() > 8192:
		return null
	var info: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not info is Dictionary or not info.get("content_public_key") is String:
		return null
	var pem: String = info["content_public_key"]
	if pem.length() > 2048 or not pem.begins_with("-----BEGIN PUBLIC KEY-----"):
		return null
	var key := CryptoKey.new()
	if key.load_from_string(pem,true) != OK:
		return null
	return key

static func validate_visual(d: Variant) -> Dictionary:
	if not d is Dictionary:
		return {}
	if d.get("schema") == 1:
		if d.size() != 2:
			return {}
	elif d.get("schema") == 2:
		if d.size() != 3 or d.get("shore_texture") != "rgb64":
			return {}
	elif d.get("schema") == 3:
		if d.size() != 4 or d.get("shore_texture") != "rgb64" or d.get("crown_mesh") != "tri-f32":
			return {}
	else:
		return {}
	var speed: Variant = d.get("flow_speed")
	if not (speed is int or speed is float) or not is_finite(float(speed)) or float(speed) < 0.1 or float(speed) > 2.0:
		return {}
	var config: Dictionary = {"flow_speed":float(speed)}
	# JSON numbers are floats in Godot; explicit equality matches both encodings.
	if d.get("schema") == 2 or d.get("schema") == 3:
		config["shore_texture"] = "rgb64"
	if d.get("schema") == 3:
		config["crown_mesh"] = "tri-f32"
	return config

# Deliberately accept only bounded triangle coordinates, not executable
# Godot resources, serialized objects or arbitrary imported scenes.
static func mesh_from_bytes(data: PackedByteArray) -> ArrayMesh:
	if data.is_empty() or data.size() % TRIANGLE_BYTES != 0 or data.size() > MAX_MESH_TRIANGLES * TRIANGLE_BYTES:
		return null
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	for offset in range(0,data.size(),TRIANGLE_BYTES):
		var tri := PackedVector3Array()
		for j in range(3):
			var pos: int = offset+j*12
			var p := Vector3(data.decode_float(pos),data.decode_float(pos+4),data.decode_float(pos+8))
			if not p.is_finite() or absf(p.x) > 0.75 or absf(p.y) > 0.75 or absf(p.z) > 0.75:
				return null
			tri.append(p)
		var n: Vector3 = (tri[2]-tri[0]).cross(tri[1]-tri[0])
		if n.length_squared() < 0.0000000001:
			return null
		n = n.normalized()
		for p in tri:
			vertices.append(p)
			normals.append(n)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh if mesh.get_surface_count() == 1 else null

static func read_visual(prefix: String) -> Dictionary:
	var file := FileAccess.open(prefix+"ros-visual.json",FileAccess.READ)
	if file == null:
		return {}
	if file.get_length() > MAX_VISUAL_BYTES:
		file.close()
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	var config: Dictionary = validate_visual(parsed)
	if config.has("shore_texture"):
		var texture_file := FileAccess.open(prefix+"shore.rgb",FileAccess.READ)
		if texture_file == null:
			return {}
		if texture_file.get_length() != SHORE_BYTES:
			texture_file.close()
			return {}
		var data: PackedByteArray = texture_file.get_buffer(SHORE_BYTES)
		texture_file.close()
		if data.size() != SHORE_BYTES:
			return {}
		var image := Image.create_from_data(SHORE_SIDE,SHORE_SIDE,false,Image.FORMAT_RGB8,data)
		if image == null or image.is_empty():
			return {}
		config["shore_texture"] = ImageTexture.create_from_image(image)
		if config["shore_texture"] == null:
			return {}
	if config.has("crown_mesh"):
		var mesh_file := FileAccess.open(prefix+"crown.tri",FileAccess.READ)
		if mesh_file == null:
			return {}
		var length: int = mesh_file.get_length()
		if length <= 0 or length > MAX_MESH_TRIANGLES*TRIANGLE_BYTES or length % TRIANGLE_BYTES != 0:
			mesh_file.close()
			return {}
		var bytes: PackedByteArray = mesh_file.get_buffer(length)
		mesh_file.close()
		if bytes.size() != length:
			return {}
		var crown: ArrayMesh = mesh_from_bytes(bytes)
		if crown == null:
			return {}
		config["crown_mesh"] = crown
	return config

static func apply_visual(config: Dictionary, material: ShaderMaterial, shore: ShaderMaterial = null, crown_batch: MultiMesh = null, base_crown: Mesh = null) -> bool:
	if config.is_empty() or material == null or (config.has("shore_texture") and shore == null):
		return false
	if config.has("crown_mesh") and (crown_batch == null or base_crown == null or not config["crown_mesh"] is Mesh):
		return false
	if crown_batch != null and base_crown == null:
		return false
	material.set_shader_parameter("flow_speed",float(config["flow_speed"]))
	if shore != null:
		shore.set_shader_parameter("shore_detail",config.get("shore_texture"))
		shore.set_shader_parameter("use_shore_detail",config.has("shore_texture"))
	if crown_batch != null:
		crown_batch.mesh = config.get("crown_mesh",base_crown)
	return true

# Apply only validated visual resources, not arbitrary scripts or scene files.
# The boot journal records a trial before mounting. Keep mounted files until exit.
# On any rejection restore the exact old material value and keep the last good revision.
func activate_hot(material: ShaderMaterial, shore: ShaderMaterial = null, crown_batch: MultiMesh = null, base_crown: Mesh = null) -> bool:
	if boot == null or not boot.ready or material == null:
		return false
	var candidate: int = int(boot.state["candidate"])
	if candidate <= revision or bool(boot.state["trial"]):
		return false
	var old_speed: Variant = material.get_shader_parameter("flow_speed")
	if not (old_speed is float or old_speed is int) or not is_finite(float(old_speed)):
		return false
	if boot.begin_boot() != candidate:
		return false
	var d: Dictionary = Pack.inspect_staged(boot.base_code,candidate,boot.trusted_key,0)
	var config: Dictionary = {}
	if not d.is_empty():
		var path: String = Pack.revision_directory(boot.base_code,candidate).path_join("content.pck")
		if ProjectSettings.load_resource_pack(path,false):
			config = read_visual(str(d["prefix"]))
	if config.is_empty():
		boot.reject_boot(candidate)
		return false
	var old_texture: Variant = shore.get_shader_parameter("shore_detail") if shore != null else null
	var old_enabled: Variant = shore.get_shader_parameter("use_shore_detail") if shore != null else false
	var old_mesh: Mesh = crown_batch.mesh if crown_batch != null else null
	if not apply_visual(config,material,shore,crown_batch,base_crown):
		boot.reject_boot(candidate)
		return false
	var applied: Variant = material.get_shader_parameter("flow_speed")
	if not (applied is float or applied is int) or not is_equal_approx(float(applied),float(config["flow_speed"])) or not boot.confirm_boot(candidate):
		material.set_shader_parameter("flow_speed",old_speed)
		if shore != null:
			shore.set_shader_parameter("shore_detail",old_texture)
			shore.set_shader_parameter("use_shore_detail",old_enabled)
		if crown_batch != null:
			crown_batch.mesh = old_mesh
		boot.reject_boot(candidate)
		return false
	revision = candidate
	visual = config
	return true

func prepare(base: int, key: CryptoKey) -> Dictionary:
	revision = 0
	visual.clear()
	boot = null
	if key == null or base <= 0:
		return {}
	boot = Boot.new(base,key)
	if not boot.ready:
		return {}
	# At most candidate, active and previous. Never mount over APK resources.
	for attempt in range(3):
		var selected: int = boot.begin_boot()
		if selected == 0:
			return {}
		var descriptor: Dictionary = Pack.inspect_staged(base,selected,key,0)
		if not descriptor.is_empty():
			var path: String = Pack.revision_directory(base,selected).path_join("content.pck")
			if ProjectSettings.load_resource_pack(path,false):
				var config: Dictionary = read_visual(str(descriptor["prefix"]))
				if not config.is_empty():
					revision = selected
					visual = config
					return visual.duplicate()
		if not boot.reject_boot(selected):
			return {}
	return {}

# Called by the main scene only after the selected content was applied and
# startup finished. Confirming the already active revision is a no-op.
func confirm_ready() -> bool:
	if boot == null or revision <= 0 or visual.is_empty():
		return false
	if int(boot.state["active"]) == revision and not boot.state["trial"]:
		return true
	return boot.confirm_boot(revision)
