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
var rod_length: float = 2.05
var active_key: String = ""
var last_angle: float = -1.0
var last_screen: Vector2 = Vector2.ZERO
var last_visible: bool = false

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

func model_instance(entry: Dictionary) -> Node3D:
	var packed: PackedScene = load(MODEL_ROOT + str(entry["file"])) as PackedScene
	if packed == null:
		return null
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
	reel.position = v3(rd["mount"])
	rod_length = float(rd["length"])
	guide_tip = v3(rd["guides"].back())
	motion = rl["motionRig"]
	parts.clear()
	for name in ["handle","rotor","spool","shaft"]:
		var part: Node3D = reel.find_child(name,true,false) as Node3D
		if part != null:
			parts[name] = {"node":part,"rest":part.transform}
	active_key = key
	last_angle = -1.0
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

func update_view(mode: String, r: int, e: int, angle: float, screen: Vector2, visible_now: bool) -> bool:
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
	var rect: Rect2 = composite_rect(screen)
	var uv: Vector2 = camera.unproject_position(guide_tip)/Vector2(view.size)
	return rect.position+uv*rect.size
