extends Node3D
# Shared-world tackle prototype. The imported GLBs use metres and +X along the blank.
# The legacy catch state machine still owns catches, inventory and rewards.
const NativeRig = preload("res://native_rig_3d.gd")
const RiverFish = preload("res://river_fish.gd")
const HookedCatch = preload("res://hooked_catch.gd")
const Physics = preload("res://fishing_physics.gd")
const LineCurve = preload("res://fishing_line_curve.gd")
const AirLine = preload("res://airborne_fishing_line.gd")
const FisherSkeleton = preload("res://fisher_skeleton.gd")
const LandingNet = preload("res://ros_landing_net.gd")
const Bobber = preload("res://ros_bobber.gd")
const GRAVITY := Vector3(0.0, -Physics.G, 0.0)
var provider: NativeRig
var camera: Camera3D
var assembly: Node3D
var fisher: FisherSkeleton
var angler: MeshInstance3D
var rod: Node3D
var reel: Node3D
var guides: Array[Vector3] = []
var guide_inner_radii_m := PackedFloat64Array()
var key: String = ""
var line_instance: MeshInstance3D
var line_mesh: ImmediateMesh
var line_material: StandardMaterial3D
var marker: Node3D
var float_body: MeshInstance3D
var float_tip: MeshInstance3D
var lure: MeshInstance3D
var bobber := Bobber.new()
var landing_net: LandingNet
var cast_started: bool = false
var airborne: bool = false
var launch: Vector3 = Vector3.ZERO
var target: Vector3 = Vector3.ZERO
var velocity: Vector3 = Vector3.ZERO
var flight_time: float = 0.0
var flight_elapsed: float = 0.0
var flight_accumulator_s: float = 0.0
var air_line: AirLine = AirLine.new()
var cast_wind_mps: Vector3 = Vector3.ZERO
# Target-assisted cast prototype. The hand motion is prescribed, while blank
# lag is a single physical oscillator. No calibrated muscle torque yet.
const BACK_STEPS: int = 36
const FORWARD_STEPS: int = 24
const SWING_ANGLE_RAD: float = 0.95
var winding_up: bool = false
var swing_tick: int = 0
var swing_basis: Basis = Basis.IDENTITY
var swing_grip: Vector3 = Vector3.ZERO
var swing_rest_tip: Vector3 = Vector3.ZERO
var swing_tip_velocity: Vector3 = Vector3.ZERO
var swing_deflection_m: float = 0.0
var swing_deflection_speed_mps: float = 0.0
var swing_energy_j: float = 0.0
var cast_mass_kg: float = 0.08
var cast_stiffness_npm: float = 75.0
var cast_damping_ns_pm: float = 1.5
# Generic test tackle, not measured specifications for the catalog.
const SPOOL_RADIUS_M: float = 0.025
const REEL_RATIO: float = 5.0
const HANDLE_RPS: float = 1.0
var spool_radius_m := SPOOL_RADIUS_M
var load_model: Physics = Physics.new()
var rod_length_m: float = 2.0
var bend_direction: Vector3 = Vector3.DOWN
var tip_shift_m: float = 0.0
var rod_shader: Shader
var rod_materials: Array[ShaderMaterial] = []
var reel_parts: Dictionary = {}
var reel_motion: Dictionary = {}
var rotor_angle: float = 0.0
var payout_angle: float = 0.0
var handle_grip_blend: float = 0.0
# Open-bail routing is currently tied to the airborne phase. The actual bail
# mesh is part of the imported rotor and has no separate hinge animation.
var bail_open: bool = false
var rendered_line_route: PackedVector3Array = PackedVector3Array()
var route_material_m: PackedFloat64Array = PackedFloat64Array()
# Historical names retained for update compatibility. The endpoint now moves
# in 3D through the air/water interface. Volumes and drag areas are provisional.
var surface_mass_kg: float = 0.08
var surface_drag_area_m2: float = 0.006
var tackle_volume_m3: float = 0.000016
var tackle_half_height_m: float = 0.025
var tackle_mode: String = "feeder"
# Use the Ros bed query when present, otherwise the location depth limit.
var bottom_depth_m: float = 5.5
var bed_depth_at: Callable
const BED_FRICTION: float = 0.35
var surface_current_mps: Vector3 = Vector3.ZERO
var surface_velocity_mps: Vector3 = Vector3.ZERO
var surface_accumulator_s: float = 0.0
var surface_allowed: Callable
var water_ripple: Callable
var hooked: HookedCatch
var visitor := preload("res://ros_encounter.gd").new()
var fish_mesh: RiverFish
var leader_m: float = 1.0
var next_ripple_s: float = 0.0
var bite_active: bool = false
var bite_elapsed_s: float = 0.0
const NET_REACH_M: float = 0.95
const NET_DEPTH_M: float = 0.55
# Catalog order: three monofilaments and three braided lines.
const LINE_MM = [0.18, 0.25, 0.30, 0.20, 0.35, 0.50]
var equipped_line: int = -1
var equipped_limit_kg: float = 0.0
var drag_fraction: float = 0.60
# Provisional monofilament density, not a measured catalog value.
const LINE_DENSITY_KGM3: float = 1140.0
const LINE_DRAG_CD: float = 1.2
var free_line_points: PackedVector3Array = PackedVector3Array()
var free_line_mass_kg: float = 0.0
var submerged_line_m: float = 0.0
var line_length_residual_m: float = 0.0
var line_sample_tick: int = 0

