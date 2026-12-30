extends Node
# Exact original mesh geometry. Perspective camera follows r247; native
# material lighting is an approximation of the original WebGL shader.
const MODEL_ROOT: String = "res://assets/rig3d/"
var manifest: Dictionary = {}
var view: SubViewport
var world: Node3D
var camera: Camera3D
var rod: Node3D
var reel: Node3D
var parts: Dictionary = {}
var motion: Dictionary = {}
var guide_tip: Vector3 = Vector3.ZERO
var guide_points: Array[Vector3] = []
var flex_materials: Array[ShaderMaterial] = []
var flex_shader: Shader
var flex_start: float = 0.34
var bend_pixels: float = 0.0
var flex_top: float = 0.0
var flex_bottom: float = 1.0
var reel_angle: float = 0.0
var reel_mount: Vector3 = Vector3.ZERO
var rod_length: float = 2.05
var active_key: String = ""
var last_angle: float = -1.0
var last_screen: Vector2 = Vector2.ZERO
var last_visible: bool = false
var reel_body_overrides: Dictionary = {}
var rod_body_overrides: Dictionary = {}

func set_rod_body_overrides(bodies: Dictionary) -> void:
	rod_body_overrides = bodies.duplicate()
	active_key = ""

# Keep the imported assembly, pivots and animated parts. Only the static
# body mesh is replaced, fitted to its original local-space bounds.
func set_reel_body_overrides(bodies: Dictionary) -> void:
	reel_body_overrides = bodies.duplicate()
	active_key = ""

static func fit_body_mesh(source: ArrayMesh, bounds: AABB) -> ArrayMesh:
	if source == null or source.get_surface_count() != 1:
		return null
	var original: AABB = source.get_aabb()
	if original.size.x <= 0.0 or original.size.y <= 0.0 or original.size.z <= 0.0 or bounds.size.x <= 0.0 or bounds.size.y <= 0.0 or bounds.size.z <= 0.0:
		return null
	var vertices: PackedVector3Array = source.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var normals := PackedVector3Array()
	for i in range(vertices.size()):
		vertices[i] = bounds.position + (vertices[i]-original.position)/original.size*bounds.size
	for i in range(0,vertices.size(),3):
		var normal: Vector3 = (vertices[i+2]-vertices[i]).cross(vertices[i+1]-vertices[i]).normalized()
		for j in range(3):
			normals.append(normal)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var fitted := ArrayMesh.new()
	fitted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return fitted

func apply_reel_body(node: Node3D, index: int) -> void:
	apply_static_body(node,reel_body_overrides.get("reel-%d" % index))

func apply_rod_body(node: Node3D, mode: String, index: int) -> void:
	# The artist must preserve visual guide placement in the normalized mesh.
	# The physical/line anchors are always taken from the original manifest.
	apply_static_body(node,rod_body_overrides.get("rod-%s-%d" % [mode,index]))

func apply_static_body(node: Node3D, source: ArrayMesh) -> void:
	if source == null:
		return
	var body: MeshInstance3D = node.find_child("static",true,false) as MeshInstance3D
	if body == null or body.mesh == null or body.mesh.get_surface_count() == 0:
		return
	var fitted: ArrayMesh = fit_body_mesh(source,body.mesh.get_aabb())
	if fitted == null:
		return
	var material: Material = body.get_active_material(0)
	fitted.surface_set_material(0,material)
	body.mesh = fitted

