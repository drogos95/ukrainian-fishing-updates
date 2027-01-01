extends Node2D
# Native 3D river. The original photo coordinates stay available for legacy data.
# This is a constructed scene inspired by the original photograph, not a survey.
const FOV: float = 58.0
const EYE_HEIGHT: float = 3.4
const AdaptiveRenderBudget = preload("res://adaptive_render_budget.gd")
var render_budget: AdaptiveRenderBudget = AdaptiveRenderBudget.new()
var adaptive_render_enabled: bool = false
var performance := preload("res://ros_performance.gd").new()
const PRESETS := ["Авто","Економна","Збалансована","Висока","Ультра · Авто"]
var quality_index := 0
const RosTerrain = preload("res://ros_terrain.gd")
var terrain := RosTerrain.new()
const RosWeather = preload("res://ros_weather.gd")
var weather := RosWeather.new()
var atmosphere := preload("res://ros_atmosphere.gd").new()
var lod := preload("res://ros_lod.gd").new()
var banks := preload("res://ros_banks.gd").new()
var wildlife := preload("res://ros_wildlife.gd").new()
var reaches := preload("res://ros_reaches.gd").new()
var trunk_obstacles := PackedVector3Array()
var outline: PackedVector2Array = PackedVector2Array()
var water_points: PackedVector3Array = PackedVector3Array()
var water_triangles: PackedInt32Array = PackedInt32Array()
# Separate render footprint from the legacy cast mask until free-camera physics is ready.
var source_aspect: float = 0.5625
var horizon: float = 0.17
var pitch: float = 0.0
var camera_basis: Basis = Basis.IDENTITY
var view: SubViewport
var world: Node3D
var camera: Camera3D
# The eye camera remains the walking/IK reference. Only one camera renders.
var follow_camera: Camera3D

# Two line segments per permanent stem, from the same control points as
# the bark shader. Keep the boot-height circles for footpath collisions.
class FollowStem:
	var base: Vector3
	var fork: Vector3
	var tip: Vector3
	var clearance: float

var _follow_stems: Array[FollowStem] = []
var third_person: bool = false
var river_mesh: MeshInstance3D
var banks_mesh: MeshInstance3D
var active: bool = false
var parked := false
var water_material: ShaderMaterial
var _underside: ShaderMaterial
const RosWater = preload("res://ros_water.gd")
const MIRROR_LAYER := 2
const MIRROR_SHORE := 4
# Small dry details are visible from the bank but absent from both the
# secondary mirror viewport and the diving camera.
const DRY_DETAIL := 64
var _water_bounds: Array[AABB] = []
var _mirror_occluded := false
var _tested_pose := Transform3D.IDENTITY
var _tested_fov := -1.0
var reflection: SubViewport
var mirror_camera: Camera3D
var mirror_stale := true
var mirror_interval := 0.125
var mirror_age := 0.0
var submerged := false
var reflect_scenery := true
var last_mirror_pose := Transform3D.IDENTITY
# Impacts are ordered newest first. Each carries world X/Z, normalised
# age and strength. The shader needs neither a clock epoch nor a history texture.
const RIPPLE_COUNT: int = 4
const RIPPLE_LIFETIME_S: float = 1.60
var water_ripples := PackedVector4Array()
var shore_material: ShaderMaterial
var skyline: ShaderMaterial
var river_environment: Environment
var river_sun: DirectionalLight3D
var vegetation_batches: Array[MultiMeshInstance3D] = []
var crown_batch: MultiMesh
var base_crown: Mesh
var blades: ShaderMaterial
const GRASS_SHADER := preload("res://ros_flora.gd").BLADES
var vegetation_roots: PackedVector3Array = []
var church_landmark: Node3D
var bell_landmark: Node3D
var landmark_hill: MeshInstance3D
var landmark_tips: PackedVector3Array = []
var landmark_recipe: Dictionary = {}
var landmark_overrides: Array[Node3D] = []
# First playable bank sector. Do not change the legacy UV projection.
const WALK_EYE_M: float = 1.65
const WALK_SPEED_MPS: float = 1.6
const BANK_LIMIT_M: float = 48.0
const INLAND_LIMIT_M: float = 12.5
const WALK_CLEARANCE_M: float = 0.32
var walk_yaw: float = 0.0
var walk_pitch: float = 0.0
var walking_started: bool = false

# Reuse the one canvas draw that scales the 3D image to the display.
# Only the river uses this material. Controls, line guides and location
# photos remain in the parent canvas with their original pixel values.
const FINISH := """shader_type canvas_item;
render_mode unshaded;
uniform bool smooth_edges = false;
void fragment() {
	// Keep the primary sample centred on the display pixel.
	vec3 col = texture(TEXTURE,UV).rgb;
	const vec3 luma = vec3(0.2126,0.7152,0.0722);
	// A restrained display curve with cool shade and a warm shoulder.
	// Fixed black and white points preserve fireflies and night fishing.
	float y = dot(col,luma);
	// A short filter along a jagged edge. Keep the middle sample
	// dominant so the float, grass tips and thin guides retain contrast.
	// No second pass, history texture or screen copy on mobile.
	vec2 slope = vec2(dFdx(y),dFdy(y));
	float edge = dot(slope,slope);
	if (smooth_edges && edge>0.0036) {
		vec2 step_uv = TEXTURE_PIXEL_SIZE*vec2(slope.y,-slope.x)*inversesqrt(edge)*0.72;
		vec3 around = 0.5*(textureLod(TEXTURE,UV-step_uv,0.0).rgb+textureLod(TEXTURE,UV+step_uv,0.0).rgb);
		col = mix(col,around,0.38*smoothstep(0.0036,0.046,edge));
		y = dot(col,luma);
	}
	vec3 tint = mix(vec3(-0.017,0.002,0.016),vec3(0.011,0.005,-0.006),y);
	col += col*(1.0-col)*((y-0.46)*0.19+tint);
	vec2 centred = UV*2.0-1.0;
	float corner = dot(centred*vec2(0.72,1.0),centred);
	col *= 1.0-0.029*corner*corner;
	COLOR = vec4(clamp(col,vec3(0.0),vec3(1.0)),1.0);
}
"""
var photo_rect: Callable