func setup(source: NativeRig, world_camera: Camera3D) -> void:
	provider = source
	camera = world_camera
	rod_shader = Shader.new()
	# All imported rod vertices are in blank-local metres. Transform in model
	# space, not clip/screen space; guides use the same cubic shape on the CPU.
	rod_shader.code = """shader_type spatial;
render_mode cull_disabled;
uniform vec4 original_color : source_color = vec4(1.0);
uniform float original_metallic = 0.0;
uniform float original_roughness = 0.5;
uniform float length_m = 2.0;
uniform float grip_x_m = 0.0;
uniform float tip_shift_m = 0.0;
uniform vec3 bend_direction = vec3(0.0,-1.0,0.0);
varying vec3 blank_pos;
void vertex() {
	blank_pos = VERTEX;
	float t = clamp((VERTEX.x-grip_x_m) / length_m, 0.0, 1.0);
	float offset = tip_shift_m * t*t*(3.0-t)*0.5;
	float slope = tip_shift_m * (3.0*t-1.5*t*t) / length_m;
	// Integrate 1 - slope²/2 along the blank so the bent centreline
	// preserves arc length to second order. CPU guide anchors match.
	float loss = tip_shift_m*tip_shift_m/length_m * t*t*t*(1.5-1.125*t+0.225*t*t);
	VERTEX += bend_direction * offset - vec3(loss,0.0,0.0);
	NORMAL.x = (NORMAL.x - slope*dot(NORMAL,bend_direction))/(1.0-0.5*slope*slope);
	NORMAL = normalize(NORMAL);
}
void fragment() {
	// The original r247 palette was authored in display space and
	// exported as GLB baseColorFactor. Undo the extra transfer curve.
	vec3 paint = original_color.rgb;
	if (OUTPUT_IS_SRGB) { paint *= paint; }
	float x = blank_pos.x;
	float footprint = max(0.00001,fwidth(x));
	float detail = 1.0-smoothstep(0.003,0.018,footprint);
	// Lacquer has a long directional sheen. The fine fibres disappear
	// before one pixel spans an entire weave at the tip.
	float angle = dot(blank_pos.yz,vec2(824.0,427.0));
	float fibre = 0.5+0.5*sin(angle+1.5*sin(17.0*x));
	float sheen = 1.0-clamp(dot(VIEW,NORMAL),0.0,1.0);
	float varnish = 1.0-smoothstep(0.59,0.79,original_roughness);
	ALBEDO = paint*(0.93+detail*(fibre-0.5)*0.19)+vec3(0.05,0.075,0.084)*sheen*sheen*varnish;
	METALLIC = original_metallic;
	ROUGHNESS = max(0.14,original_roughness+detail*(fibre-0.5)*0.075);
	SPECULAR = 0.26+0.18*varnish;
}
"""
	fisher = FisherSkeleton.new()
	add_child(fisher)
	fisher.initialize()
	assembly = Node3D.new()
	add_child(assembly)
	line_mesh = ImmediateMesh.new()
	line_instance = MeshInstance3D.new()
	line_instance.mesh = line_mesh
	line_material = StandardMaterial3D.new()
	line_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_material.albedo_color = Color("#cad5c6")
	line_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line_material.vertex_color_use_as_albedo = true
	# Blend after the river surface, while retaining the depth test against
	# the float, the rod and the banks.
	line_material.render_priority = 1
	line_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(line_instance)
	marker = Node3D.new()
	add_child(marker)
	float_body = MeshInstance3D.new()
	float_tip = MeshInstance3D.new()
	marker.add_child(float_body)
	marker.add_child(float_tip)
	select_float(0)
	lure = marker_part(Vector3.ZERO,0.019,0.038,Color("#827d66"))
	reset_cast()
	hide()

func show_angler(enabled: bool) -> void:
	if enabled and not is_instance_valid(angler):
		angler = preload("res://fisher_mesh.gd").new().build(fisher,fisher.joint_rest)
	if is_instance_valid(angler):
		angler.visible = enabled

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
	# The GLB origin is the butt. Rotate the whole assembly at the reel
	# seat under the right palm, and measure beam levers from that grip.
	var mount: Vector3 = NativeRig.v3(entry["mount"])
	rod.position = Vector3.LEFT*mount.x
	reel.position = mount+rod.position
	provider.apply_rod_body(rod,mode,rod_index)
	provider.apply_reel_body(reel,reel_index)
	rod_length_m = maxf(0.1,float(entry["length"])-mount.x)
	rod_materials.clear()
	install_rod_materials(rod)
	reel_motion = reels[reel_index]["motionRig"]
	var dimensions: Dictionary = reels[reel_index].get("proportions",{})
	spool_radius_m = clampf(float(dimensions.get("spoolDiameterMm",SPOOL_RADIUS_M*2000.0))*0.0005,0.015,0.06)
	reel_parts.clear()
	for name in ["handle","rotor","spool","shaft"]:
		var part := reel.find_child(name,true,false) as Node3D
		if part != null:
			reel_parts[name] = {"node":part,"rest":part.transform}
	guides.clear()
	guide_inner_radii_m.clear()
	var apertures: Array = read_guide_apertures(entry)
	for aperture in apertures:
		guides.append(Vector3(aperture["center"])+rod.position)
		guide_inner_radii_m.append(float(aperture["inner"]))
	key = requested
	reset_cast()
	return not guides.is_empty()

# Original procedural renderer exports guidePoints at the LOWER CERAMIC
# LIP, not the centre! The exact source aperture is available in new packs.
# Reconstruct older manifests from the identical original R taper and
# exported first-guide diameter. No change to old APKs is required.
static func read_guide_apertures(entry: Dictionary) -> Array:
	var result: Array = []
	var lips: Array = entry["guides"]
	var apertures: Array = entry.get("apertures",[])
	var proportions: Dictionary = entry.get("proportions",{})
	var first_radius: float = float(proportions.get("firstGuideDiameterMm",0.0))*0.0005
	for i in range(lips.size()):
		if apertures.size()==lips.size():
			result.append({"center":NativeRig.v3(apertures[i]["center"]),"inner":float(apertures[i]["inner"])})
			continue
		# Original r247: R=(firstR-.0045)*(1-i/(N-1))^1.7+.0045;
		# liner major radius R-.002, tube radius .0012.
		var t: float = float(i)/maxf(1.0,float(lips.size()-1))
		var radius: float = (first_radius-0.0045)*pow(1.0-t,1.7)+0.0045
		var inner: float = radius-0.0032
		var lip: Vector3 = NativeRig.v3(lips[i])
		result.append({"center":lip+Vector3.UP*maxf(0.0,inner-0.0004),"inner":inner})
	return result

func aim(point: Vector3, has_target: bool) -> void:
	# Camera currently defines the standing location, not the rod transform.
	fisher.place_from_camera(camera)
	fisher.grip_target_world = camera.global_position+fisher.global_basis*Vector3(0.16,-0.39,-0.34)+fisher.walk_grip_offset()
	var hand: Vector3 = fisher.solve_grip(fisher.grip_target_world+fisher.grip_shift)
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
	set_grip_frame()
	update_fisher_pose()

func set_grip_frame() -> void:
	fisher.grip_basis_world = assembly.global_basis
	var sc: float = float(reel_motion["sc"])
	var hub: Vector3 = NativeRig.v3(reel_motion["anchor"])+NativeRig.v3(reel_motion["hubEnd"])*sc
	# Reserve room for a full crank turn. Do not oscillate the whole
	# rod to chase an unreachable left-hand target on every revolution.
	fisher.crank_center_offset = assembly.global_basis*(reel.position+hub+Vector3.FORWARD*0.033*sc)
	fisher.crank_radius_m = 0.062*sc

