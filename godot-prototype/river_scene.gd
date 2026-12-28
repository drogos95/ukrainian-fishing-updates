extends Node
# Native river foundation with animated water shading. Source UV is authoritative for gameplay.
# This is a constructed scene inspired by the original photograph, not a survey.
const FOV: float = 58.0
const EYE_HEIGHT: float = 3.4
const AdaptiveRenderBudget = preload("res://adaptive_render_budget.gd")
var render_budget: AdaptiveRenderBudget = AdaptiveRenderBudget.new()
var adaptive_render_enabled: bool = false
const SIDE_EXTENSION_UV: float = 2.5
var outline: PackedVector2Array = PackedVector2Array()
var water_points: PackedVector3Array = PackedVector3Array()
var water_triangles: PackedInt32Array = PackedInt32Array()
# Separate render footprint from the legacy cast mask until free-camera physics is ready.
var landscape_outline: PackedVector2Array = PackedVector2Array()
var landscape_water: PackedVector3Array = PackedVector3Array()
var landscape_triangles: PackedInt32Array = PackedInt32Array()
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
# Impacts are ordered newest first. Each carries world X/Z, normalised
# age and strength. The shader needs neither a clock epoch nor a history texture.
const RIPPLE_COUNT: int = 4
const RIPPLE_LIFETIME_S: float = 1.60
var water_ripples := PackedVector4Array()
var shore_material: ShaderMaterial
var river_environment: Environment
var river_sun: DirectionalLight3D
var shore_ring: PackedVector3Array
var outer_bank_ring: PackedVector3Array
var vegetation_batches: Array[MultiMeshInstance3D] = []
var crown_batch: MultiMesh
var base_crown: Mesh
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
const WALK_RADIUS_M: float = 12.0
const WALK_CLEARANCE_M: float = 0.32
var walk_yaw: float = 0.0
var walk_pitch: float = 0.0
var walk_water_polygon := PackedVector2Array()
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
	landscape_outline = expand_river_outline(outline)
	landscape_triangles = Geometry2D.triangulate_polygon(landscape_outline)
	if landscape_triangles.is_empty():
		return false
	for uv in landscape_outline:
		var p: Vector3 = uv_to_water(uv)
		if not p.is_finite():
			return false
		landscape_water.append(p)
		walk_water_polygon.append(Vector2(p.x,p.z))
	view = SubViewport.new()
	view.own_world_3d = true
	view.size = render_budget.render_size(source_aspect)
	# Keep desktop/headless reference captures deterministic. Android LAB only.
	adaptive_render_enabled = OS.has_feature("android") and DisplayServer.get_name() != "headless"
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
	return river_mesh != null and banks_mesh != null

# Extend the visible channel from the two side cross-sections. Never change
# the original fishing polygon; extended water can carry an existing line.
static func expand_river_outline(source: PackedVector2Array) -> PackedVector2Array:
	var result: PackedVector2Array = source.duplicate()
	for side in [-1, 1]:
		var edge_x: float = 1.0 if side > 0 else 0.0
		# A shallow overlap keeps the union connected even with rounded photo masks.
		var cut_x: float = edge_x - float(side) * 0.025
		var crossings: Array[float] = []
		for i in range(source.size()):
			var a: Vector2 = source[i]
			var b: Vector2 = source[(i + 1) % source.size()]
			if (a.x <= cut_x and b.x > cut_x) or (b.x <= cut_x and a.x > cut_x):
				crossings.append(lerpf(a.y, b.y, (cut_x - a.x) / (b.x - a.x)))
		crossings.sort()
		# Each pair is a separate water interval; do not fill dry gaps.
		for i in range(0, crossings.size() - 1, 2):
			var top: float = crossings[i] + 0.0001
			var bottom: float = crossings[i+1] - 0.0001
			if bottom <= top:
				continue
			var outer_x: float = edge_x + float(side) * SIDE_EXTENSION_UV
			var wing := PackedVector2Array([Vector2(cut_x, top), Vector2(outer_x, top), Vector2(outer_x, bottom), Vector2(cut_x, bottom)])
			var merged: Array[PackedVector2Array] = Geometry2D.merge_polygons(result, wing)
			if merged.size() == 1 and not Geometry2D.triangulate_polygon(merged[0]).is_empty():
				result = merged[0]
	return result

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

