extends Node
# Native 3D river. The original photo coordinates stay available for legacy data.
# This is a constructed scene inspired by the original photograph, not a survey.
const FOV: float = 58.0
const EYE_HEIGHT: float = 3.4
const AdaptiveRenderBudget = preload("res://adaptive_render_budget.gd")
var render_budget: AdaptiveRenderBudget = AdaptiveRenderBudget.new()
var adaptive_render_enabled: bool = false
var performance := preload("res://ros_performance.gd").new()
const PRESETS := ["Авто","Економна","Збалансована","Висока"]
var quality_index := 0
const RosTerrain = preload("res://ros_terrain.gd")
var terrain := RosTerrain.new()
const RosWeather = preload("res://ros_weather.gd")
var weather := RosWeather.new()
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
var third_person: bool = false
var river_mesh: MeshInstance3D
var banks_mesh: MeshInstance3D
var active: bool = false
var water_material: ShaderMaterial
const RosWater = preload("res://ros_water.gd")
const MIRROR_LAYER := 2
var reflection: SubViewport
var mirror_camera: Camera3D
var mirror_stale := true
var mirror_interval := 0.125
var mirror_age := 0.0
var reflect_scenery := true
var last_mirror_pose := Transform3D.IDENTITY
# Impacts are ordered newest first. Each carries world X/Z, normalised
# age and strength. The shader needs neither a clock epoch nor a history texture.
const RIPPLE_COUNT: int = 4
const RIPPLE_LIFETIME_S: float = 1.60
var water_ripples := PackedVector4Array()
var shore_material: ShaderMaterial
var river_environment: Environment
var river_sun: DirectionalLight3D
var vegetation_batches: Array[MultiMeshInstance3D] = []
var crown_batch: MultiMesh
var base_crown: Mesh
var blades: ShaderMaterial
const GRASS_SHADER := """shader_type spatial;
render_mode cull_disabled,world_vertex_coords;
uniform float wind = 0.35;
void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	float height = clamp(VERTEX.y-base.y,0.0,1.35);
	float phase = dot(base.xz,vec2(0.68,0.39));
	float gust = sin(phase-TIME*2.3) + sin(phase*1.42-TIME*3.82)*0.4;
	VERTEX.xz += vec2(0.114,-0.068)*height*height*wind*(0.62+gust);
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.96;
	SPECULAR = 0.18;
}
"""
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
	build_reflection()
	weather.setup(self)
	reaches.setup(self)
	wildlife.setup(self)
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
	var relief: float = float(banks_mesh.mesh.get_meta("bank_relief",1.0))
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
			follow_camera.near = camera.near
			follow_camera.far = camera.far
			world.add_child(follow_camera)
		third_person = true
		shore_material.set_shader_parameter("cast_contact",true)
		update_follow_camera()
		follow_camera.make_current()
	else:
		third_person = false
		shore_material.set_shader_parameter("cast_contact",false)
		camera.make_current()
	return true

func update_follow_camera() -> void:
	if not third_person:
		return
	# Orbit about the player, with open water on the right of the portrait view.
	shore_material.set_shader_parameter("angler_pose",Vector4(camera.position.x,camera.position.z,cos(walk_yaw),-sin(walk_yaw)))
	var tilt: float = clampf(walk_pitch*0.6,-0.56,-0.085)
	var basis := Basis(Vector3.UP,walk_yaw+0.14)*Basis(Vector3.RIGHT,tilt)
	var pivot: Vector3 = camera.position+Vector3.DOWN*0.34+basis.x*0.48
	var back := 4.55
	var origin := Vector2(pivot.x,pivot.z)
	var offset := Vector2(basis.z.x,basis.z.z)
	for tree in trunk_obstacles:
		var trunk := Vector2(tree.x,tree.z)
		var t := clampf((trunk-origin).dot(offset)/offset.length_squared(),0.0,back)
		if (origin+t*offset).distance_squared_to(trunk)<pow(tree.y+0.18,2):
			back = maxf(0.76,t-tree.y-0.28)
	follow_camera.transform = Transform3D(basis,pivot+basis.z*back)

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
	sky_mat.sky_top_color = Color("#548ac0")
	sky_mat.sky_curve = 0.23
	sky_mat.sky_horizon_color = Color("#eee3cb")
	sky_mat.ground_bottom_color = Color("#344b2c")
	sky_mat.ground_horizon_color = Color("#b9bf9a")
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#dce6e4")
	env.ambient_light_energy = 0.7
	# Separate the winding reaches in the distance in the clear-day preset.
	env.fog_enabled = true
	env.fog_density = 0.0034
	env.fog_light_color = Color("#bdcaca")
	env.fog_sky_affect = 0.08
	environment_node.environment = env
	world.add_child(environment_node)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32,-36,0)
	sun.light_color = Color("#fff0cd")
	sun.light_energy = 1.1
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
	river_mesh.name = "ExtendedRiverSurface"
	river_mesh.mesh = mesh
	world.add_child(river_mesh)