func initialize() -> bool:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MODEL_ROOT + "manifest.json"))
	if not parsed is Dictionary:
		return false
	manifest = parsed
	if not manifest.get("rods") is Dictionary or not manifest.get("reels") is Array:
		return false
	if manifest["reels"].size() != 6:
		return false
	for spec in [["float",6],["spin",6],["feeder",4]]:
		if manifest["rods"].get(spec[0],[]).size() != spec[1]:
			return false
	flex_shader = Shader.new()
	flex_shader.code = """shader_type spatial;
render_mode cull_disabled;
uniform vec4 original_color : source_color = vec4(1.0);
uniform float original_metallic = 0.0;
uniform float original_roughness = 0.5;
uniform float bend_ndc = 0.0;
uniform float top_ndc = 1.0;
uniform float bottom_ndc = -1.0;
uniform float flex_start = 0.34;
void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float y = clip.y / clip.w;
	float t = clamp((y-bottom_ndc)/max(0.001,top_ndc-bottom_ndc),0.0,1.0);
	float f = clamp((t-flex_start)/(1.0-flex_start),0.0,1.0);
	clip.x += bend_ndc*f*f*clip.w;
	POSITION = clip;
}
void fragment() {
	ALBEDO = original_color.rgb;
	METALLIC = original_metallic;
	ROUGHNESS = original_roughness;
}"""
	view = SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.size = Vector2i(393,462)
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.msaa_3d = Viewport.MSAA_2X
	add_child(view)
	world = Node3D.new()
	view.add_child(world)
	var env := WorldEnvironment.new()
	var resource := Environment.new()
	resource.background_mode = Environment.BG_CLEAR_COLOR
	resource.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	resource.ambient_light_color = Color(0.87,0.90,0.94)
	resource.ambient_light_energy = 0.85
	env.environment = resource
	world.add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38,-38,0)
	light.light_energy = 1.35
	world.add_child(light)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-15,120,0)
	fill.light_energy = 0.55
	world.add_child(fill)
	camera = Camera3D.new()
	camera.fov = 38.0
	camera.near = 0.02
	camera.far = 30.0
	world.add_child(camera)
	camera.current = true
	return true

static func v3(raw: Array) -> Vector3:
	return Vector3(float(raw[0]),float(raw[1]),float(raw[2]))

# Share the GLB and its immutable resources across the menu and world
# instances. Keep only the active rod/reel pair.
var _models := {}
func model_instance(entry: Dictionary) -> Node3D:
	var path := MODEL_ROOT + str(entry["file"])
	var packed: PackedScene = _models.get(path)
	if packed==null:
		packed = load(path) as PackedScene
		if packed==null:
			return null
	else:
		_models.erase(path)
	_models[path] = packed
	if _models.size()>2:
		_models.erase(_models.keys()[0])
	var node: Node = packed.instantiate()
	if not node is Node3D:
		node.free()
		return null
	return node as Node3D

func verify_models() -> bool:
	var count: int = 0
	for mode in manifest["rods"]:
		for entry in manifest["rods"][mode]:
			var node: Node3D = model_instance(entry)
			if node == null:
				return false
			var ok: bool = node.find_child("static",true,false) is MeshInstance3D
			node.free()
			if not ok or entry["guides"].size() < 7:
				return false
			count += 1
	for entry in manifest["reels"]:
		var node: Node3D = model_instance(entry)
		if node == null:
			return false
		var ok: bool = true
		for part in ["static","shaft","spool","rotor","handle"]:
			if not node.find_child(part,true,false) is MeshInstance3D:
				ok = false
		node.free()
		if not ok:
			return false
		count += 1
	_models.clear()
	return count == 22

func equip(mode: String, r: int, e: int) -> bool:
	var rod_entries: Array = manifest["rods"].get(mode,[])
	if r < 0 or r >= rod_entries.size() or e < 0 or e >= manifest["reels"].size():
		return false
	var key: String = "%s:%d:%d" % [mode,r,e]
	if key == active_key:
		return false
	var rd: Dictionary = rod_entries[r]
	var rl: Dictionary = manifest["reels"][e]
	var new_rod: Node3D = model_instance(rd)
	var new_reel: Node3D = model_instance(rl)
	if new_rod == null or new_reel == null:
		if new_rod != null:
			new_rod.free()
		if new_reel != null:
			new_reel.free()
		return false
	if is_instance_valid(rod):
		world.remove_child(rod)
		rod.queue_free()
	if is_instance_valid(reel):
		world.remove_child(reel)
		reel.queue_free()
	rod = new_rod
	reel = new_reel
	world.add_child(rod)
	world.add_child(reel)
	reel_mount = v3(rd["mount"])
	reel.position = reel_mount
	rod_length = float(rd["length"])
	guide_points.clear()
	for p in rd["guides"]:
		guide_points.append(v3(p))
	guide_tip = guide_points.back()
	flex_start = 0.54 if mode == "feeder" else 0.34
	flex_materials.clear()
	apply_reel_body(reel,e)
	apply_rod_body(rod,mode,r)
	install_flex_materials(rod)
	install_flex_materials(reel)
	motion = rl["motionRig"]
	parts.clear()
	for name in ["handle","rotor","spool","shaft"]:
		var part: Node3D = reel.find_child(name,true,false) as Node3D
		if part != null:
			parts[name] = {"node":part,"rest":part.transform}
	active_key = key
	last_angle = -1.0
	bend_pixels = -1.0
	return true