# Retrieval and fish runs may cross the sides of the old photograph.
# New casts still use is_original_water_world and the original schools.
func is_river_water(p: Vector3) -> bool:
	return p.is_finite() and Geometry2D.is_point_in_polygon(Vector2(p.x,p.z),walk_water_polygon)

func world_to_uv(p: Vector3) -> Vector2:
	var local: Vector3 = camera_basis.inverse()*(p-Vector3(0,EYE_HEIGHT,0))
	var scale: float = -local.z*tan(deg_to_rad(FOV*0.5))
	return Vector2(0.5+local.x/(2.0*scale*source_aspect),0.5-local.y/(2.0*scale))

# Read the actual rendered terrain triangles, including content-pack relief.
# The large ground plane is the fallback outside the constructed banks.
func ground_height_at(xz: Vector2) -> float:
	var height: float = -0.12
	if not is_instance_valid(banks_mesh) or banks_mesh.mesh==null:
		return height
	var vertices: PackedVector3Array = banks_mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for i in range(0,vertices.size(),3):
		var p: Vector3 = vertices[i]
		var q: Vector3 = vertices[i+1]
		var r: Vector3 = vertices[i+2]
		var a := Vector2(p.x,p.z)
		var u := Vector2(q.x-p.x,q.z-p.z)
		var v := Vector2(r.x-p.x,r.z-p.z)
		var d: Vector2 = xz-a
		var determinant: float = u.cross(v)
		if absf(determinant)<0.0000001:
			continue
		var s: float = d.cross(v)/determinant
		var t: float = u.cross(d)/determinant
		if s>=-0.00001 and t>=-0.00001 and s+t<=1.00001:
			height = maxf(height,p.y+s*(q.y-p.y)+t*(r.y-p.y))
	return height

func walk_position_allowed(xz: Vector2) -> bool:
	if not xz.is_finite() or xz.length()>WALK_RADIUS_M or walk_water_polygon.size()<3:
		return false
	if Geometry2D.is_point_in_polygon(xz,walk_water_polygon):
		return false
	for i in range(walk_water_polygon.size()):
		var a: Vector2 = walk_water_polygon[i]
		var b: Vector2 = walk_water_polygon[(i+1)%walk_water_polygon.size()]
		if xz.distance_to(Geometry2D.get_closest_point_to_segment(xz,a,b))<WALK_CLEARANCE_M:
			return false
	return true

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
		update_follow_camera()
		follow_camera.make_current()
	else:
		third_person = false
		camera.make_current()
	return true

func update_follow_camera() -> void:
	if not third_person:
		return
	# Orbit about the player, with open water on the right of the portrait view.
	var tilt: float = clampf(walk_pitch*0.6,-0.56,-0.085)
	var basis := Basis(Vector3.UP,walk_yaw+0.14)*Basis(Vector3.RIGHT,tilt)
	var pivot: Vector3 = camera.position+Vector3.DOWN*0.34+basis.x*0.48
	follow_camera.transform = Transform3D(basis,pivot+basis.z*4.55)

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

# Convert the current camera's screen ray to the original gameplay water
# coordinates. The legacy water outline and save coordinates stay fixed.
func screen_water_uv(screen_uv: Vector2) -> Vector2:
	if not is_instance_valid(camera) or not screen_uv.is_finite():
		return Vector2(INF,INF)
	var pixel: Vector2 = screen_uv*Vector2(view.size)
	var active_camera: Camera3D = follow_camera if third_person else camera
	var origin: Vector3 = active_camera.project_ray_origin(pixel)
	var ray: Vector3 = active_camera.project_ray_normal(pixel)
	if ray.y>=-0.00001:
		return Vector2(INF,INF)
	var distance: float = -origin.y/ray.y
	if distance<=0.0:
		return Vector2(INF,INF)
	var point: Vector3 = origin+ray*distance
	var uv: Vector2 = world_to_uv(point)
	if not uv.is_finite() or not is_original_water_world(point):
		return Vector2(INF,INF)
	return uv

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
		ok = ok and not walk_position_allowed(Vector2(WALK_RADIUS_M+1.0,0.0))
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
	sky_mat.sky_top_color = Color("#829eb3")
	sky_mat.sky_horizon_color = Color("#d9d9be")
	sky_mat.ground_bottom_color = Color("#344b2c")
	sky_mat.ground_horizon_color = Color("#b9bf9a")
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#dce6e4")
	env.ambient_light_energy = 0.7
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
	if water_ripples[0].w <= 0.0:
		set_process(active and adaptive_render_enabled)