# Original r247 generator: crank B=hubEnd+[.062,0,-.020];
# knob tube runs B to B+[0,0,-.026]. Use its centre, transformed
# by exactly the same rotation and scale as the imported handle mesh.
func handle_knob_world() -> Vector3:
	if reel_motion.is_empty() or not is_instance_valid(reel):
		return assembly.to_global(Vector3(0.15,0,0))
	var anchor: Vector3 = NativeRig.v3(reel_motion["anchor"])
	var sc: float = float(reel_motion["sc"])
	var hub: Vector3 = NativeRig.v3(reel_motion["hubEnd"])*sc
	var offset := Vector3(0.062,0,-0.033)
	return reel.to_global(anchor+hub+Basis(Vector3.BACK,rotor_angle/REEL_RATIO)*(offset*sc))

func update_fisher_pose() -> void:
	# Solve right hand first so the left-hand target uses the final reel
	# transform, rather than the previous frame's grip location.
	assembly.global_position = fisher.solve_grip(fisher.grip_target_world+fisher.grip_shift)
	if not reel_motion.is_empty() and is_instance_valid(reel):
		var hub: Vector3 = NativeRig.v3(reel_motion["anchor"])+NativeRig.v3(reel_motion["hubEnd"])*float(reel_motion["sc"])
		fisher.support_target_world = reel.to_global(hub).lerp(handle_knob_world(),handle_grip_blend)
	else:
		fisher.support_target_world = assembly.to_global(Vector3(0.15,0.0,0.0))
	if hooked != null and hooked.netting:
		var phase := hooked.scoop_s/HookedCatch.SCOOP_S
		var reach := fisher.to_global(Vector3(-0.22,1.03+0.20*smoothstep(0.57,1.0,phase),-0.46))
		fisher.support_target_world = fisher.support_target_world.lerp(reach,smoothstep(0.0,0.25,phase))
	fisher.update_pose()
	assembly.global_position = fisher.wrist_world("right")

static func launch_velocity(from: Vector3, to: Vector3, duration: float) -> Vector3:
	return (to-from-0.5*GRAVITY*duration*duration)/duration

static func flight_position(from: Vector3, initial_velocity: Vector3, seconds: float) -> Vector3:
	return from+initial_velocity*seconds+0.5*GRAVITY*seconds*seconds

func install_rod_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var instance := node as MeshInstance3D
		instance.extra_cull_margin = rod_length_m * 0.1
		if instance.mesh != null:
			for i in range(instance.mesh.get_surface_count()):
				var old: Material = instance.get_active_material(i)
				var mat := ShaderMaterial.new()
				mat.shader = rod_shader
				mat.set_shader_parameter("length_m",rod_length_m)
				mat.set_shader_parameter("grip_x_m",-rod.position.x)
				if old is StandardMaterial3D:
					mat.set_shader_parameter("original_color",old.albedo_color)
					mat.set_shader_parameter("original_metallic",old.metallic)
					mat.set_shader_parameter("original_roughness",old.roughness)
				instance.set_surface_override_material(i,mat)
				rod_materials.append(mat)
	for child in node.get_children():
		install_rod_materials(child)

static func bent_point(p: Vector3, length_m: float, direction: Vector3, shift_m: float) -> Vector3:
	var t: float = clampf(p.x / length_m,0.0,1.0)
	var loss := shift_m*shift_m/length_m*t*t*t*(1.5-1.125*t+0.225*t*t)
	return p + direction * (shift_m * t*t*(3.0-t)*0.5) - Vector3.RIGHT*loss

func guide_world(p: Vector3) -> Vector3:
	return assembly.to_global(bent_point(p,rod_length_m,bend_direction,tip_shift_m))

func tip_world() -> Vector3:
	return guide_world(guides.back()) if not guides.is_empty() else assembly.global_position

func apply_bend() -> void:
	for mat in rod_materials:
		mat.set_shader_parameter("tip_shift_m",tip_shift_m)
		mat.set_shader_parameter("bend_direction",bend_direction)

func pose_reel_part(name: String, pivot: Vector3, rotation: Basis, offset: Vector3 = Vector3.ZERO) -> void:
	if not reel_parts.has(name):
		return
	var part: Node3D = reel_parts[name]["node"]
	var rest: Transform3D = reel_parts[name]["rest"]
	part.transform = Transform3D(rotation,pivot-rotation*pivot+offset)*rest

func animate_physical_reel() -> void:
	# Stationary-spool spinning reel: rotor winds line; clutch payout rotates spool.
	# Use the radius exported with the equipped reel. Gearing remains generic.
	rotor_angle = fposmod(load_model.wound_m / spool_radius_m,TAU * REEL_RATIO)
	payout_angle = fposmod(load_model.paid_out_m / spool_radius_m,TAU)
	if reel_motion.is_empty():
		return
	var anchor: Vector3 = NativeRig.v3(reel_motion["anchor"])
	var sc: float = float(reel_motion["sc"])
	var cy: float = float(reel_motion["cy"])
	var rotor_pivot: Vector3 = anchor + Vector3(0,cy*sc,0)
	var handle_pivot: Vector3 = anchor + NativeRig.v3(reel_motion["hubEnd"])*sc
	pose_reel_part("rotor",rotor_pivot,Basis(Vector3.RIGHT,rotor_angle))
	pose_reel_part("handle",handle_pivot,Basis(Vector3.BACK,rotor_angle/REEL_RATIO))
	# Preserve the original oscillation geometry while tying its phase to take-up.
	var dx: float = 0.004*sin(rotor_angle/2.5)*sc
	pose_reel_part("spool",rotor_pivot,Basis(Vector3.RIGHT,payout_angle),Vector3(dx,0,0))
	var shaft_start: Vector3 = anchor+Vector3(0.029*sc,0,0)
	var shaft_scale: float = 1.0+dx/maxf(0.001,(float(reel_motion["front"])+0.018-0.029)*sc)
	pose_reel_part("shaft",shaft_start,Basis.from_scale(Vector3(shaft_scale,1,1)))