func bind_display(rectangle: Callable) -> void:
	photo_rect = rectangle
	show_behind_parent = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var finish := ShaderMaterial.new()
	finish.shader = Shader.new()
	finish.shader.code = FINISH
	material = finish
	get_viewport().size_changed.connect(queue_redraw)

func _draw() -> void:
	if active and photo_rect.is_valid():
		draw_texture_rect(texture(),photo_rect.call(get_viewport_rect().size),false)

func initialize(poly: PackedVector2Array,source_size: Vector2) -> bool:
	if poly.size() < 3 or source_size.x <= 0.0 or source_size.y <= 0.0:
		return false
	outline = poly.duplicate()
	water_triangles = Geometry2D.triangulate_polygon(outline)
	if water_triangles.is_empty():
		return false
	source_aspect = source_size.x/source_size.y
	var top: float = 1.0
	for uv in outline:
		top = minf(top,uv.y)
	horizon = minf(0.17,top-0.075)
	pitch = atan((0.5-horizon)*2.0*tan(deg_to_rad(FOV*0.5)))
	camera_basis = Basis(Vector3.RIGHT,-pitch)
	for uv in outline:
		var p: Vector3 = uv_to_water(uv)
		if not p.is_finite():
			return false
		water_points.append(p)
	terrain.configure(water_points)
	view = SubViewport.new()
	view.own_world_3d = true
	view.size = render_budget.render_size(source_aspect)
	set_process(false)
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.msaa_3d = Viewport.MSAA_DISABLED
	add_child(view)
	world = Node3D.new()
	view.add_child(world)
	camera = Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.cull_mask &= ~MIRROR_SHORE
	camera.fov = FOV
	camera.near = 0.08
	camera.far = 2000.0
	world.add_child(camera)
	camera.transform = Transform3D(camera_basis,Vector3(0,EYE_HEIGHT,0))
	camera.current = true
	build_lighting()
	build_terrain()
	build_water()
	build_landmarks()
	build_vegetation()
	preload("res://ros_skyline.gd").build(self)
	build_reflection()
	weather.setup(self)
	atmosphere.setup(self)
	reaches.setup(self)
	wildlife.setup(self)
	banks.setup(self)
	lod.setup(self)
	set_quality(0)
	return river_mesh != null and banks_mesh != null

# Ray-plane intersection matches the perspective camera. Existing normalized
# casts, fish schools and saves therefore keep their exact positions.
func uv_to_water(uv: Vector2) -> Vector3:
	var half_fov: float = tan(deg_to_rad(FOV*0.5))
	var ray: Vector3 = camera_basis*Vector3((2.0*uv.x-1.0)*source_aspect*half_fov,(1.0-2.0*uv.y)*half_fov,-1.0)
	if ray.y >= -0.00001:
		return Vector3(INF,INF,INF)
	return Vector3(0,EYE_HEIGHT,0)+ray*(-EYE_HEIGHT/ray.y)

func is_original_water_world(p: Vector3) -> bool:
	var flat := Vector3(p.x,0.0,p.z)
	var uv: Vector2 = world_to_uv(flat)
	return uv.is_finite() and Geometry2D.is_point_in_polygon(uv,outline)

# Coordinates are in the same metre space as the rod, camera and bed.
func is_river_water(p: Vector3) -> bool:
	return p.is_finite() and absf(p.x) <= terrain.HALF_WIDTH_M and p.z <= terrain.near_z(p.x) and p.z >= terrain.far_z(p.x)

func depth_at_world(p: Vector3) -> float:
	return terrain.depth(Vector2(p.x,p.z)) if p.is_finite() and absf(p.x) <= terrain.HALF_WIDTH_M else 0.0

func world_to_uv(p: Vector3) -> Vector2:
	var local: Vector3 = camera_basis.inverse()*(p-Vector3(0,EYE_HEIGHT,0))
	var scale: float = -local.z*tan(deg_to_rad(FOV*0.5))
	return Vector2(0.5+local.x/(2.0*scale*source_aspect),0.5-local.y/(2.0*scale))

# Use the same height function as the mesh. No triangle readbacks per foot.
func ground_height_at(xz: Vector2) -> float:
	var relief: float = float(banks_mesh.mesh.get_meta("bank_relief",RosTerrain.DEFAULT_BANK_RELIEF))
	return terrain.height_at(xz,relief)

func walk_position_allowed(xz: Vector2) -> bool:
	if not xz.is_finite() or absf(xz.x)>BANK_LIMIT_M:
		return false
	var inland: float = xz.y-terrain.near_z(xz.x)
	if inland<WALK_CLEARANCE_M or inland>INLAND_LIMIT_M:
		return false
	if inland>4.5:
		for tree in trunk_obstacles:
			if xz.distance_squared_to(Vector2(tree.x,tree.z))<pow(tree.y+0.24,2):
				return false
	return true

func return_to_landing() -> void:
	walk_yaw = 0.0
	walk_pitch = -pitch
	walking_started = true
	camera.transform = Transform3D(camera_basis,Vector3.UP*(ground_height_at(Vector2.ZERO)+WALK_EYE_M))
	update_follow_camera()
	mirror_stale = true

func set_third_person(enabled: bool) -> bool:
	if enabled==third_person:
		return true
	if enabled:
		# Adopt the same ground height as walking before placing the body.
		if not begin_walk():
			return false
		if not is_instance_valid(follow_camera):
			follow_camera = Camera3D.new()
			follow_camera.name = "BankFollowCamera"
			follow_camera.fov = camera.fov
			follow_camera.cull_mask = camera.cull_mask
			follow_camera.near = camera.near
			follow_camera.far = camera.far
			world.add_child(follow_camera)
		third_person = true
		mirror_stale = true
		shore_material.set_shader_parameter("cast_contact",true)
		update_follow_camera()
		follow_camera.make_current()
	else:
		third_person = false
		mirror_stale = true
		shore_material.set_shader_parameter("cast_contact",false)
		camera.make_current()
	return true