func build_reflection() -> void:
	# Only dry scenery has layer 2. In particular, never sample this target
	# from the water material during its own reflection pass.
	reflection = SubViewport.new()
	reflection.name = "RosReflection"
	reflection.size = Vector2i(roundi(320.0*source_aspect),320)
	reflection.render_target_update_mode = SubViewport.UPDATE_DISABLED
	reflection.world_3d = view.find_world_3d()
	add_child(reflection)
	mirror_camera = Camera3D.new()
	mirror_camera.cull_mask = MIRROR_LAYER
	mirror_camera.far = 296.0
	reflection.add_child(mirror_camera)
	mirror_camera.current = true
	water_material.set_shader_parameter("mirror_tex",reflection.get_texture())

func update_reflection(delta: float) -> void:
	if not reflect_scenery or not active:
		return
	mirror_age += delta
	var eye: Camera3D = follow_camera if third_person else camera
	var pose: Transform3D = eye.global_transform
	if not mirror_stale and (mirror_age < mirror_interval or (last_mirror_pose.is_equal_approx(pose) and mirror_age < mirror_interval*2.5)):
		return
	mirror_camera.fov = eye.fov
	mirror_camera.keep_aspect = eye.keep_aspect
	var flip := Basis.from_scale(Vector3(1,-1,1))
	var reflected := flip*pose.basis*Basis.from_scale(Vector3(-1,1,1))
	mirror_camera.global_transform = Transform3D(reflected,flip*pose.origin)
	last_mirror_pose = pose
	mirror_age = 0.0
	mirror_stale = false
	reflection.render_target_update_mode = SubViewport.UPDATE_ONCE
	water_material.set_shader_parameter("reflections_enabled",true)