# Exact roller anchor from the imported motion rig, with the same rotor
# rotation used to pose the model. The spool departure point is a provisional
# lip estimate from the actual spool mesh bounds, not a simulated winding loop.
func roller_exit_world() -> Vector3:
	var anchor: Vector3 = NativeRig.v3(reel_motion["anchor"])
	var sc: float = float(reel_motion["sc"])
	var pivot := Vector3(0.0,float(reel_motion["cy"]),0.0)
	var local: Vector3 = NativeRig.v3(reel_motion["rollerLocal"])
	return reel.to_global(anchor+(pivot+Basis(Vector3.RIGHT,rotor_angle)*(local-pivot))*sc)

func spool_exit_world() -> Vector3:
	var spool: MeshInstance3D = reel_parts.get("spool",{}).get("node") as MeshInstance3D
	if not is_instance_valid(spool) or spool.mesh == null:
		return roller_exit_world()
	var bounds: AABB = spool.mesh.get_aabb()
	var center: Vector3 = bounds.get_center()
	var first: Vector3 = spool.to_local(guide_world(guides.front()))
	var radial := Vector3(0.0,first.y-center.y,first.z-center.z)
	if radial.length_squared() < 0.00000001:
		radial = Vector3.UP
	radial = radial.normalized()
	var local := Vector3(bounds.end.x,center.y+radial.y*bounds.size.y*0.5,center.z+radial.z*bounds.size.z*0.5)
	return spool.to_global(local)

func line_source_world() -> Vector3:
	return spool_exit_world() if bail_open else roller_exit_world()

# The entire spool-to-tackle route belongs to the cable solver.
func guide_route_world() -> PackedVector3Array:
	var path := PackedVector3Array()
	path.append(line_source_world())
	var radii := PackedFloat64Array([0.0])
	var normals := PackedVector3Array([Vector3.ZERO])
	for i in range(guides.size()):
		var p: Vector3 = guides[i]
		path.append(guide_world(p))
		# The mesh shader translates each x-plane as one piece; it does
		# not rotate the ring. Use the same plane and actual liner radius.
		radii.append(guide_inner_radii_m[i])
		normals.append(assembly.global_basis.x.normalized())
	air_line.configure_guides(radii,normals)
	return path

func line_route_world() -> PackedVector3Array:
	return air_line.full_route.slice(0,air_line.guide_indices[-1]+1) if load_model.broken and not air_line.guide_indices.is_empty() else air_line.full_route

func initialize_load() -> void:
	# Do not reconstruct the cable or zero the flight momentum at water entry.
	surface_velocity_mps = velocity+GRAVITY*flight_elapsed
	surface_accumulator_s = 0.0
	load_model.line_length_m = air_line.deployed_m
	sample_free_line()

# Operator split: apply line force, then integrate quadratic water drag
# exactly for the drag-only substep. This avoids explicit drag instability.
static func surface_velocity_step(old_velocity: Vector3, force_n: Vector3, current: Vector3, mass_kg: float, cd_area_m2: float, dt: float) -> Vector3:
	var relative: Vector3 = old_velocity + force_n * (dt/mass_kg) - current
	relative.y = 0.0
	var factor: float = 0.5 * 1000.0 * cd_area_m2 / mass_kg
	var result: Vector3 = current + relative / (1.0 + factor * relative.length() * dt)
	result.y = 0.0
	return result

# Fully spatial endpoint dynamics. Immersed volume fraction is approximated
# by a linear profile over the tackle's vertical extent. Exact drag-only
# update prevents unstable explicit water drag at 120 Hz.
static func wet_fraction(y_m: float, half_height_m: float) -> float:
	return clampf(0.5-y_m/(2.0*maxf(half_height_m,0.001)),0.0,1.0)

static func tackle_velocity_step(old_velocity: Vector3, tension_force_n: Vector3, current: Vector3, wind: Vector3, y_m: float, mass_kg: float, volume_m3: float, cd_area_m2: float, half_height_m: float, dt: float) -> Vector3:
	var wet: float = wet_fraction(y_m,half_height_m)
	var fluid_density: float = lerpf(1.225,1000.0,wet)
	var flow: Vector3 = wind.lerp(current,wet)
	var buoyancy: Vector3 = Vector3.UP*Physics.buoyancy_n(fluid_density,volume_m3)
	var relative: Vector3 = old_velocity+(GRAVITY+(tension_force_n+buoyancy)/mass_kg)*dt-flow
	var drag_factor: float = 0.5*fluid_density*cd_area_m2/mass_kg
	return flow+relative/(1.0+drag_factor*relative.length()*dt)

func configure_tackle(mode: String) -> void:
	tackle_mode = mode
	# Generic reference profiles, to be replaced with actual inventory specs.
	surface_mass_kg = cast_mass_kg
	if mode == "float":
		tackle_volume_m3 = surface_mass_kg/500.0
		tackle_half_height_m = 0.055*bobber.scale_factor
		surface_drag_area_m2 = bobber.drag_area
	elif mode == "spin":
		tackle_volume_m3 = surface_mass_kg/2500.0
		tackle_half_height_m = 0.019
		surface_drag_area_m2 = 0.0012
	else:
		tackle_volume_m3 = surface_mass_kg/5000.0
		tackle_half_height_m = 0.025
		surface_drag_area_m2 = 0.004

func stretched_line_length_m() -> float:
	var stiffness: float = Physics.line_stiffness_npm(load_model.line_e_pa,load_model.line_diameter_m,load_model.line_length_m)
	return load_model.line_length_m + load_model.tension_n/maxf(stiffness,0.00001)

func sample_free_line() -> void:
	if load_model.broken:
		free_line_points.clear()
		free_line_mass_kg = 0.0
		submerged_line_m = 0.0
		line_length_residual_m = 0.0
		return
	free_line_points = air_line.points
	free_line_mass_kg = LineCurve.mass_kg(air_line.sampled_length_m,air_line.diameter_m,air_line.density_kgm3)
	submerged_line_m = LineCurve.submerged_length(free_line_points)
	line_length_residual_m = AirLine.path_length(air_line.full_route)-air_line.total_rest_m()

# Configure before launch. The catalog rates load in kgf. Effective stiffness
# and working strain below are estimates, not material data from a lab.
func select_line(index: int, strength_kg: float) -> void:
	if cast_started or index < 0 or index >= LINE_MM.size() or not is_finite(strength_kg):
		return
	equipped_line = index
	equipped_limit_kg = maxf(0.0,strength_kg)

func select_float(index: int) -> void:
	if not cast_started:
		bobber.select(index,float_body,float_tip)

func set_drag_fraction(fraction: float) -> void:
	drag_fraction = clampf(fraction,0.2,1.0)
	load_model.drag_n = load_model.line_break_n*drag_fraction