func build_water() -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	for id in landscape_triangles:
		vertices.append(landscape_water[id])
		normals.append(Vector3.UP)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	# Surface appearance only: keep both render and cast planes exactly at y=0.
	# No screen/depth sampling, reflection buffers or extra geometry on mobile.
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode cull_disabled;
uniform vec2 flow_direction = vec2(0.8, -0.6);
uniform float flow_speed = 0.65;
uniform vec4 deep_color : source_color = vec4(0.19, 0.34, 0.36, 1.0);
uniform vec4 sky_tint : source_color = vec4(0.56, 0.68, 0.72, 1.0);
uniform vec4 impacts[%d];
varying vec2 water_xz;
void vertex() {
	water_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}
void fragment() {
	vec2 p = water_xz;
	vec2 d = normalize(flow_direction);
	vec2 cross_flow = vec2(-d.y, d.x);
	float a = dot(p, d) * 3.6 - TIME * flow_speed * 3.6;
	float b = dot(p, normalize(d + cross_flow * 0.72)) * 6.4 - TIME * flow_speed * 2.5;
	float c = dot(p, cross_flow) * 9.0 + TIME * 0.7;
	vec2 slope = d * cos(a) * 0.075
		+ normalize(d + cross_flow * 0.72) * cos(b) * 0.045
		+ cross_flow * cos(c) * 0.018;
	// Each disturbance sends out a leading crest with smaller trailing waves.
	// Reject distant fragments before the square root and oscillation.
	float glint = 0.0;
	vec2 dx = dFdx(p);
	vec2 dy = dFdy(p);
	for (int i = 0; i < impacts.length(); i++) {
		vec4 wave = impacts[i];
		if (wave.w <= 0.0) { break; }
		vec2 offset = p - wave.xy;
		float r2 = dot(offset, offset);
		float front = 0.07 + 1.28 * wave.z;
		float edge = front + 0.18;
		if (r2 < edge * edge) {
			float r = sqrt(max(r2, 0.0001));
			float x = r - front;
			vec2 radial = offset / r;
			// Fade under-sampled crests at grazing angles.
			float footprint = max(abs(dot(radial, dx)), abs(dot(radial, dy)));
			float envelope = smoothstep(-0.52, -0.03, x) * (1.0 - smoothstep(0.0, 0.18, x));
			float amplitude = wave.w * envelope * (1.0 - smoothstep(0.0, 1.0, wave.z));
			float gradient = sin(x * 24.0) * amplitude * (1.0 - smoothstep(0.08, 0.24, footprint));
			slope += radial * (0.23 * gradient);
			glint += max(gradient, 0.0);
		}
	}
	vec3 world_n = normalize(vec3(-slope.x, 1.0, -slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float ripple = 0.5 + 0.5 * sin(a + sin(b) * 0.6);
	ALBEDO = mix(deep_color.rgb * (0.92 + 0.16 * ripple), sky_tint.rgb, fresnel * 0.72);
	ALBEDO = mix(ALBEDO, sky_tint.rgb, 0.12 * min(glint, 1.0));
	ROUGHNESS = 0.30 + 0.09 * ripple;
	METALLIC = 0.05;
	SPECULAR = 0.5;
}
""" % RIPPLE_COUNT
	water_material = ShaderMaterial.new()
	water_material.shader = shader
	water_ripples.resize(RIPPLE_COUNT)
	water_ripples.fill(Vector4.ZERO)
	water_material.set_shader_parameter("impacts", water_ripples)
	# Explicit material value is available even in headless tests where shader defaults are not reflected.
	water_material.set_shader_parameter("flow_speed", 0.65)
	water_material.set_shader_parameter("deep_color",Color(0.19,0.34,0.36,1.0))
	water_material.set_shader_parameter("sky_tint",Color(0.56,0.68,0.72,1.0))
	mesh.surface_set_material(0,water_material)
	river_mesh = MeshInstance3D.new()
	river_mesh.name = "ExtendedRiverSurface"
	river_mesh.mesh = mesh
	world.add_child(river_mesh)

# Lightweight, deterministic terrain detail; the water contour remains immutable.
static func bank_height_offset(point: Vector3, across: float) -> float:
	var envelope: float = sin(clampf(across, 0.0, 1.0) * PI)
	return envelope * (0.10 + 0.055 * sin(point.x * 0.53 + point.z * 0.29) + 0.035 * cos(point.z * 0.71 - point.x * 0.38))

func terrain_material(base: Color, use_vertex_color: bool) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode cull_disabled;
uniform vec4 terrain_tint : source_color = vec4(1.0);
uniform bool use_vertex_color = false;
uniform bool use_shore_detail = false;
uniform sampler2D shore_detail : source_color, filter_linear, repeat_enable;
varying vec3 terrain_world;
void vertex() {
	terrain_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float terrain_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), u.x),
		mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), u.x), u.y);
}
void fragment() {
	vec2 p = terrain_world.xz;
	float broad = terrain_noise(p * 0.48);
	float grain = terrain_noise(p * 7.0);
	float detail_fade = 1.0 - smoothstep(12.0, 65.0, length(VERTEX));
	vec3 base = use_vertex_color ? COLOR.rgb : terrain_tint.rgb;
	ALBEDO = base * (0.76 + broad * 0.44 + (grain - 0.5) * 0.28 * detail_fade);
	if (use_shore_detail) {
		vec3 detail = texture(shore_detail, p * 0.65).rgb;
		ALBEDO *= mix(vec3(1.0), 0.65 + detail * 0.7, detail_fade * 0.8);
	}
	ROUGHNESS = 0.94;
	SPECULAR = 0.12;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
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
	ground.position = Vector3(0,-0.12,-350)
	world.add_child(ground)
	# Keep the original shoreline and outer footprint, add intermediate grassy relief.
	var center := Vector2.ZERO
	for uv in outline:
		center += uv
	center /= float(outline.size())
	var rings: Array[PackedVector3Array] = []
	rings.append(landscape_water)
	for band in range(2):
		var ring := PackedVector3Array()
		for i in range(landscape_outline.size()):
			var uv: Vector2 = landscape_outline[i]
			var outward: Vector2 = (uv-center).normalized()
			var radius: float = 0.018 if band == 0 else 0.19
			var outer_uv: Vector2 = uv+outward*radius
			outer_uv.y = maxf(horizon+0.024,outer_uv.y)
			var p: Vector3 = uv_to_water(outer_uv)
			p.y = 0.06 if band == 0 else 0.36+0.12*sin(float(i)*2.17)
			ring.append(p)
		rings.append(ring)
	var shore: PackedVector3Array = rings[1]
	var outer_bank: PackedVector3Array = rings[2]
	shore_ring = shore.duplicate()
	outer_bank_ring = outer_bank.duplicate()
	shore_material = terrain_material(Color.WHITE,true)
	banks_mesh = MeshInstance3D.new()
	banks_mesh.name = "ShoreTerrain"
	banks_mesh.mesh = create_bank_mesh(1.0)
	world.add_child(banks_mesh)

# Rebuild only the intermediate relief. Keep the shoreline, outer ring,
# vegetation roots and original water/cast geometry unchanged.
func create_bank_mesh(relief: float) -> ArrayMesh:
	if not is_finite(relief) or relief < 0.0 or relief > 2.0 or shore_material == null or shore_ring.size() != landscape_outline.size() or outer_bank_ring.size() != landscape_outline.size() or landscape_water.size() != landscape_outline.size() or landscape_outline.size() < 3:
		return null
	# Reuse only the current mesh for the same relief. No growing mesh cache.
	var current: ArrayMesh = banks_mesh.mesh as ArrayMesh if is_instance_valid(banks_mesh) else null
	if current != null and current.get_meta("bank_relief",-1.0) == relief and current.surface_get_material(0) == shore_material:
		return current
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var normals := PackedVector3Array()
	var middle := PackedVector3Array()
	for i in range(landscape_outline.size()):
		var p: Vector3 = shore_ring[i].lerp(outer_bank_ring[i], 0.5)
		p.y += bank_height_offset(p, 0.5) * relief
		middle.append(p)
	var rings: Array[PackedVector3Array] = [landscape_water,shore_ring,middle,outer_bank_ring]
	for band in range(3):
		var inner: PackedVector3Array = rings[band]
		var outer: PackedVector3Array = rings[band+1]
		for i in range(landscape_outline.size()):
			var j: int = (i+1)%landscape_outline.size()
			var inner_color: Color = Color("#96876b") if band == 0 else Color("#617540")
			var outer_color: Color = Color("#81795d") if band == 0 else Color("#435b32")
			var tri: Array[Vector3] = [inner[i],inner[j],outer[j],inner[i],outer[j],outer[i]]
			var tints: Array[Color] = [inner_color,inner_color,outer_color,inner_color,outer_color,outer_color]
			for face in range(2):
				var k: int = face * 3
				var normal: Vector3 = (tri[k+1]-tri[k]).cross(tri[k+2]-tri[k]).normalized()
				if normal.y < 0.0:
					normal = -normal
				if normal.length_squared() < 0.001:
					normal = Vector3.UP
				for v in range(3):
					vertices.append(tri[k+v])
					normals.append(normal)
					colors.append(tints[k+v])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,shore_material)
	mesh.set_meta("bank_relief",relief)
	return mesh

# A small number of instanced meshes, not one node per plant.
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
	instance.multimesh = batch
	instance.material_override = mat
	world.add_child(instance)
	vegetation_batches.append(instance)
	if label == "TreeAndShrubCrowns":
		crown_batch = batch
		base_crown = mesh

func plant_transform(center: Vector3, dimensions: Vector3, yaw: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(dimensions), center)

func is_dry_root(p: Vector3) -> bool:
	var flat := Vector3(p.x, 0.0, p.z)
	var uv: Vector2 = world_to_uv(flat)
	return uv.is_finite() and not Geometry2D.is_point_in_polygon(uv, landscape_outline)

# Architectural silhouettes inspired by the original Ros photograph.
# Screen composition is converted to real world coordinates at a fixed dry depth.
func landmark_point(uv: Vector2, z: float) -> Vector3:
	var half_fov: float = tan(deg_to_rad(FOV * 0.5))
	var ray: Vector3 = camera_basis * Vector3((2.0 * uv.x - 1.0) * source_aspect * half_fov, (1.0 - 2.0 * uv.y) * half_fov, -1.0)
	return Vector3(0.0, EYE_HEIGHT, 0.0) + ray * (z / ray.z)

func landmark_part(parent: Node3D, mesh: Mesh, center: Vector3, dimensions: Vector3, mat: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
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
	var trim: StandardMaterial3D = material_for(Color("#b8b4a3"))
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
	var rng := RandomNumberGenerator.new()
	rng.seed = 172047
	var trunks: Array[Transform3D] = []
	var trunk_colors: Array[Color] = []
	var crowns: Array[Transform3D] = []
	var crown_colors: Array[Color] = []
	var reeds: Array[Transform3D] = []
	var reed_colors: Array[Color] = []
	var far_z: float = 0.0
	for p in water_points:
		far_z = minf(far_z, p.z)
	# Forest behind the far bank. Keep the original cast surface unobstructed.
	for row in range(2):
		var z: float = far_z - 3.0 - float(row) * 5.0
		var half_width: float = maxf(10.0, absf(z) * source_aspect * 0.75)
		for i in range(-9, 27):
			var x: float = lerpf(-half_width, half_width, float(i) / 17.0) + rng.randf_range(-0.7, 0.7)
			var root := Vector3(x, -0.12, z - rng.randf_range(0.0, 1.7))
			if not is_dry_root(root):
				continue
			vegetation_roots.append(root)
			var h: float = rng.randf_range(3.8, 7.6)
			# Keep openings in the canopy where the two landmarks rise above it.
			var projected_x: float = world_to_uv(root + Vector3.UP * h * 0.7).x
			if absf(projected_x - 0.29) < 0.15 or absf(projected_x - 0.61) < 0.08:
				var canopy_limit: float = landmark_point(Vector2(0.5, 0.14), root.z).y - root.y
				h = minf(h, maxf(2.0, canopy_limit * 0.96))
			var w: float = rng.randf_range(1.15, 1.9)
			trunks.append(plant_transform(root + Vector3.UP * h * 0.37, Vector3(h * 0.055, h * 0.74, h * 0.055)))
			trunk_colors.append(Color("#5d4832").lerp(Color("#85684a"), rng.randf()))
			for lobe in range(3):
				var angle: float = float(lobe) * TAU / 3.0 + rng.randf_range(-0.3, 0.3)
				var center: Vector3 = root + Vector3(cos(angle) * w * 0.38, h * (0.68 + 0.08 * float(lobe)), sin(angle) * w * 0.38)
				crowns.append(plant_transform(center, Vector3(w * 1.5, h * 0.53, w * 1.5)))
				crown_colors.append(Color("#304b24").lerp(Color("#82914b"), rng.randf()))
	# Plants are attached to the existing bank strips; skip points inside water.
	for i in range(shore_ring.size()):
		var j: int = (i + 1) % shore_ring.size()
		var edge_length: float = shore_ring[i].distance_to(shore_ring[j])
		var count: int = clampi(ceili(edge_length * 1.4), 1, 12)
		for k in range(count):
			var t: float = (float(k) + 0.5) / float(count)
			var edge: Vector3 = shore_ring[i].lerp(shore_ring[j], t)
			var outer: Vector3 = outer_bank_ring[i].lerp(outer_bank_ring[j], t)
			var root: Vector3 = edge.lerp(outer, 0.14)
			if root.z > -4.0 or not is_dry_root(root):
				continue
			if reeds.size() < 240:
				vegetation_roots.append(root)
				# Four varied stems per clump, using the existing single instanced batch.
				# Short green grass fills the base; taller reeds fan away from it.
				for blade in range(4):
					var height: float = rng.randf_range(0.22, 0.48) if blade == 0 else rng.randf_range(0.55, 1.25)
					var shift := Vector3(rng.randf_range(-0.12, 0.12), 0.0, rng.randf_range(-0.12, 0.12))
					var stem_root: Vector3 = root + shift
					if not is_dry_root(stem_root):
						stem_root = root
					var yaw: float = rng.randf_range(0.0, TAU)
					var lean: float = 0.10 + 0.09 * float(blade)
					var orientation: Basis = Basis(Vector3.UP,yaw) * Basis(Vector3.FORWARD,lean)
					var width: float = 0.075 if blade == 0 else 0.045
					var shape: Basis = orientation * Basis.from_scale(Vector3(width,height,width*0.55))
					reeds.append(Transform3D(shape,stem_root + orientation.y * height * 0.5))
					var tint: float = rng.randf()
					reed_colors.append(Color("#3d632d").lerp(Color("#829747"),tint) if blade == 0 else Color("#597535").lerp(Color("#adab61"),tint))
			if k % 3 == 0 and crowns.size() < 150:
				var shrub: Vector3 = edge.lerp(outer, 0.65)
				if not is_dry_root(shrub):
					continue
				vegetation_roots.append(shrub)
				var radius: float = rng.randf_range(0.55, 1.15)
				crowns.append(plant_transform(shrub + Vector3.UP * radius * 0.42, Vector3(radius * 1.6, radius, radius * 1.4)))
				crown_colors.append(Color("#3e582b").lerp(Color("#778b42"), rng.randf()))
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.32
	trunk_mesh.bottom_radius = 0.5
	trunk_mesh.height = 1.0
	trunk_mesh.radial_segments = 6
	trunk_mesh.rings = 0
	var crown_mesh := SphereMesh.new()
	crown_mesh.radius = 0.5
	crown_mesh.height = 1.0
	crown_mesh.radial_segments = 10
	crown_mesh.rings = 5
	var reed_mesh := CylinderMesh.new()
	reed_mesh.top_radius = 0.05
	reed_mesh.bottom_radius = 0.5
	reed_mesh.height = 1.0
	reed_mesh.radial_segments = 4
	reed_mesh.rings = 0
	plant_batch("TreeTrunks", trunk_mesh, trunks, trunk_colors)
	plant_batch("TreeAndShrubCrowns", crown_mesh, crowns, crown_colors)
	plant_batch("ShoreReeds", reed_mesh, reeds, reed_colors)

func _process(delta: float) -> void:
	if not active or not is_instance_valid(view):
		return
	if water_ripples[0].w > 0.0:
		advance_water_ripples(delta)
	if not adaptive_render_enabled:
		return
	# Respect explicit frame caps below the 60 FPS budget.
	if Engine.max_fps > 0 and Engine.max_fps < 58:
		render_budget.reset_samples()
		return
	if render_budget.sample(delta):
		view.size = render_budget.render_size(source_aspect)
		print("ROS_ADAPTIVE_RENDER tier=",render_budget.tier," size=",view.size," fps=",snappedf(render_budget.last_fps,0.1))

func update_view(visible_now: bool) -> bool:
	if active == visible_now:
		return false
	active = visible_now
	render_budget.reset_samples()
	if not active and water_ripples[0].w > 0.0:
		water_ripples.fill(Vector4.ZERO)
		water_material.set_shader_parameter("impacts", water_ripples)
	set_process(active and adaptive_render_enabled)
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
	# Verify the same extension on a controlled shoreline and the real mesh.
	var test_channel := PackedVector2Array([Vector2(0.0,0.35), Vector2(1.0,0.35), Vector2(1.0,0.8), Vector2(0.0,0.8)])
	var expanded: PackedVector2Array = expand_river_outline(test_channel)
	for probe: Vector2 in [Vector2(-1.0,0.5), Vector2(0.5,0.5), Vector2(2.0,0.5)]:
		if not Geometry2D.is_point_in_polygon(probe, expanded):
			return false
	if Geometry2D.is_point_in_polygon(Vector2(-1.0,0.2), expanded) or test_channel.size() != 4:
		return false
	if landscape_water.size() != landscape_outline.size() or landscape_triangles.is_empty() or shore_ring.size() != landscape_outline.size():
		return false
	for p in landscape_water:
		if not p.is_finite() or not is_zero_approx(p.y):
			return false
	if river_mesh.mesh.get_surface_count() != 1 or banks_mesh.mesh.get_surface_count() != 1:
		return false
	# Relief must never move the original shore or the outer edge.
	var sample: Vector3 = Vector3(2.5, 0.0, -8.0)
	if not is_zero_approx(bank_height_offset(sample, 0.0)) or not is_zero_approx(bank_height_offset(sample, 1.0)):
		return false
	if bank_height_offset(sample, 0.5) <= 0.0 or bank_height_offset(sample, 0.5) > 0.2:
		return false
	var bank_mat := banks_mesh.mesh.surface_get_material(0) as ShaderMaterial
	if bank_mat == null or bank_mat.shader == null:
		return false
	if water_material == null or water_material.shader == null or river_mesh.mesh.surface_get_material(0) != water_material:
		return false
	var configured_speed: Variant = water_material.get_shader_parameter("flow_speed")
	if not configured_speed is float or not is_equal_approx(configured_speed, 0.65):
		return false
	if vegetation_batches.size() < 2 or vegetation_batches.size() > 3 or vegetation_roots.is_empty():
		return false
	var plant_count: int = 0
	for batch in vegetation_batches:
		if batch.multimesh == null or not batch.multimesh.use_colors:
			return false
		plant_count += batch.multimesh.instance_count
	if plant_count < 12 or plant_count > 528:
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
	var stopped: bool = view.render_target_update_mode == SubViewport.UPDATE_DISABLED
	waves_ok = waves_ok and water_ripples[0] == Vector4.ZERO
	update_view(was_active)
	return running and stopped and waves_ok