func terrain_material(base: Color, use_vertex_color: bool) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode cull_disabled;
uniform vec4 terrain_tint : source_color = vec4(1.0);
uniform bool use_vertex_color = false;
uniform bool use_shore_detail = false;
uniform vec4 angler_pose = vec4(0.0);
uniform bool cast_contact = false;
uniform sampler2D shore_detail : source_color, filter_linear, repeat_enable;
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
varying vec3 terrain_world;
void vertex() {
	terrain_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = terrain_world.xz;
	float broad = texture(grit,p*0.061).r;
	vec2 grain = texture(grit,p*0.71).rg;
	vec2 flecks = texture(grit,vec2(p.x+p.y,p.x-p.y)*2.7).rg;
	float detail_fade = 1.0 - smoothstep(10.0, 48.0, length(VERTEX));
	vec3 base = use_vertex_color ? COLOR.rgb : terrain_tint.rgb;
	float wet = 1.0-smoothstep(-0.13,0.14,terrain_world.y);
	float grass = smoothstep(0.0,0.105,base.g-base.r);
	float stones = smoothstep(0.64,0.85,flecks.g) * (1.0-grass);
	float patches = broad*0.38+grain.r*0.30+grain.g*0.32;
	ALBEDO = base * (0.58+patches*0.82 + detail_fade*(flecks.r-0.5)*0.59);
	ALBEDO = mix(ALBEDO,vec3(0.51,0.46,0.37),stones*0.58*detail_fade);
	ALBEDO *= mix(vec3(1.0),vec3(0.74,0.82,0.83),wet);
	if (wet>0.0 && detail_fade>0.0) {
		float caustic = 1.0 - smoothstep(0.0,0.065,abs(texture(grit,p*0.43-TIME*0.042).r-grain.g));
		ALBEDO *= 1.0+caustic*wet*detail_fade*0.23;
	}
	if (use_shore_detail) {
		vec3 detail = texture(shore_detail, p * 0.65).rgb;
		ALBEDO *= mix(vec3(1.0), 0.65 + detail * 0.7, detail_fade * 0.8);
	}
	// Soft boot contacts follow the same curved ground even without a
	// shadow map. The horizontal axis turns with the angler.
	if (cast_contact) {
		vec2 delta = p-angler_pose.xy;
		vec2 along = angler_pose.zw;
		vec2 local = vec2(dot(delta,along),dot(delta,vec2(-along.y,along.x)));
		vec2 sole = vec2(abs(local.x)-0.14,local.y+0.068)*vec2(9.2,5.6);
		vec2 soft = local*vec2(1.9,2.5);
		ALBEDO *= 1.0 - 0.52*exp2(-dot(sole,sole)) - 0.25*exp2(-dot(soft,soft));
	}
	ROUGHNESS = mix(0.94,0.51,wet);
	SPECULAR = 0.12+0.18*wet;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("grit",reaches.grain())
	mat.set_shader_parameter("terrain_tint", base)
	mat.set_shader_parameter("use_vertex_color", use_vertex_color)
	mat.set_shader_parameter("use_shore_detail", false)
	return mat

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
	banks_mesh.mesh = create_bank_mesh(1.0)
	world.add_child(banks_mesh)

func create_bank_mesh(relief: float) -> ArrayMesh:
	var current: ArrayMesh = banks_mesh.mesh as ArrayMesh if is_instance_valid(banks_mesh) else null
	if current != null and current.get_meta("bank_relief",-1.0) == relief and current.surface_get_material(0) == shore_material:
		return current
	return terrain.mesh(shore_material,relief)

func plant_batch(label: String, mesh: Mesh, transforms: Array[Transform3D], tints: Array[Color]) -> void:
	if transforms.is_empty():
		return
	var mat: StandardMaterial3D = material_for(Color.WHITE, true)
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	batch.instance_count = transforms.size()
	for i in range(transforms.size()):
		batch.set_instance_transform(i, transforms[i])
		batch.set_instance_color(i, tints[i])
	var instance := MultiMeshInstance3D.new()
	instance.name = label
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

func landmark_dome(parent: Node3D, x: float, y: float, z: float, radius: float, gold: Material, wall: Material) -> void:
	var drum := CylinderMesh.new()
	drum.height = 1.0
	drum.top_radius = 0.5
	drum.bottom_radius = 0.5
	drum.radial_segments = 12
	landmark_part(parent, drum, Vector3(x, y + radius * 0.35, z), Vector3(radius * 1.45, radius * 0.70, radius * 1.45), wall)
	# Lathed onion-shaped dome rather than a plain sphere.
	var profile: Array[Vector2] = [Vector2(0.0,0.0), Vector2(0.63,0.0), Vector2(0.92,0.25), Vector2(1.0,0.52), Vector2(0.82,0.85), Vector2(0.42,1.12), Vector2(0.15,1.4), Vector2(0.0,1.52)]
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	for band in range(profile.size() - 1):
		for segment in range(16):
			var a: float = float(segment) * TAU / 16.0
			var b: float = float(segment + 1) * TAU / 16.0
			var lo: Vector2 = profile[band]
			var hi: Vector2 = profile[band+1]
			var p0 := Vector3(cos(a)*lo.x, lo.y, sin(a)*lo.x)
			var p1 := Vector3(cos(b)*lo.x, lo.y, sin(b)*lo.x)
			var p2 := Vector3(cos(b)*hi.x, hi.y, sin(b)*hi.x)
			var p3 := Vector3(cos(a)*hi.x, hi.y, sin(a)*hi.x)
			for p in [p0,p1,p2,p0,p2,p3]:
				verts.append(p)
				norms.append(Vector3(p.x, 0.45, p.z).normalized())
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	var dome := ArrayMesh.new()
	dome.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	landmark_part(parent, dome, Vector3(x, y + radius * 0.7, z), Vector3.ONE * radius, gold)
	var cross_y: float = y + radius * 2.22
	landmark_part(parent, BoxMesh.new(), Vector3(x, cross_y + radius * 0.20, z), Vector3(radius * 0.07, radius * 0.44, radius * 0.07), gold)
	landmark_part(parent, BoxMesh.new(), Vector3(x, cross_y + radius * 0.27, z), Vector3(radius * 0.28, radius * 0.065, radius * 0.07), gold)

func build_landmarks() -> void:
	var far_z: float = 0.0
	for p in water_points:
		far_z = minf(far_z, p.z)
	var z: float = far_z - 19.0
	var church_base: Vector3 = landmark_point(Vector2(0.29, 0.18), z)
	var bell_base: Vector3 = landmark_point(Vector2(0.61, 0.18), z)
	var target_height: float = landmark_point(Vector2(0.29, 0.035), z).y - church_base.y
	var unit: float = target_height / 4.0
	var white: StandardMaterial3D = material_for(Color("#e7e3d4"))
	var trim: StandardMaterial3D = material_for(Color("#ad9c78"))
	var dark: StandardMaterial3D = material_for(Color("#333a35"))
	var gold: StandardMaterial3D = material_for(Color("#c6a449"))
	gold.metallic = 0.32
	gold.roughness = 0.38
	var hill := CylinderMesh.new()
	hill.top_radius = 0.72
	hill.bottom_radius = 1.0
	hill.height = 1.0
	hill.radial_segments = 24
	var hill_center: Vector3 = (church_base + bell_base) * 0.5
	var hill_height: float = hill_center.y + 0.12
	landmark_hill = landmark_part(world, hill, Vector3(hill_center.x, -0.12 + hill_height * 0.5, z), Vector3(absf(bell_base.x - church_base.x) * 1.2 + unit * 4.0, hill_height, 8.0), terrain_material(Color("#53633b"), false))
	landmark_hill.name = "ChurchHill"
	church_landmark = Node3D.new()
	church_landmark.name = "RosChurch"
	world.add_child(church_landmark)
	church_landmark.position = church_base
	church_landmark.scale = Vector3.ONE * unit
	landmark_part(church_landmark, BoxMesh.new(), Vector3(0, 1.0, 0), Vector3(2.9, 2.0, 2.0), white)
	landmark_part(church_landmark, BoxMesh.new(), Vector3(0, 2.04, 0), Vector3(3.08, 0.13, 2.18), trim)
	landmark_part(church_landmark, BoxMesh.new(), Vector3(0, 0.43, 1.02), Vector3(0.38, 0.82, 0.05), dark)
	# Shallow projecting masonry and cornices break up sunlit blank walls.
	var stone := material_for(Color("#97856a"))
	var shadow := material_for(Color("#5b594d"))
	landmark_part(church_landmark,BoxMesh.new(),Vector3(0,0.05,0),Vector3(3.03,0.24,2.11),stone)
	landmark_part(church_landmark,BoxMesh.new(),Vector3(0,1.924,0),Vector3(3.02,0.072,2.1),shadow)
	landmark_part(church_landmark,BoxMesh.new(),Vector3(0,1.04,1.04),Vector3(0.77,0.10,0.34),trim)
	for x in [-1.35,-0.53,0.53,1.35]:
		landmark_part(church_landmark,BoxMesh.new(),Vector3(x,1.00,1.04),Vector3(0.105,1.82,0.10),trim)
	for x in [-0.289,0.289]:
		landmark_part(church_landmark,BoxMesh.new(),Vector3(x,0.52,1.09),Vector3(0.078,0.98,0.13),stone)
	landmark_part(church_landmark,BoxMesh.new(),Vector3(0,1.46,1.02),Vector3(0.21,0.43,0.06),dark)
	for x in [-0.95, 0.95]:
		landmark_part(church_landmark, BoxMesh.new(), Vector3(x, 1.22, 1.02), Vector3(0.17, 0.67, 0.06), dark)
	landmark_dome(church_landmark, 0.0, 2.1, 0.0, 0.70, gold, white)
	landmark_dome(church_landmark, -1.05, 2.1, 0.12, 0.39, gold, white)
	landmark_dome(church_landmark, 1.05, 2.1, 0.12, 0.39, gold, white)
	bell_landmark = Node3D.new()
	bell_landmark.name = "RosBellTower"
	world.add_child(bell_landmark)
	bell_landmark.position = bell_base
	bell_landmark.scale = Vector3.ONE * unit
	landmark_part(bell_landmark, BoxMesh.new(), Vector3(0, 1.20, 0), Vector3(0.85, 2.4, 0.85), white)
	landmark_part(bell_landmark, BoxMesh.new(), Vector3(0, 2.4, 0), Vector3(1.03, 0.13, 1.03), trim)
	landmark_part(bell_landmark, BoxMesh.new(), Vector3(0, 2.78, 0), Vector3(0.67, 0.68, 0.67), white)
	landmark_part(bell_landmark, BoxMesh.new(), Vector3(0, 2.77, 0.35), Vector3(0.23, 0.42, 0.05), dark)
	landmark_part(bell_landmark,BoxMesh.new(),Vector3(0,1.66,0.43),Vector3(0.185,0.54,0.08),dark)
	landmark_part(bell_landmark,BoxMesh.new(),Vector3(0,0.69,0),Vector3(0.94,0.14,0.94),trim)
	landmark_part(bell_landmark,BoxMesh.new(),Vector3(0,2.30,0),Vector3(0.96,0.07,0.96),shadow)
	landmark_dome(bell_landmark, 0.0, 3.12, 0.0, 0.32, gold, white)
	landmark_tips = PackedVector3Array([church_base + Vector3.UP * unit * 3.95, bell_base + Vector3.UP * unit * 3.95])

# Keep original landmark roots and all original parts. Replacement children
# are recreated from data only; an empty recipe restores built-in visibility.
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
	adaptive_render_enabled = index==0 and OS.has_feature("android") and DisplayServer.get_name()!="headless"
	render_budget.reset_samples()
	render_budget.tier = performance.minimum_tier if adaptive_render_enabled else [0,3,1,0][index]
	apply_render_tier()

func apply_render_tier() -> void:
	var tier := render_budget.tier
	view.size = render_budget.render_size(source_aspect)
	var mirror_height: int = [320,256,176,128][tier]
	reflection.size = Vector2i(roundi(mirror_height*source_aspect),mirror_height)
	mirror_interval = [0.12,0.18,0.25,0.5][tier]
	reflect_scenery = tier<3
	mirror_stale = true
	if not reflect_scenery:
		reflection.render_target_update_mode = SubViewport.UPDATE_DISABLED
		water_material.set_shader_parameter("reflections_enabled",false)
	elif active:
		update_reflection(0.0)
	river_sun.shadow_enabled = quality_index==3
	river_sun.directional_shadow_max_distance = 30.0
	river_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	river_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for batch in vegetation_batches:
		var fraction := 1.0
		if batch.name==&"BankGrasses" or batch.name==&"BranchFoliage":
			fraction = [1.0,0.82,0.6,0.32][tier]
		batch.multimesh.visible_instance_count = roundi(batch.multimesh.instance_count*fraction)

func _process(delta: float) -> void:
	if not active or not is_instance_valid(view):
		return
	var eye: Camera3D = follow_camera if third_person else camera
	if weather.tick(delta,eye,render_budget.tier>=2):
		blades.set_shader_parameter("wind",water_material.get_shader_parameter("wind"))
		mirror_stale = true
	reaches.tick(self,delta)
	wildlife.tick(delta,eye,render_budget.tier)
	update_reflection(delta)
	if water_ripples[0].w > 0.0:
		advance_water_ripples(delta)
	var thermal_change := performance.sample(delta)
	if not adaptive_render_enabled:
		return
	var capped := Engine.max_fps > 0 and Engine.max_fps < 58
	if thermal_change and (capped or render_budget.tier<performance.minimum_tier):
		render_budget.tier = performance.minimum_tier
		render_budget.reset_samples()
		apply_render_tier()
	# Respect explicit frame caps below the 60 FPS budget.
	if capped:
		render_budget.reset_samples()
		return
	var previous := render_budget.tier
	if render_budget.sample(delta):
		render_budget.tier = maxi(render_budget.tier,performance.minimum_tier)
		if previous==render_budget.tier:
			return
		apply_render_tier()
		print("ROS_ADAPTIVE_RENDER tier=",render_budget.tier," size=",view.size," fps=",snappedf(render_budget.last_fps,0.1))

func update_view(visible_now: bool) -> bool:
	if active == visible_now:
		return false
	active = visible_now
	performance.reset_window()
	render_budget.reset_samples()
	if not active and water_ripples[0].w > 0.0:
		water_ripples.fill(Vector4.ZERO)
		water_material.set_shader_parameter("impacts", water_ripples)
	set_process(active)
	mirror_stale = true
	if active:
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
		plant_count += batch.multimesh.instance_count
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