func show_visitor() -> void:
	if not is_instance_valid(fish_mesh):
		fish_mesh = RiverFish.new()
		marker.add_child(fish_mesh)
	fish_mesh.build(int(visitor.fish.id),visitor.mass)
	fish_mesh.show()

func begin_fight(entry: Dictionary, mass_kg: float) -> bool:
	if not cast_started or airborne or winding_up or load_model.broken or hooked != null or mass_kg <= 0.0 or not is_finite(mass_kg):
		return false
	bite_active = false
	hooked = HookedCatch.new(entry,mass_kg,load_model.wound_m)
	next_ripple_s = 0.0
	if not hooked.passive:
		if not is_instance_valid(fish_mesh):
			fish_mesh = RiverFish.new()
			marker.add_child(fish_mesh)
		var caught := visitor.matches(entry,mass_kg) and fish_mesh.visible
		if caught:
			visitor.clock_at_hook = visitor.elapsed
			var mouth := fish_mesh.global_position
			if tackle_mode=="float":
				leader_m = air_line.include_leader(mouth)
				load_model.line_length_m = air_line.deployed_m
				marker.global_position = mouth
				sample_free_line()
				refresh_line()
			fish_mesh.position = Vector3.ZERO
			fish_mesh.set_mouth(0.23)
			fish_mesh.set_turn(0.0)
		else:
			visitor.clear()
			fish_mesh.position = Vector3.ZERO
			fish_mesh.build(int(entry.get("id",0)),mass_kg)
		fish_mesh.show()
		lure.hide()
		update_fish_visual(0.0)
	# Inelastic capture of the existing tackle. No teleport, cable reset
	# or spool reset at the moment of the hook set.
	surface_velocity_mps *= surface_mass_kg/(surface_mass_kg+mass_kg)
	return true

# Only the presentation samples the finished cable. The mouth is the knot,
# the float follows its material coordinate up the line, and the fish turns
# toward its swimming force or the line pull when it tires.
func update_fish_visual(delta: float) -> void:
	if hooked == null or load_model.broken:
		return
	if tackle_mode == "float" and not air_line.full_route.is_empty():
		var at: float = maxf(-leader_m,air_line.material_origin_m)
		var centre := air_line.sample_coordinate(air_line.full_route,air_line.full_material_m,at)
		var up_line := air_line.sample_coordinate(air_line.full_route,air_line.full_material_m,maxf(air_line.material_origin_m,at-0.055))
		var tangent := (up_line-centre).normalized()
		bobber.pose(float_body,float_tip,centre,Vector3.UP+tangent*0.85,camera.get_viewport().get_camera_3d())
	if hooked.netting and not hooked.passive:
		if not is_instance_valid(landing_net):
			landing_net = LandingNet.new()
			add_child(landing_net)
			landing_net.initialize()
		landing_net.place(fisher.wrist_world("left"),marker.global_position,fish_mesh.length_m,hooked.scoop_s/HookedCatch.SCOOP_S)
	elif is_instance_valid(landing_net):
		landing_net.hide()
	if hooked.passive:
		return
	var heading: Vector3 = hooked.thrust_n+air_line.end_force_n*0.65
	if heading.length_squared()<0.0001:
		heading = tip_world()-marker.global_position
	var tail := -heading.normalized()
	tail.y = clampf(tail.y,-0.4,0.25)
	if Vector2(tail.x,tail.z).length_squared()>0.00001:
		tail = tail.normalized()
		var side := tail.cross(Vector3.UP).normalized()
		var wanted := Basis(tail,side.cross(tail).normalized(),side)
		var steering := fish_mesh.global_basis.x.cross(wanted.x).y
		fish_mesh.set_turn(clampf(steering,-0.86,0.86))
		if delta>0.0:
			fish_mesh.global_basis = fish_mesh.global_basis.slerp(wanted,1.0-exp(-delta*9.0))
		elif visitor.phase!=visitor.Phase.HOLD:
			fish_mesh.global_basis = wanted
	fish_mesh.pose(hooked.elapsed_s+visitor.clock_at_hook,hooked.stamina*(0.45+0.28*surface_velocity_mps.length()))

func step_strike() -> void:
	# Rotate the grip and all guide anchors together. The short lift loads
	# the real cable and fades to the same crank pose after the strike.
	var t: float = hooked.elapsed_s
	if t >= 0.45+Physics.STEP:
		return
	var phase: float = clampf(t/0.14,0.0,1.0) if t<0.14 else clampf((0.45-t)/0.31,0.0,1.0)
	var lift: float = phase*phase*(3.0-2.0*phase)
	assembly.global_basis = swing_basis.rotated(swing_basis.z,0.23*lift)
	fisher.grip_target_world = swing_grip+swing_basis.y*(0.055*lift)
	set_grip_frame()

# A player can stand well back from the near bank, or with the tip over
# the water. Test reach along the retrieve direction, never the opposite
# shoreline. A deep fish directly under the tip is not yet in the net.
func within_net_reach() -> bool:
	var p: Vector3 = marker.global_position
	if p.y < -NET_DEPTH_M:
		return false
	var to_tip: Vector3 = tip_world()-p
	to_tip.y = 0.0
	if to_tip.length_squared() <= NET_REACH_M*NET_REACH_M:
		return true
	return surface_allowed.is_valid() and not bool(surface_allowed.call(p+to_tip.normalized()*NET_REACH_M))

func water_column(point: Vector3) -> float:
	if bed_depth_at.is_valid():
		return clampf(float(bed_depth_at.call(point)),0.0,bottom_depth_m)
	return bottom_depth_m