func _record_stem(pose: Transform3D, bend: Color) -> void:
	var axis := pose.basis.y
	var foot := pose.origin-axis*0.5
	# Only keep the trees the orbit can reach from the playable bank.
	if absf(foot.x)>BANK_LIMIT_M+8.0:
		return
	var inland := foot.z-terrain.near_z(foot.x)
	if inland<0.0 or inland>INLAND_LIMIT_M+10.0:
		return
	var stem := FollowStem.new()
	stem.base = foot
	stem.fork = foot+axis*0.4+Vector3(bend.r-0.5,bend.g-0.5,bend.b-0.5)*axis.length()
	stem.tip = foot+axis
	stem.clearance = pose.basis.x.length()*0.5+0.26
	_follow_stems.append(stem)

# Sweep the whole boom, including the shoulder offset. A wider approach
# cone reduces travel before contact and restores it continuously on exit,
# even when the closest point moves behind the player. No frame history
# or extra processing is needed while the player stands still.
static func _boom_limit(start: Vector3, end: Vector3, a: Vector3, b: Vector3, radius: float) -> float:
	var pair := Geometry3D.get_closest_points_between_segments(start,end,a,b)
	var along := start.distance_to(pair[0])
	var gap := pair[0].distance_to(pair[1])
	return maxf(0.0,along-radius)+maxf(0.0,gap-radius)*2.25

func update_follow_camera() -> void:
	if not third_person:
		return
	# Orbit about the player, with open water on the right of the portrait view.
	shore_material.set_shader_parameter("angler_pose",Vector4(camera.position.x,camera.position.z,cos(walk_yaw),-sin(walk_yaw)))
	var tilt: float = clampf(walk_pitch*0.6,-0.56,-0.085)
	var yaw := Basis(Vector3.UP,walk_yaw+0.14)
	var basis := yaw*Basis(Vector3.RIGHT,tilt)
	var rest := camera.position+Vector3.DOWN*0.34+basis.x*0.48+basis.z*4.55
	# Retract up over the head instead of cutting through the backpack.
	# A leaning bole can extend beyond its footpath circle at head height.
	var start := camera.position+Vector3.UP*0.69
	for stem in _follow_stems:
		var away := Vector3(start.x-stem.base.x,0.0,start.z-stem.base.z)
		if away.length_squared()>2.25:
			continue
		var a := stem.base if start.y<stem.fork.y else stem.fork
		var b := stem.fork if start.y<stem.fork.y else stem.tip
		var wood := a.lerp(b,clampf(inverse_lerp(a.y,b.y,start.y),0.0,1.0))
		var outward := away.normalized()
		start += outward*maxf(0.0,stem.clearance-(start-wood).dot(outward))
	var length := start.distance_to(rest)
	var travel := length
	for stem in _follow_stems:
		if start.distance_squared_to(stem.base)>64.0:
			continue
		travel = minf(travel,_boom_limit(start,rest,stem.base,stem.fork,stem.clearance))
		travel = minf(travel,_boom_limit(start,rest,stem.fork,stem.tip,stem.clearance))
	var lift := 1.0-smoothstep(0.0,2.5,travel)
	var eye := start.lerp(rest,travel/length)
	follow_camera.transform = Transform3D(yaw*Basis(Vector3.RIGHT,lerpf(tilt,-0.76,lift)),eye)

func begin_walk() -> bool:
	if not is_instance_valid(camera):
		return false
	var position := Vector2(camera.position.x,camera.position.z)
	if not walk_position_allowed(position):
		return false
	if not walking_started:
		walk_yaw = camera.rotation.y
		walk_pitch = camera.rotation.x
		walking_started = true
	camera.position.y = ground_height_at(position)+WALK_EYE_M
	return true

func look_walk(delta_rad: Vector2) -> void:
	if not walking_started or not delta_rad.is_finite():
		return
	walk_yaw = wrapf(walk_yaw-delta_rad.x,-PI,PI)
	walk_pitch = clampf(walk_pitch-delta_rad.y,deg_to_rad(-75.0),deg_to_rad(65.0))
	camera.rotation = Vector3(walk_pitch,walk_yaw,0.0)
	update_follow_camera()

func move_walk(direction: Vector2, delta: float) -> bool:
	if not walking_started or not direction.is_finite() or not is_finite(delta) or delta<=0.0:
		return false
	var input: Vector2 = direction.limit_length(1.0)
	var right := Vector2(cos(walk_yaw),-sin(walk_yaw))
	var forward := Vector2(-sin(walk_yaw),-cos(walk_yaw))
	var displacement: Vector2 = (right*input.x+forward*input.y)*WALK_SPEED_MPS*minf(delta,0.1)
	var origin := Vector2(camera.position.x,camera.position.z)
	var pos: Vector2 = origin
	# Small bounded steps and axis sliding at the shoreline.
	var steps: int = maxi(1,ceili(displacement.length()/0.05))
	var step: Vector2 = displacement/float(steps)
	for i in range(steps):
		if walk_position_allowed(pos+step):
			pos += step
		else:
			var x_step := Vector2(step.x,0)
			var z_step := Vector2(0,step.y)
			if walk_position_allowed(pos+x_step):
				pos += x_step
			if walk_position_allowed(pos+z_step):
				pos += z_step
	camera.position = Vector3(pos.x,ground_height_at(pos)+WALK_EYE_M,pos.y)
	update_follow_camera()
	return pos.distance_squared_to(origin)>0.00000001

# Preserve a world endpoint independent of the old photograph. The UV
# companion is only for legacy inventory and the 2D fallback.
func screen_water_point(screen_uv: Vector2) -> Vector3:
	if not is_instance_valid(camera) or not screen_uv.is_finite():
		return Vector3.INF
	var pixel := screen_uv*Vector2(view.size)
	var eye: Camera3D = follow_camera if third_person else camera
	var origin: Vector3 = eye.project_ray_origin(pixel)
	var ray: Vector3 = eye.project_ray_normal(pixel)
	if ray.y>=-0.00001:
		return Vector3.INF
	var point := origin+ray*(-origin.y/ray.y)
	point.y = 0.0
	if not is_river_water(point) or depth_at_world(point)<0.055 or camera.position.distance_to(point)>42.0:
		return Vector3.INF
	return point