func update_camera(screen: Vector2) -> void:
	var base_h: float = minf(screen.y,roundf(screen.x/0.85))
	view.size = Vector2i(maxi(1,roundi(screen.x)),maxi(1,roundi(base_h)))
	var focus := Vector3(rod_length*0.40,0,0)
	var yaw: float = deg_to_rad(-7.04)
	var pitch: float = deg_to_rad(34.02)
	var d: float = rod_length*1.06
	var eye: Vector3 = focus + Vector3(-cos(yaw)*cos(pitch),sin(pitch),sin(yaw)*cos(pitch))*d
	var direction: Vector3 = (focus-eye).normalized()
	var right: Vector3 = direction.cross(Vector3.UP).normalized()
	var up: Vector3 = right.cross(direction)
	var pan: Vector3 = right*(-0.40*d*0.38) + up*(0.11*d*0.38)
	camera.position = eye+pan
	camera.look_at(focus+pan,Vector3.UP)

func pose_part(name: String, pivot: Vector3, rotation_basis: Basis, offset: Vector3 = Vector3.ZERO) -> void:
	if not parts.has(name):
		return
	var part: Node3D = parts[name]["node"]
	var rest: Transform3D = parts[name]["rest"]
	part.transform = Transform3D(rotation_basis,pivot-rotation_basis*pivot+offset)*rest

func animate_reel(angle: float) -> void:
	reel_angle = angle
	var anchor: Vector3 = v3(motion["anchor"])
	var sc: float = float(motion["sc"])
	var cy: float = float(motion["cy"])
	var rotor_pivot: Vector3 = anchor + Vector3(0,cy*sc,0)
	var handle_pivot: Vector3 = anchor + v3(motion["hubEnd"])*sc
	pose_part("rotor",rotor_pivot,Basis(Vector3.RIGHT,angle))
	pose_part("handle",handle_pivot,Basis(Vector3.BACK,angle/5.0))
	var dx: float = 0.004*sin(angle/2.5)*sc
	pose_part("spool",Vector3.ZERO,Basis.IDENTITY,Vector3(dx,0,0))
	var shaft_start: Vector3 = anchor+Vector3(0.029*sc,0,0)
	var shaft_scale: float = 1.0+dx/maxf(0.001,(float(motion["front"])+0.018-0.029)*sc)
	pose_part("shaft",shaft_start,Basis.from_scale(Vector3(shaft_scale,1,1)))

func update_view(mode: String, r: int, e: int, angle: float, screen: Vector2, visible_now: bool, bend: float = 0.0) -> bool:
	var changed: bool = last_visible != visible_now
	last_visible = visible_now
	if not visible_now:
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return changed
	var equipped: bool = equip(mode,r,e)
	if not has_active_model():
		return changed
	var resized: bool = last_screen != screen
	if equipped or resized:
		update_camera(screen)
		last_screen = screen
	if equipped or not is_equal_approx(last_angle,angle):
		animate_reel(angle)
		last_angle = angle
		changed = true
	if equipped or resized or not is_equal_approx(bend_pixels,bend):
		update_flex(bend)
		changed = true
	if changed or equipped or resized:
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
	return changed or equipped or resized

func has_active_model() -> bool:
	return is_instance_valid(rod) and is_instance_valid(reel)

func texture() -> Texture2D:
	return view.get_texture()