func step_surface(winding: bool) -> void:
	if hooked != null:
		if hooked.landed or load_model.broken:
			return
		step_strike()
		if hooked.netting:
			winding = false
	# Reel changes the rest length of this same cable. Its constraint forces,
	# not the old independent span spring, drive the tackle and the grip.
	if not load_model.broken:
		var old_length: float = air_line.deployed_m
		var takeup := load_model.retrieve_rate(spool_radius_m,REEL_RATIO,HANDLE_RPS)*Physics.STEP if winding else 0.0
		air_line.deployed_m = maxf(load_model.minimum_line_m,old_length-takeup)
		load_model.wound_m += old_length-air_line.deployed_m
		var payout := load_model.clutch_payout_m(Physics.STEP)
		air_line.deployed_m += payout
		load_model.paid_out_m += payout
		if hooked != null and payout > 0.00001:
			hooked.last_slip_s = hooked.elapsed_s
		load_model.line_length_m = air_line.deployed_m
	var reaction: Vector3 = air_line.assembly_force_n if not load_model.broken else Vector3.ZERO
	# Superpose actual point loads at the rod guides. Spool reaction acts
	# at the grip; it does not bend the blank as if applied at the tip.
	var displacement := Vector3.ZERO
	if not load_model.broken and air_line.guide_reactions_n.size() == guides.size()+1:
		for i in range(guides.size()):
			var local_force: Vector3 = assembly.global_basis.inverse()*air_line.guide_reactions_n[i+1]
			var transverse := Vector3(0,local_force.y,local_force.z)
			var lever: float = clampf(guides[i].x,0.0,rod_length_m)
			displacement += transverse*lever*lever*(3.0*rod_length_m-lever)/(6.0*load_model.rod_ei_nm2)
	if equipped_line >= 0 and not load_model.broken:
		# A stiff braid can load and unload the blank on alternate ticks if
		# the last reaction is applied explicitly. Relax the shape correction
		# by the series stiffness ratio, retaining both the force and direction.
		var axial: float = Physics.line_stiffness_npm(air_line.modulus_pa,air_line.diameter_m,air_line.total_rest_m())
		var beam: float = Physics.rod_stiffness_npm(rod_length_m,load_model.rod_ei_nm2)
		var tangent: Vector3 = (marker.global_position-tip_world()).normalized()
		var transverse_sq: float = 1.0-pow(tangent.dot(assembly.global_basis.x),2.0)
		var share: float = beam/(beam+axial*clampf(transverse_sq,0.0,1.0))
		displacement = (bend_direction*tip_shift_m).lerp(displacement,share)
	if displacement.length_squared()>0.00000001:
		bend_direction = displacement.normalized()
	load_model.tip_deflection_m = displacement.length()
	tip_shift_m = minf(load_model.tip_deflection_m,rod_length_m*0.1)
	fisher.step_reaction(reaction,Physics.STEP)
	fisher.load_body_pose(reaction,winding and not load_model.broken,Physics.STEP)
	handle_grip_blend = move_toward(handle_grip_blend,1.0 if winding and not load_model.broken else 0.0,Physics.STEP*6.0)
	assembly.global_position = fisher.solve_grip(fisher.grip_target_world+fisher.grip_shift)
	var force: Vector3 = air_line.end_force_n if not load_model.broken else Vector3.ZERO
	if hooked != null:
		surface_velocity_mps = hooked.step_velocity(marker.global_position,tip_world(),surface_velocity_mps,surface_current_mps,force,surface_mass_kg,tackle_volume_m3,surface_drag_area_m2,water_column(marker.global_position),Physics.STEP)
	else:
		if visitor.pull>0 and not bite_active:
			force += Vector3.DOWN*visitor.pull*(0.19 if visitor.predator else 0.065)
		if bite_active:
			# A short, intermittent tug sinks a float or moves submerged gear.
			bite_elapsed_s += Physics.STEP
			var tug: float = 0.5+0.5*sin(14.0*bite_elapsed_s)
			var sensitivity := bobber.sensitivity if tackle_mode=="float" else 1.0
			force += (Vector3.DOWN*0.42+assembly.global_basis.z*0.14)*tug*sensitivity
		var relative_y := marker.global_position.y
		if tackle_mode=="float":
			bobber.step(marker.global_position,surface_velocity_mps,surface_current_mps,force,Physics.STEP)
			relative_y -= bobber.heave_m
		surface_velocity_mps = tackle_velocity_step(surface_velocity_mps,force,surface_current_mps,cast_wind_mps,relative_y,surface_mass_kg,tackle_volume_m3,surface_drag_area_m2,tackle_half_height_m,Physics.STEP)
	var candidate: Vector3 = marker.global_position+surface_velocity_mps*Physics.STEP
	if surface_allowed.is_valid() and not bool(surface_allowed.call(candidate)):
		# Allow sliding along a sloping bank, retaining the depth component.
		var old: Vector3 = marker.global_position
		if bool(surface_allowed.call(Vector3(candidate.x,candidate.y,old.z))):
			candidate.z = old.z
			surface_velocity_mps.z = 0.0
		elif bool(surface_allowed.call(Vector3(old.x,candidate.y,candidate.z))):
			candidate.x = old.x
			surface_velocity_mps.x = 0.0
		else:
			candidate.x = old.x
			candidate.z = old.z
			surface_velocity_mps.x = 0.0
			surface_velocity_mps.z = 0.0
	var floor_y: float = minf(0.0,tackle_half_height_m-water_column(candidate))
	if hooked != null and candidate.y > 0.0:
		candidate.y = 0.0
		surface_velocity_mps.y = minf(0.0,surface_velocity_mps.y)
	if candidate.y < floor_y:
		candidate.y = floor_y
		surface_velocity_mps.y = maxf(0.0,surface_velocity_mps.y)
		var normal_accel: float = maxf(0.0,Physics.G*(1.0-1000.0*tackle_volume_m3/surface_mass_kg)-force.y/surface_mass_kg)
		var lateral := Vector3(surface_velocity_mps.x,0,surface_velocity_mps.z)
		lateral = lateral.move_toward(Vector3.ZERO,BED_FRICTION*normal_accel*Physics.STEP)
		surface_velocity_mps.x = lateral.x
		surface_velocity_mps.z = lateral.z
	marker.global_position = candidate
	# An open feed for sinking tackle would bypass the clutch on a hooked fish.
	if hooked == null and not load_model.broken and not winding and tackle_mode != "float":
		var required: float = tip_world().distance_to(marker.global_position)+0.05+AirLine.path_length(guide_route_world())-air_line.guide_reference_m
		var sinking_payout: float = minf(load_model.payout_limit_mps*Physics.STEP,maxf(0.0,required-air_line.deployed_m))
		air_line.deployed_m += sinking_payout
		load_model.paid_out_m += sinking_payout
		load_model.line_length_m = air_line.deployed_m
	if not load_model.broken:
		animate_physical_reel()
		air_line.step_routed(guide_route_world(),marker.global_position,cast_wind_mps,Physics.STEP,false,true,surface_current_mps)
		load_model.tension_n = air_line.peak_tension_n
		if load_model.tension_n >= load_model.line_break_n:
			load_model.broken = true
			load_model.tension_n = 0.0
			air_line.start_force_n = Vector3.ZERO
			air_line.end_force_n = Vector3.ZERO
		elif hooked != null:
			var ready := winding and load_model.wound_m-hooked.wound_at_hook_m >= 0.12 and load_model.tension_n > 0.02
			if ready or hooked.netting:
				if hooked.passive:
					hooked.landed = within_net_reach()
				else:
					var before := hooked.scoop_s
					hooked.step_net(ready,within_net_reach(),Physics.STEP)
					if before<0.30 and hooked.scoop_s>=0.30 and water_ripple.is_valid():
						water_ripple.call(candidate,0.8)
			if water_ripple.is_valid() and not hooked.passive and candidate.y > -0.36 and hooked.elapsed_s >= next_ripple_s:
				var energy: float = minf(1.0,0.3+surface_velocity_mps.length()*0.24+hooked.thrust_n.length()*0.035)
				water_ripple.call(candidate,energy*(1.0+candidate.y/0.36))
				next_ripple_s = hooked.elapsed_s+0.38
	sample_free_line()