func gameplay_uv(point: Vector3) -> Vector2:
	if not point.is_finite():
		return Vector2.INF
	if is_original_water_world(point):
		return world_to_uv(point)
	# Stay strictly within the original water polygon even on a bend.
	var across := inverse_lerp(terrain.far_z(point.x),terrain.near_z(point.x),point.z)
	var x := clampf(0.5+point.x/116.0,0.04,0.96)
	var edges: Array[float] = []
	for i in range(outline.size()):
		var a := outline[i]
		var b := outline[(i+1)%outline.size()]
		if (a.x<=x and b.x>x) or (b.x<=x and a.x>x):
			edges.append(lerpf(a.y,b.y,(x-a.x)/(b.x-a.x)))
	if edges.size()<2:
		return Vector2.INF
	edges.sort()
	return Vector2(x,lerpf(edges[0],edges[1],clampf(across,0.01,0.99)))

func screen_water_uv(screen_uv: Vector2) -> Vector2:
	return gameplay_uv(screen_water_point(screen_uv))

func verify_walk() -> bool:
	var original: Transform3D = camera.transform
	var old_started: bool = walking_started
	var old_yaw: float = walk_yaw
	var old_pitch: float = walk_pitch
	var ok: bool = begin_walk()
	if ok:
		var origin: Vector3 = camera.position
		ok = move_walk(Vector2(0,-1),0.1) and camera.position.distance_to(origin)>0.01
		ok = ok and absf(camera.position.y-ground_height_at(Vector2(camera.position.x,camera.position.z))-WALK_EYE_M)<0.0001
		var before: Basis = camera.basis
		look_walk(Vector2(0.2,0.0))
		ok = ok and not before.is_equal_approx(camera.basis)
		var a: Vector3 = water_points[water_triangles[0]]
		var b: Vector3 = water_points[water_triangles[1]]
		var c: Vector3 = water_points[water_triangles[2]]
		var target: Vector3 = (a+b+c)/3.0
		camera.look_at(target,Vector3.UP)
		var selected: Vector2 = screen_water_uv(camera.unproject_position(target)/Vector2(view.size))
		ok = ok and selected.is_finite() and uv_to_water(selected).distance_to(target)<0.01
		camera.rotation = Vector3(walk_pitch,walk_yaw,0)
		var eye: Transform3D = camera.transform
		ok = ok and set_third_person(true) and view.get_camera_3d()==follow_camera
		if third_person:
			look_walk(Vector2(-0.2,0.03))
			ok = ok and camera.position.is_equal_approx(eye.origin)
			var uv: Vector2 = screen_water_uv(follow_camera.unproject_position(target)/Vector2(view.size))
			ok = ok and uv.is_finite() and uv_to_water(uv).distance_to(target)<0.01
			set_third_person(false)
			ok = ok and view.get_camera_3d()==camera
		ok = ok and not walk_position_allowed(Vector2(target.x,target.z))
		ok = ok and not walk_position_allowed(Vector2(BANK_LIMIT_M+1.0,0.0))
		for x in range(-48,49):
			var z := terrain.near_z(x)
			ok = ok and walk_position_allowed(Vector2(x,z+2.5)) and not walk_position_allowed(Vector2(x,z+0.1))
			if x%16==0:
				camera.position = Vector3(x,ground_height_at(Vector2(x,z+2.5))+WALK_EYE_M,z+2.5)
				var spot := Vector3(x,0,z-6.0)
				camera.look_at(spot,Vector3.UP)
				var hit := screen_water_point(Vector2(0.5,0.5))
				ok = ok and hit.distance_to(spot)<0.01 and Geometry2D.is_point_in_polygon(gameplay_uv(hit),outline)
		for tree in trunk_obstacles:
			ok = ok and not walk_position_allowed(Vector2(tree.x,tree.z))
		if ok:
			print("ROS_REACH_PASS 96 m")
	camera.transform = original
	walking_started = old_started
	walk_yaw = old_yaw
	walk_pitch = old_pitch
	return ok

func build_lighting() -> void:
	var environment_node := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#397abb")
	sky_mat.sky_curve = 0.23
	sky_mat.sky_horizon_color = Color("#c9deed")
	sky_mat.ground_bottom_color = Color("#344b2c")
	sky_mat.ground_horizon_color = Color("#b9bf9a")
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#bed4e8")
	env.ambient_light_energy = 0.50
	# Separate the winding reaches in the distance in the clear-day preset.
	env.fog_enabled = true
	env.fog_density = 0.0029
	env.fog_light_color = Color("#b8ccdc")
	env.fog_sky_affect = 0.08
	environment_node.environment = env
	world.add_child(environment_node)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32,-36,0)
	sun.light_color = Color("#ffe8c3")
	sun.light_energy = 0.95
	sun.shadow_bias = 0.041
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.4
	sun.shadow_enabled = false
	world.add_child(sun)
	river_environment = env
	river_sun = sun