func composite_rect(screen: Vector2) -> Rect2:
	var base_h: float = minf(screen.y,roundf(screen.x/0.85))
	var scaled: Vector2 = Vector2(screen.x,base_h)*1.30
	return Rect2(Vector2(screen.x-scaled.x+minf(24.0,screen.x*0.05),screen.y-scaled.y),scaled)

func line_tip(screen: Vector2) -> Vector2:
	return project_flexed(guide_tip,screen)

# Same projected quadratic warp as the original r247 WebGL vertex shader.
# Meshes stay immutable; the shader and projected line share the same function.
static func flex_shift(y: float, bottom: float, top: float, amount: float, start: float) -> float:
	var t: float = clampf((bottom-y)/maxf(1.0,bottom-top),0.0,1.0)
	var f: float = clampf((t-start)/(1.0-start),0.0,1.0)
	return amount*f*f

func install_flex_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var instance: MeshInstance3D = node
		for i in range(instance.mesh.get_surface_count()):
			var original: Material = instance.get_active_material(i)
			var material := ShaderMaterial.new()
			material.shader = flex_shader
			if original is StandardMaterial3D:
				material.set_shader_parameter("original_color",original.albedo_color)
				material.set_shader_parameter("original_metallic",original.metallic)
				material.set_shader_parameter("original_roughness",original.roughness)
			instance.set_surface_override_material(i,material)
			flex_materials.append(material)
	for child in node.get_children():
		install_flex_materials(child)

func update_flex(bend: float) -> void:
	bend_pixels = bend
	flex_top = camera.unproject_position(guide_tip).y
	flex_bottom = camera.unproject_position(Vector3.ZERO).y
	# Match the CPU warp's minimum denominator of one viewport pixel.
	var bottom_ndc: float = 1.0-2.0*flex_bottom/float(view.size.y)
	var top_ndc: float = bottom_ndc+2.0*maxf(1.0,flex_bottom-flex_top)/float(view.size.y)
	for material in flex_materials:
		material.set_shader_parameter("bend_ndc",2.0*bend_pixels/float(view.size.x))
		material.set_shader_parameter("top_ndc",top_ndc)
		material.set_shader_parameter("bottom_ndc",bottom_ndc)
		material.set_shader_parameter("flex_start",flex_start)

func project_flexed(p: Vector3,screen: Vector2) -> Vector2:
	var projected: Vector2 = camera.unproject_position(p)
	projected.x += flex_shift(projected.y,flex_bottom,flex_top,bend_pixels,flex_start)
	var rect: Rect2 = composite_rect(screen)
	return rect.position+projected/Vector2(view.size)*rect.size

func roller_world() -> Vector3:
	var anchor: Vector3 = v3(motion["anchor"])
	var sc: float = float(motion["sc"])
	var cy: float = float(motion["cy"])
	var pivot := Vector3(0,cy,0)
	var local: Vector3 = v3(motion["rollerLocal"])
	return reel_mount+anchor+(pivot+Basis(Vector3.RIGHT,reel_angle)*(local-pivot))*sc

func line_route(screen: Vector2) -> PackedVector2Array:
	var result := PackedVector2Array()
	if not has_active_model():
		return result
	result.append(project_flexed(roller_world(),screen))
	for p in guide_points:
		result.append(project_flexed(p,screen))
	return result

func verify_flex_model() -> bool:
	if not is_zero_approx(flex_shift(100.0,100.0,0.0,30.0,0.34)):
		return false
	if not is_equal_approx(flex_shift(0.0,100.0,0.0,30.0,0.34),30.0):
		return false
	if not is_zero_approx(flex_shift(70.0,100.0,0.0,30.0,0.54)):
		return false
	# Check model-independent shader/route formula for every rod family.
	for start in [0.34,0.54]:
		for y in [100.0,75.0,50.0,25.0,0.0]:
			var t: float = clampf((100.0-y)/100.0,0.0,1.0)
			var u: float = clampf((t-start)/(1.0-start),0.0,1.0)
			if not is_equal_approx(flex_shift(y,100.0,0.0,38.0,start),38.0*u*u):
				return false
	return true
