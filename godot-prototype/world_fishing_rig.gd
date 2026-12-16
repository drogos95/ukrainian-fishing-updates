extends Node3D
# Shared-world tackle prototype. The imported GLBs use metres and +X along the blank.
# The legacy catch state machine still owns catches, inventory and rewards.
const NativeRig = preload("res://native_rig_3d.gd")
const Physics = preload("res://fishing_physics.gd")
const GRAVITY := Vector3(0.0, -Physics.G, 0.0)
var provider: NativeRig
var camera: Camera3D
var assembly: Node3D
var rod: Node3D
var reel: Node3D
var guides: Array[Vector3] = []
var key: String = ""
var line_instance: MeshInstance3D
var line_mesh: ImmediateMesh
var line_material: StandardMaterial3D
var marker: Node3D
var float_body: MeshInstance3D
var float_tip: MeshInstance3D
var lure: MeshInstance3D
var cast_started: bool = false
var airborne: bool = false
var launch: Vector3 = Vector3.ZERO
var target: Vector3 = Vector3.ZERO
var velocity: Vector3 = Vector3.ZERO
var flight_time: float = 0.0
var flight_elapsed: float = 0.0

func setup(source: NativeRig, world_camera: Camera3D) -> void:
	provider = source
	camera = world_camera
	assembly = Node3D.new()
	add_child(assembly)
	line_mesh = ImmediateMesh.new()
	line_instance = MeshInstance3D.new()
	line_instance.mesh = line_mesh
	line_material = StandardMaterial3D.new()
	line_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_material.albedo_color = Color(0.83,0.86,0.83)
	line_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(line_instance)
	marker = Node3D.new()
	add_child(marker)
	float_body = marker_part(Vector3(0,0.025,0),0.014,0.05,Color.WHITE)
	float_tip = marker_part(Vector3(0,0.07,0),0.007,0.06,Color("#e63b30"))
	lure = marker_part(Vector3.ZERO,0.019,0.038,Color("#827d66"))
	reset_cast()
	hide()

func marker_part(at: Vector3, radius: float, height: float, tint: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 8
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mesh.material = mat
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	marker.add_child(part)
	return part

func equip(mode: String, rod_index: int, reel_index: int) -> bool:
	var requested: String = "%s:%d:%d" % [mode,rod_index,reel_index]
	if requested == key and is_instance_valid(rod) and is_instance_valid(reel):
		return true
	var entries: Array = provider.manifest["rods"].get(mode,[])
	var reels: Array = provider.manifest["reels"]
	if rod_index < 0 or rod_index >= entries.size() or reel_index < 0 or reel_index >= reels.size():
		return false
	var entry: Dictionary = entries[rod_index]
	var next_rod: Node3D = provider.model_instance(entry)
	var next_reel: Node3D = provider.model_instance(reels[reel_index])
	if next_rod == null or next_reel == null:
		if next_rod != null:
			next_rod.free()
		if next_reel != null:
			next_reel.free()
		return false
	if is_instance_valid(rod):
		rod.free()
	if is_instance_valid(reel):
		reel.free()
	rod = next_rod
	reel = next_reel
	assembly.add_child(rod)
	assembly.add_child(reel)
	reel.position = NativeRig.v3(entry["mount"])
	provider.apply_rod_body(rod,mode,rod_index)
	provider.apply_reel_body(reel,reel_index)
	guides.clear()
	for p in entry["guides"]:
		guides.append(NativeRig.v3(p))
	key = requested
	reset_cast()
	return not guides.is_empty()

func aim(point: Vector3, has_target: bool) -> void:
	# Temporary hand anchor relative to camera, until the character skeleton exists.
	var hand: Vector3 = camera.global_transform * Vector3(0.27,-0.55,-0.55)
	var direction: Vector3 = point-hand if has_target else -camera.global_basis.z
	direction.y = 0.0
	if direction.length_squared() < 0.00001:
		direction = Vector3.FORWARD
	direction = direction.normalized()
	direction.y = 0.22
	var x: Vector3 = direction.normalized()
	var z: Vector3 = x.cross(Vector3.UP).normalized()
	var y: Vector3 = z.cross(x).normalized()
	assembly.global_transform = Transform3D(Basis(x,y,z),hand)

static func launch_velocity(from: Vector3, to: Vector3, duration: float) -> Vector3:
	return (to-from-0.5*GRAVITY*duration*duration)/duration

static func flight_position(from: Vector3, initial_velocity: Vector3, seconds: float) -> Vector3:
	return from+initial_velocity*seconds+0.5*GRAVITY*seconds*seconds

func tip_world() -> Vector3:
	return assembly.to_global(guides.back()) if not guides.is_empty() else assembly.global_position

func start_cast(point: Vector3, mode: String) -> void:
	launch = tip_world()
	target = point
	var horizontal: Vector3 = target-launch
	horizontal.y = 0.0
	# Target-selected ballistic arc; not yet a hand-release or wind/drag solver.
	flight_time = maxf(0.45,sqrt(2.0*horizontal.length()/Physics.G))
	velocity = launch_velocity(launch,target,flight_time)
	flight_elapsed = 0.0
	airborne = true
	cast_started = true
	float_body.visible = mode == "float"
	float_tip.visible = mode == "float"
	lure.visible = mode != "float"
	marker.global_position = launch
	marker.show()
	line_instance.show()
	refresh_line()

func refresh_line() -> void:
	line_mesh.clear_surfaces()
	if guides.is_empty():
		return
	line_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP,line_material)
	for p in guides:
		line_mesh.surface_add_vertex(to_local(assembly.to_global(p)))
	line_mesh.surface_add_vertex(to_local(marker.global_position))
	line_mesh.surface_end()

func advance_flight(delta: float) -> void:
	if not airborne or not is_finite(delta) or delta <= 0.0 or delta > 0.25:
		return
	flight_elapsed = minf(flight_time,flight_elapsed+delta)
	airborne = flight_elapsed < flight_time
	marker.global_position = flight_position(launch,velocity,flight_elapsed) if airborne else target
	refresh_line()

func reset_cast() -> void:
	cast_started = false
	airborne = false
	if is_instance_valid(marker):
		marker.hide()
	if is_instance_valid(line_instance):
		line_instance.hide()

func sync(mode: String, rod_index: int, reel_index: int, active_cast: bool, point: Vector3, delta: float) -> bool:
	if not equip(mode,rod_index,reel_index):
		hide()
		return false
	show()
	if not active_cast or not point.is_finite():
		if cast_started:
			reset_cast()
		aim(Vector3.ZERO,false)
		return true
	if not cast_started:
		aim(point,true)
		start_cast(point,mode)
	advance_flight(delta)
	return true