func advance_load(delta: float, winding: bool) -> void:
	if guides.is_empty() or not cast_started or airborne or winding_up or not is_finite(delta) or delta <= 0.0:
		return
	if delta > Physics.MAX_FRAME:
		surface_accumulator_s = 0.0
		return
	surface_accumulator_s += delta
	while surface_accumulator_s + 1.0e-9 >= Physics.STEP:
		surface_accumulator_s = maxf(0.0,surface_accumulator_s - Physics.STEP)
		step_surface(winding)
	# The linear beam is not a large-deflection solution. Cap visual deformation
	# to its stated domain, while retaining the true calculated load for diagnostics.
	tip_shift_m = minf(load_model.tip_deflection_m,rod_length_m*0.1)
	apply_bend()
	animate_physical_reel()
	update_fisher_pose()
	refresh_line()
	if tackle_mode=="float" and hooked==null:
		bobber.pose(float_body,float_tip,marker.global_position,Vector3.UP+bobber.tilt,camera.get_viewport().get_camera_3d())
	update_fish_visual(delta)

static func elastic_energy_j(stiffness_npm: float, displacement_m: float) -> float:
	return 0.5*stiffness_npm*displacement_m*displacement_m

# Minimum-energy ballistic shot to the chosen point, plus an idealized
# transfer of stored blank energy. Solve the short-time branch analytically.
# This is target assistance, not a prediction of a real angler's throw.
static func assisted_flight_time(from: Vector3, to: Vector3, energy_j: float, mass_kg: float) -> float:
	var distance: float = maxf(from.distance_to(to),0.001)
	var base: float = Physics.G*distance
	var a: float = base+2.0*maxf(0.0,energy_j)/maxf(mass_kg,0.001)
	return sqrt(2.0*distance*distance/(a+sqrt(maxf(0.0,(a-base)*(a+base)))))

func start_cast(point: Vector3, mode: String) -> void:
	target = point
	flight_elapsed = 0.0
	flight_accumulator_s = 0.0
	swing_tick = 0
	swing_basis = assembly.global_basis
	swing_grip = fisher.grip_target_world
	swing_rest_tip = assembly.to_global(guides.back())
	swing_tip_velocity = Vector3.ZERO
	swing_deflection_m = 0.0
	swing_deflection_speed_mps = 0.0
	swing_energy_j = 0.0
	# Provisional method-specific masses, not catalog calibration.
	cast_mass_kg = 0.025 if mode == "float" else (0.035 if mode == "spin" else 0.08)
	configure_tackle(mode)
	cast_stiffness_npm = Physics.rod_stiffness_npm(rod_length_m,200.0*pow(rod_length_m/2.0,2.0))
	cast_damping_ns_pm = 2.0*sqrt(cast_stiffness_npm*(cast_mass_kg+0.08))*0.25
	winding_up = true
	airborne = false
	bail_open = true
	cast_started = true
	float_body.visible = mode == "float"
	float_tip.visible = mode == "float"
	lure.visible = mode != "float"
	marker.global_position = tip_world()+Vector3.DOWN*0.15
	# The only initialization of line particles during an entire cast.
	load_model = Physics.new()
	load_model.rod_length_m = rod_length_m
	load_model.rod_ei_nm2 = 200.0*pow(rod_length_m/2.0,2.0)
	if equipped_line >= 0:
		load_model.line_break_n = equipped_limit_kg*Physics.G
		load_model.line_diameter_m = float(LINE_MM[equipped_line])*0.001
		load_model.line_e_pa = 3.0e9 if equipped_line < 3 else 6.0e9
		set_drag_fraction(drag_fraction)
	air_line.diameter_m = load_model.line_diameter_m
	air_line.modulus_pa = load_model.line_e_pa
	air_line.reset_routed(guide_route_world(),marker.global_position)
	marker.show()
	line_instance.show()
	refresh_line()

func step_swing() -> void:
	swing_tick += 1
	var angle: float
	if swing_tick <= BACK_STEPS:
		var t: float = float(swing_tick)/float(BACK_STEPS)
		angle = SWING_ANGLE_RAD*t*t*(3.0-2.0*t)
	else:
		var t: float = float(swing_tick-BACK_STEPS)/float(FORWARD_STEPS)
		# Accelerating forward stroke; release before the hand stops.
		angle = SWING_ANGLE_RAD*(1.0-t*t)
	fisher.cast_body_pose(angle,SWING_ANGLE_RAD)
	fisher.grip_target_world = swing_grip+swing_basis.y*(0.13*sin(angle))-swing_basis.x*(0.12*sin(angle))
	var hand: Vector3 = fisher.solve_grip(fisher.grip_target_world)
	assembly.global_transform = Transform3D(swing_basis.rotated(swing_basis.z,angle),hand)
	set_grip_frame()
	update_fisher_pose()
	var rest_tip: Vector3 = assembly.to_global(guides.back())
	var tip_velocity: Vector3 = (rest_tip-swing_rest_tip)/Physics.STEP
	var acceleration: Vector3 = (tip_velocity-swing_tip_velocity)/Physics.STEP
	swing_rest_tip = rest_tip
	swing_tip_velocity = tip_velocity
	# Tip deflection relative to the moving blank, projected onto its bending plane.
	var inertial_force: float = cast_mass_kg*(GRAVITY-acceleration).dot(assembly.global_basis.y)
	var effective_mass: float = cast_mass_kg+0.08
	var spring_acceleration: float = (inertial_force-cast_stiffness_npm*swing_deflection_m-cast_damping_ns_pm*swing_deflection_speed_mps)/effective_mass
	swing_deflection_speed_mps += spring_acceleration*Physics.STEP
	var limit_m: float = rod_length_m*0.1
	var next_deflection: float = swing_deflection_m+swing_deflection_speed_mps*Physics.STEP
	swing_deflection_m = clampf(next_deflection,-limit_m,limit_m)
	if not is_equal_approx(next_deflection,swing_deflection_m):
		swing_deflection_speed_mps = 0.0
	bend_direction = Vector3.UP
	tip_shift_m = swing_deflection_m
	apply_bend()
	swing_energy_j = elastic_energy_j(cast_stiffness_npm,swing_deflection_m)
	marker.global_position = tip_world()+Vector3.DOWN*0.15
	air_line.step_routed(guide_route_world(),marker.global_position,cast_wind_mps,Physics.STEP,false,false,surface_current_mps)
	if swing_tick >= BACK_STEPS+FORWARD_STEPS:
		release_cast()