func material_for(color: Color,use_vertex_color: bool = false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.vertex_color_use_as_albedo = use_vertex_color
	mat.roughness = 0.92
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

func add_water_ripple(point: Vector3, strength: float) -> void:
	if not active or not point.is_finite() or not is_finite(strength) or strength <= 0.0:
		return
	for i in range(RIPPLE_COUNT - 1, 0, -1):
		water_ripples[i] = water_ripples[i-1]
	water_ripples[0] = Vector4(point.x, point.z, 0.0, minf(strength, 1.0))
	if not submerged and render_budget.tier<2 and strength>=0.20:
		wildlife.shore_life.splash(point,strength)
	water_material.set_shader_parameter("impacts", water_ripples)
	set_process(true)

func advance_water_ripples(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0:
		return
	for i in range(RIPPLE_COUNT):
		var wave: Vector4 = water_ripples[i]
		if wave.w <= 0.0:
			break
		wave.z += delta / RIPPLE_LIFETIME_S
		water_ripples[i] = wave if wave.z < 1.0 else Vector4.ZERO
	water_material.set_shader_parameter("impacts", water_ripples)

func build_water() -> void:
	# Reuse the exact wet rows of the bed, including the two waterlines.
	var bed: PackedVector3Array = banks_mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var cols: int = banks_mesh.mesh.get_meta("wet_columns")
	var vertices := bed.slice(0,cols*(terrain.WATER_STEPS+1))
	var uv := PackedVector2Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in range(vertices.size()):
		var u := float(floori(float(i)/cols))/terrain.WATER_STEPS
		# Use fluvial coordinates: longitudinal station and cross-section.
		uv.append(Vector2(-vertices[i].y,(u-0.043*sin(TAU*u))*25.0))
		vertices[i].y = 0.0
		normals.append(Vector3.UP)
		if i%cols < cols-1 and i+cols < vertices.size():
			indices.append_array(PackedInt32Array([i,i+1,i+cols,i+cols,i+1,i+cols+1]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	water_material = RosWater.create(RIPPLE_COUNT)
	water_ripples.resize(RIPPLE_COUNT)
	water_ripples.fill(Vector4.ZERO)
	mesh.surface_set_material(0,water_material)
	river_mesh = MeshInstance3D.new()
	# Tight boxes for curved sections. A single AABB spanning both
	# meanders would include most of the dry, walkable bank.
	_water_bounds.clear()
	for start in range(0,cols-1,6):
		var bounds := AABB(vertices[start],Vector3.ZERO)
		for col in range(start,mini(cols,start+7)):
			bounds = bounds.expand(vertices[col])
			bounds = bounds.expand(vertices[col+terrain.WATER_STEPS*cols])
		_water_bounds.append(bounds.grow(0.08))
	river_mesh.name = "ExtendedRiverSurface"
	river_mesh.mesh = mesh
	world.add_child(river_mesh)

# Sample just the dry rows for a cheap horizon below the reflected trees.
# Including the complete terrain here would put the viewer behind the bed.
func _mirror_shoreline() -> void:
	var data := banks_mesh.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var cols: int = banks_mesh.mesh.get_meta("wet_columns")
	var dry := terrain.DRY_ROWS.size()
	var ribbon := SurfaceTool.new()
	ribbon.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cursor := 0
	for sign_i: int in [-1,1]:
		for inset: int in [0,5,15,23,28,dry]:
			var row: int = inset+terrain.WATER_STEPS if sign_i>0 else posmod(-inset,terrain.WATER_STEPS+1+2*dry)
			for col in range(cols):
				var i := row*cols+col
				var vertex := points[i]
				vertex.y = maxf(0.0,vertex.y)
				ribbon.set_color(colors[i])
				ribbon.set_normal(normals[i])
				ribbon.add_vertex(vertex)
				if inset>0 and col>0:
					for v: int in [cursor-cols-1,cursor-1,cursor-cols,cursor-cols,cursor-1,cursor]:
						ribbon.add_index(v)
				cursor += 1
	var proxy := MeshInstance3D.new()
	proxy.name = "ReflectedDryBanks"
	proxy.layers = MIRROR_SHORE
	proxy.mesh = ribbon.commit()
	proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	proxy.material_override = material_for(Color("#c8c5b9"),true)
	world.add_child(proxy)

func build_reflection() -> void:
	_mirror_shoreline()
	# Only dry scenery has layer 2. In particular, never sample this target
	# from the water material during its own reflection pass.
	reflection = SubViewport.new()
	reflection.name = "RosReflection"
	reflection.size = Vector2i(roundi(320.0*source_aspect),320)
	reflection.render_target_update_mode = SubViewport.UPDATE_DISABLED
	reflection.world_3d = view.find_world_3d()
	add_child(reflection)
	mirror_camera = Camera3D.new()
	mirror_camera.cull_mask = MIRROR_LAYER | MIRROR_SHORE
	mirror_camera.far = 296.0
	reflection.add_child(mirror_camera)
	mirror_camera.current = true
	water_material.set_shader_parameter("mirror_tex",reflection.get_texture())

# Reject a section only if its entire footprint is outside one plane.
# The camera is often stationary for minutes between casts.
func sees_water(eye: Camera3D) -> bool:
	var planes := eye.get_frustum()
	for box in _water_bounds:
		var inside := true
		var centre := box.get_center()
		var half := box.size*0.5
		for plane: Plane in planes:
			if plane.distance_to(centre)>plane.normal.abs().dot(half):
				inside = false
				break
		if inside:
			return true
	return false

func update_reflection(delta: float) -> void:
	if submerged or not reflect_scenery or not active:
		return
	mirror_age += delta
	var eye: Camera3D = follow_camera if third_person else camera
	var pose: Transform3D = eye.global_transform
	if not mirror_stale:
		# Reproject through minor movement. A large turn exposes previously
		# unseen scenery, so shorten the refresh interval temporarily.
		var turn := last_mirror_pose.basis.z.dot(pose.basis.z)<0.998
		var interval := mirror_interval*0.52 if turn else mirror_interval
		if last_mirror_pose.is_equal_approx(pose):
			interval *= 1.55 if third_person else 2.5
		if mirror_age<interval:
			return
	if pose!=_tested_pose or eye.fov!=_tested_fov:
		_tested_pose = pose
		_tested_fov = eye.fov
		_mirror_occluded = not sees_water(eye)
	if _mirror_occluded:
		reflection.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if not mirror_stale:
			water_material.set_shader_parameter("reflections_enabled",false)
		mirror_stale = true
		return
	mirror_camera.fov = eye.fov
	mirror_camera.keep_aspect = eye.keep_aspect
	var flip := Basis.from_scale(Vector3(1,-1,1))
	var reflected := flip*pose.basis*Basis.from_scale(Vector3(-1,1,1))
	mirror_camera.global_transform = Transform3D(reflected,flip*pose.origin)
	last_mirror_pose = pose
	water_material.set_shader_parameter("reflected_view",pose.affine_inverse())
	mirror_age = 0.0
	mirror_stale = false
	reflection.render_target_update_mode = SubViewport.UPDATE_ONCE
	water_material.set_shader_parameter("reflections_enabled",true)

func terrain_material(base: Color, use_vertex_color: bool) -> ShaderMaterial:
	return preload("res://ros_soil.gd").build(base,use_vertex_color,reaches.grain())

func build_terrain() -> void:
	var ground := MeshInstance3D.new()
	var ground_mesh := PlaneMesh.new()
	ground_mesh.size = Vector2(1400,1400)
	ground_mesh.material = terrain_material(Color("#53633b"), false)
	ground.mesh = ground_mesh
	ground.position = Vector3(0,-6.2,-350)
	world.add_child(ground)
	shore_material = terrain_material(Color.WHITE,true)
	banks_mesh = MeshInstance3D.new()
	banks_mesh.name = "ShoreTerrain"
	# The dive camera uses a wet-only subset of this indexed surface.
	banks_mesh.layers = DRY_DETAIL
	banks_mesh.mesh = create_bank_mesh(RosTerrain.DEFAULT_BANK_RELIEF)
	world.add_child(banks_mesh)

func create_bank_mesh(relief: float) -> ArrayMesh:
	var current: ArrayMesh = banks_mesh.mesh as ArrayMesh if is_instance_valid(banks_mesh) else null
	if current != null and current.get_meta("bank_relief",-1.0) == relief and current.surface_get_material(0) == shore_material:
		return current
	return terrain.mesh(shore_material,relief)

func plant_batch(label: String, mesh: Mesh, transforms: Array[Transform3D], tints: Array[Color], bends := PackedColorArray()) -> void:
	if transforms.is_empty():
		return
	var mat: StandardMaterial3D = material_for(Color.WHITE, true)
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = not bends.is_empty()
	batch.mesh = mesh
	batch.instance_count = lod.capture(label,transforms,tints)
	assert(bends.is_empty() or bends.size()==batch.instance_count)
	for i in range(batch.instance_count):
		batch.set_instance_transform(i, transforms[i])
		batch.set_instance_color(i, tints[i])
		if batch.use_custom_data:
			batch.set_instance_custom_data(i,bends[i])
			if label=="TreeTrunks":
				_record_stem(transforms[i],bends[i])
	var instance := MultiMeshInstance3D.new()
	instance.name = label
	instance.set_meta("recipe_count",transforms.size())
	instance.layers = MIRROR_LAYER
	instance.multimesh = batch
	if label=="BankGrasses" or label=="ShoreReeds":
		if not blades:
			blades = ShaderMaterial.new()
			blades.shader = Shader.new()
			blades.shader.code = GRASS_SHADER
			blades.set_shader_parameter("wind",0.35)
		instance.material_override = blades
	else:
		instance.material_override = mat
	world.add_child(instance)
	vegetation_batches.append(instance)
	if label == "TreeAndShrubCrowns":
		crown_batch = batch
		base_crown = mesh

func plant_transform(center: Vector3, dimensions: Vector3, yaw: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(dimensions), center)

func is_dry_root(p: Vector3) -> bool:
	return p.is_finite() and not is_river_water(p)

# Architectural silhouettes inspired by the original Ros photograph.
# Screen composition is converted to real world coordinates at a fixed dry depth.
func landmark_point(uv: Vector2, z: float) -> Vector3:
	var half_fov: float = tan(deg_to_rad(FOV * 0.5))
	var ray: Vector3 = camera_basis * Vector3((2.0 * uv.x - 1.0) * source_aspect * half_fov, (1.0 - 2.0 * uv.y) * half_fov, -1.0)
	return Vector3(0.0, EYE_HEIGHT, 0.0) + ray * (z / ray.z)

func landmark_part(parent: Node3D, mesh: Mesh, center: Vector3, dimensions: Vector3, mat: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.layers = MIRROR_LAYER
	part.material_override = mat
	part.position = center
	part.scale = dimensions
	parent.add_child(part)
	return part

func build_landmarks() -> void:
	preload("res://ros_castle_hill.gd").new().build(self)

func apply_landmark_recipe(recipe: Dictionary) -> bool:
	if not is_instance_valid(church_landmark) or not is_instance_valid(bell_landmark):
		return false
	var groups: Array[Node3D] = []
	for name in ["church","bell"]:
		var group := Node3D.new()
		group.name = "ContentArchitecture"
		for part in recipe.get(name,[]):
			var mesh: PrimitiveMesh
			match part["shape"]:
				"box":
					var box := BoxMesh.new()
					box.size = Vector3.ONE
					mesh = box
				"cylinder":
					var cylinder := CylinderMesh.new()
					cylinder.top_radius = 0.5
					cylinder.bottom_radius = 0.5
					cylinder.height = 1.0
					cylinder.radial_segments = 12
					cylinder.rings = 0
					mesh = cylinder
				"sphere":
					var sphere := SphereMesh.new()
					sphere.radius = 0.5
					sphere.height = 1.0
					sphere.radial_segments = 12
					sphere.rings = 6
					mesh = sphere
			landmark_part(group,mesh,part["position"],part["size"],material_for(part["color"]))
		groups.append(group)
	for old in landmark_overrides:
		if is_instance_valid(old):
			old.free()
	landmark_overrides.clear()
	var roots: Array[Node3D] = [church_landmark,bell_landmark]
	for i in range(roots.size()):
		var root: Node3D = roots[i]
		var group: Node3D = groups[i]
		var replacing: bool = group.get_child_count() > 0
		for part in root.get_children():
			if part is MeshInstance3D:
				part.visible = not replacing
		if replacing:
			root.add_child(group)
			landmark_overrides.append(group)
		else:
			group.free()
	landmark_recipe = recipe.duplicate(true)
	return true

func build_vegetation() -> void:
	preload("res://ros_flora.gd").build(self)

# Quality is presentation only. Keep physics, cast reach and the number
# of simulated shoals identical, including when auto changes tier mid-cast.
func set_quality(index: int) -> void:
	if index<0 or index>=PRESETS.size():
		return
	quality_index = index
	adaptive_render_enabled = index==4 or (index==0 and OS.has_feature("android") and DisplayServer.get_name()!="headless")
	render_budget.select(index,adaptive_render_enabled,performance.minimum_tier,DisplayServer.window_get_size().y)
	apply_render_tier()

func apply_render_tier() -> void:
	if parked:
		return
	var tier := render_budget.tier
	view.size = render_budget.render_size(source_aspect)
	if material is ShaderMaterial:
		material.set_shader_parameter("smooth_edges",tier<2)
	shore_material.set_shader_parameter("relief",tier<2)
	RosWater.set_detail(water_material,tier<2)
	atmosphere.material.set_shader_parameter("economy",tier>=2)
	banks.set_tier(tier)
	lod.set_tier(tier)
	# Reserve the extra pixels for the primary view, not its reflection.
	var mirror_boost := mini(render_budget.boost,2)
	var mirror_height: int = [384,288,176,128][tier]+mirror_boost*64
	reflection.size = Vector2i(roundi(mirror_height*source_aspect),mirror_height)
	mirror_interval = [0.12,0.18,0.25,0.5][tier]-0.012*mirror_boost
	reflect_scenery = tier<3
	mirror_stale = true
	if not reflect_scenery:
		reflection.render_target_update_mode = SubViewport.UPDATE_DISABLED
		water_material.set_shader_parameter("reflections_enabled",false)
	elif active:
		update_reflection(0.0)
	# One orthographic map covers the immediate bank. The distant
	# canopy uses the baked shade mask at every detail level.
	river_sun.directional_shadow_max_distance = 18.0
	river_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sync_shadows()
	river_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _sync_shadows() -> void:
	var near_sun := not submerged and weather.night<0.83 and weather._rain<0.76 and (not river_environment.fog_enabled or river_environment.fog_density<0.041)
	# At a grazing angle the bank can shelter the strand. At midday
	# keep it as a receiver without redrawing the entire bed into the atlas.
	var elevation := river_sun.basis.z.y
	banks_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if elevation<0.34 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shore_material.set_shader_parameter("rain_wet",weather._rain)
	shore_material.set_shader_parameter("sun_beam",river_sun.basis.z)
	var daylight := smoothstep(0.02,0.49,elevation)*clampf(river_sun.light_energy,0.0,1.0)*(1.0-weather._rain)
	shore_material.set_shader_parameter("sun_flux",daylight)
	water_material.set_shader_parameter("glint_color",river_sun.light_color)
	water_material.set_shader_parameter("direct_sun",minf(1.0,river_sun.light_energy)*(1.0-0.96*weather._rain))
	river_sun.shadow_enabled = near_sun and render_budget.tier==0 and (quality_index==3 or adaptive_render_enabled)

func set_submerged(value: bool) -> void:
	if value:
		wildlife.shore_life.pause()
	if submerged==value:
		return
	submerged = value
	mirror_stale = true
	_sync_shadows()
	if value:
		_underside = RosWater.underside(water_material,_underside)
		river_mesh.material_override = _underside
		reflection.render_target_update_mode = SubViewport.UPDATE_DISABLED
		weather.pause()
	else:
		river_mesh.material_override = null
		# Daylight and wind may have changed while below the surface.
		sync_surface()

func sync_surface(refresh_mirror := true) -> void:
	_sync_shadows()
	atmosphere.sync(self)
	var wind: float = water_material.get_shader_parameter("wind")
	blades.set_shader_parameter("wind",wind)
	for label in [&"BranchFoliage",&"TreeTrunks",&"TreeAndShrubCrowns"]:
		var canopy := world.get_node(NodePath(label)).material_override as ShaderMaterial
		if canopy:
			canopy.set_shader_parameter("wind",wind)
	if refresh_mirror:
		mirror_stale = true

func _process(delta: float) -> void:
	if not active or not is_instance_valid(view):
		return
	var eye: Camera3D = follow_camera if third_person else camera
	# Time, weather, ripple lifetime and the physics continue underwater.
	var changed := weather.tick(delta,eye,render_budget.tier>=2)
	if not submerged:
		lod.follow(eye.global_position)
		if changed:
			sync_surface(weather._mode!=RosWeather.AUTO)
		reaches.tick(self,delta)
		wildlife.tick(delta,eye,render_budget.tier)
		update_reflection(delta)
	elif changed:
		_sync_shadows()
		_underside = RosWater.underside(water_material,_underside)
	if water_ripples[0].w > 0.0:
		advance_water_ripples(delta)
	var thermal_change := performance.sample(delta)
	if not adaptive_render_enabled:
		return
	if thermal_change and render_budget.apply_thermal(performance.minimum_tier):
		apply_render_tier()
	var previous := render_budget.tier
	var prior_boost := render_budget.boost
	if render_budget.sample(delta,Engine.max_fps):
		render_budget.tier = maxi(render_budget.tier,performance.minimum_tier)
		if previous==render_budget.tier and prior_boost==render_budget.boost:
			return
		apply_render_tier()
		print("ROS_ADAPTIVE_RENDER tier=",render_budget.tier," size=",view.size," fps=",snappedf(render_budget.last_fps,0.1))

# Transition between actual fishing locations. Menus and short pauses
# use update_view(false) alone, so opening a bag cannot thrash the cache.
func park_location() -> void:
	update_view(false)
	lod.suspend()
	_underside = null
	view.size = Vector2i(2,2)
	reflection.size = Vector2i(2,2)
	parked = true

func update_view(visible_now: bool) -> bool:
	if active == visible_now:
		return false
	if visible_now and parked:
		parked = false
		apply_render_tier()
	active = visible_now
	if not active:
		wildlife.shore_life.pause()
	queue_redraw()
	performance.reset_window()
	render_budget.reset_samples()
	if not active and water_ripples[0].w > 0.0:
		water_ripples.fill(Vector4.ZERO)
		water_material.set_shader_parameter("impacts", water_ripples)
	set_process(active)
	mirror_stale = true
	if active:
		lod.follow((follow_camera if third_person else camera).global_position)
		update_reflection(0.0)
	else:
		weather.pause()
		reflection.render_target_update_mode = SubViewport.UPDATE_DISABLED
	# Animate only the visible experimental river, never while in menus.
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	return true

func texture() -> Texture2D:
	return view.get_texture()

func verify_geometry() -> bool:
	if not AdaptiveRenderBudget.verify_policy():
		return false
	# The camera projection remains aligned at every supported viewport scale.
	var original_size: Vector2i = view.size
	var projected_ok: bool = true
	var test_budget := AdaptiveRenderBudget.new()
	for tier in range(AdaptiveRenderBudget.HEIGHTS.size()):
		test_budget.tier = tier
		view.size = test_budget.render_size(source_aspect)
		for i in range(outline.size()):
			var uv: Vector2 = camera.unproject_position(water_points[i]) / Vector2(view.size)
			if uv.distance_to(outline[i]) > 0.003:
				projected_ok = false
	view.size = original_size
	if not projected_ok:
		return false
	print("ROS_ADAPTIVE_RENDER_POLICY_PASS")
	if water_points.size() != outline.size() or water_triangles.size() != (outline.size()-2)*3:
		return false
	for i in range(outline.size()):
		if not water_points[i].is_finite() or absf(water_points[i].y) > 0.0001:
			return false
		if world_to_uv(water_points[i]).distance_to(outline[i]) > 0.0001:
			return false
		# Verify against the actual Godot camera, not only the inverse formula.
		var camera_uv: Vector2 = camera.unproject_position(water_points[i])/Vector2(view.size)
		if camera_uv.distance_to(outline[i]) > 0.003:
			return false
	for p in water_points:
		if not is_river_water(p):
			return false
	if river_mesh.mesh.get_surface_count() != 1 or banks_mesh.mesh.get_surface_count() != 1:
		return false
	var bed: PackedVector3Array = banks_mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var wet_count: int = int(banks_mesh.mesh.get_meta("wet_columns"))*(terrain.WATER_STEPS+1)
	var deepest: float = 0.0
	for i in range(0,wet_count,7):
		var d: float = depth_at_world(bed[i])
		if absf(d+bed[i].y)>0.001 or d>terrain.MAX_DEPTH_M:
			return false
		deepest = maxf(deepest,d)
	if deepest < 4.9 or depth_at_world(Vector3.ZERO) > 0.0:
		return false
	print("ROS_RIVERBED_PASS wet=",wet_count," max=",deepest)
	var bank_mat := banks_mesh.mesh.surface_get_material(0) as ShaderMaterial
	if bank_mat == null or bank_mat.shader == null:
		return false
	if water_material == null or water_material.shader == null or river_mesh.mesh.surface_get_material(0) != water_material:
		return false
	var configured_speed: Variant = water_material.get_shader_parameter("flow_speed")
	if not configured_speed is float or not is_equal_approx(configured_speed, 0.65):
		return false
	if vegetation_batches.size() != 6 or vegetation_roots.is_empty() or trunk_obstacles.is_empty():
		return false
	var plant_count: int = 0
	for batch in vegetation_batches:
		if batch.multimesh == null or not batch.multimesh.use_colors:
			return false
		plant_count += int(batch.get_meta("recipe_count",batch.multimesh.instance_count))
	print("ROS_FLORA batches=",vegetation_batches.size()," instances=",plant_count)
	if plant_count < 1200 or plant_count > 12000:
		return false
	for root in vegetation_roots:
		if not root.is_finite() or not is_dry_root(root):
			return false
	if church_landmark == null or bell_landmark == null or landmark_hill == null or landmark_tips.size() != 2:
		return false
	for landmark: Node3D in [church_landmark, bell_landmark]:
		if landmark.position.y <= 0.0 or not is_dry_root(landmark.position) or landmark.get_child_count() < 5:
			return false
	for tip in landmark_tips:
		var projected: Vector2 = world_to_uv(tip)
		if not projected.is_finite() or projected.y < 0.0 or projected.y > 0.10:
			return false
	var was_active: bool = active
	update_view(true)
	var running: bool = view.render_target_update_mode == SubViewport.UPDATE_ALWAYS
	var test_point := water_points[0]
	var direct: Vector2 = camera.unproject_position(test_point)/Vector2(view.size)
	var mirrored: Vector2 = mirror_camera.unproject_position(test_point)/Vector2(reflection.size)
	if absf(direct.x+mirrored.x-1.0)>0.004 or absf(direct.y-mirrored.y)>0.004 or river_mesh.layers & mirror_camera.cull_mask:
		return false
	print("ROS_MIRROR_PROJECTION_PASS")
	var original_nodes: int = world.get_child_count()
	var impact: Vector3 = water_points[0]
	for i in range(RIPPLE_COUNT + 1):
		add_water_ripple(impact, 1.5)
	advance_water_ripples(RIPPLE_LIFETIME_S * 0.5)
	var waves: PackedVector4Array = water_material.get_shader_parameter("impacts")
	var waves_ok: bool = waves.size() == RIPPLE_COUNT and world.get_child_count() == original_nodes
	waves_ok = waves_ok and waves[0].is_equal_approx(Vector4(impact.x, impact.z, 0.5, 1.0))
	advance_water_ripples(RIPPLE_LIFETIME_S)
	waves_ok = waves_ok and water_ripples[0] == Vector4.ZERO
	add_water_ripple(impact, 0.5)
	update_view(false)
	var stopped: bool = view.render_target_update_mode == SubViewport.UPDATE_DISABLED and reflection.render_target_update_mode == SubViewport.UPDATE_DISABLED
	waves_ok = waves_ok and water_ripples[0] == Vector4.ZERO
	update_view(was_active)
	return running and stopped and waves_ok