func release_cast() -> void:
	winding_up = false
	# Keep every cable particle and its velocity at release. Launch from
	# the actual held tackle instead of teleporting it to the rod tip.
	launch = marker.global_position
	flight_time = assisted_flight_time(launch,target,swing_energy_j,cast_mass_kg)
	velocity = launch_velocity(launch,target,flight_time)
	flight_elapsed = 0.0
	airborne = true

# A one-pixel strip otherwise turns a 0.18 mm filament into an opaque
# white cord. Keep every cable particle, but lose contrast where slack
# lies in the surface film. The dive camera sees the submerged span.
static func line_coverage(p: Vector3, eye: Vector3) -> float:
	if eye.y < 0.0:
		return 0.34 * (1.0 - smoothstep(-0.12,0.0,p.y))
	var air := lerpf(0.42,0.21,smoothstep(0.8,8.5,p.distance_to(eye)))
	return air * smoothstep(0.05,1.25,p.y)

func refresh_line() -> void:
	line_mesh.clear_surfaces()
	rendered_line_route = line_route_world()
	route_material_m.clear()
	if rendered_line_route.size() < 2:
		return
	route_material_m = air_line.full_material_m.duplicate()
	if load_model.broken:
		route_material_m.resize(rendered_line_route.size())
	var eye := camera.get_viewport().get_camera_3d()
	var viewpoint := eye.global_position if eye else camera.global_position
	line_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP,line_material)
	for p in rendered_line_route:
		line_mesh.surface_set_color(Color(1.0,1.0,1.0,line_coverage(p,viewpoint)))
		line_mesh.surface_add_vertex(to_local(p))
	line_mesh.surface_end()

func advance_flight(delta: float) -> void:
	if (not winding_up and not airborne) or not is_finite(delta) or delta <= 0.0 or delta > 0.25:
		return
	flight_accumulator_s += delta
	while winding_up and flight_accumulator_s+0.000000001 >= Physics.STEP:
		flight_accumulator_s = maxf(0.0,flight_accumulator_s-Physics.STEP)
		step_swing()
	while airborne:
		var dt: float = minf(Physics.STEP,flight_time-flight_elapsed)
		if flight_accumulator_s+0.000000001 < dt:
			break
		flight_accumulator_s = maxf(0.0,flight_accumulator_s-dt)
		flight_elapsed = minf(flight_time,flight_elapsed+dt)
		airborne = flight_elapsed < flight_time-0.000000001
		marker.global_position = flight_position(launch,velocity,flight_elapsed) if airborne else target
		# Damped blank recovery preserves a continuous moving line anchor.
		var accel: float = (-cast_stiffness_npm*swing_deflection_m-cast_damping_ns_pm*swing_deflection_speed_mps)/(cast_mass_kg+0.08)
		swing_deflection_speed_mps += accel*dt
		swing_deflection_m += swing_deflection_speed_mps*dt
		tip_shift_m = clampf(swing_deflection_m,-rod_length_m*0.1,rod_length_m*0.1)
		apply_bend()
		if not airborne:
			bail_open = false
		air_line.step_routed(guide_route_world(),marker.global_position,cast_wind_mps,dt,true,true,surface_current_mps)
		if not airborne:
			initialize_load()
			if water_ripple.is_valid():
				water_ripple.call(marker.global_position,clampf(0.5+cast_mass_kg*6.0,0.5,1.0))
	if not winding_up:
		fisher.follow_release(flight_elapsed,airborne)
	refresh_line()

func reset_cast() -> void:
	visitor.clear()
	if is_instance_valid(fish_mesh):
		fish_mesh.hide()
	if is_instance_valid(landing_net):
		landing_net.hide()
	bobber.reset()
	bobber.pose(float_body,float_tip,marker.global_position,Vector3.UP)
	hooked = null
	bite_active = false
	bite_elapsed_s = 0.0
	cast_started = false
	airborne = false
	winding_up = false
	swing_tick = 0
	swing_energy_j = 0.0
	swing_deflection_m = 0.0
	swing_deflection_speed_mps = 0.0
	bail_open = false
	flight_accumulator_s = 0.0
	air_line.clear()
	handle_grip_blend = 0.0
	if is_instance_valid(fisher):
		fisher.reset_reaction()
		fisher.reset_action_pose()
	rendered_line_route.clear()
	route_material_m.clear()
	if is_instance_valid(line_mesh):
		line_mesh.clear_surfaces()
	load_model = Physics.new()
	surface_velocity_mps = Vector3.ZERO
	surface_accumulator_s = 0.0
	line_sample_tick = 0
	free_line_points.clear()
	free_line_mass_kg = 0.0
	submerged_line_m = 0.0
	line_length_residual_m = 0.0
	tip_shift_m = 0.0
	apply_bend()
	animate_physical_reel()
	if is_instance_valid(marker):
		marker.hide()
	if is_instance_valid(line_instance):
		line_instance.hide()

func sync(mode: String, rod_index: int, reel_index: int, active_cast: bool, point: Vector3, delta: float, winding: bool = false, walking: bool = false, ground: Callable = Callable()) -> bool:
	if not equip(mode,rod_index,reel_index):
		hide()
		return false
	show()
	if not active_cast or not point.is_finite():
		if cast_started:
			reset_cast()
		fisher.advance_gait(camera,delta,walking,ground)
		aim(Vector3.ZERO,false)
		return true
	if not cast_started:
		fisher.reset_gait()
		aim(point,true)
		start_cast(point,mode)
	var was_airborne: bool = airborne or winding_up
	advance_flight(delta)
	if not was_airborne:
		advance_load(delta,winding)
	return true
