extends Node
# Native river foundation with animated water shading. Source UV is authoritative for gameplay.
# This is a constructed scene inspired by the original photograph, not a survey.
const FOV: float = 58.0
const EYE_HEIGHT: float = 3.4
const MAX_RENDER_HEIGHT: int = 720
var outline: PackedVector2Array = PackedVector2Array()
var water_points: PackedVector3Array = PackedVector3Array()
var water_triangles: PackedInt32Array = PackedInt32Array()
var source_aspect: float = 0.5625
var horizon: float = 0.17
var pitch: float = 0.0
var camera_basis: Basis = Basis.IDENTITY
var view: SubViewport
var world: Node3D
var camera: Camera3D
var river_mesh: MeshInstance3D
var banks_mesh: MeshInstance3D
var active: bool = false
var water_material: ShaderMaterial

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
	view = SubViewport.new()
	view.own_world_3d = true
	view.size = Vector2i(maxi(1,roundi(MAX_RENDER_HEIGHT*source_aspect)),MAX_RENDER_HEIGHT)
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
	return river_mesh != null and banks_mesh != null

# Ray-plane intersection matches the perspective camera. Existing normalized
# casts, fish schools and saves therefore keep their exact positions.
func uv_to_water(uv: Vector2) -> Vector3:
	var half_fov: float = tan(deg_to_rad(FOV*0.5))
	var ray: Vector3 = camera_basis*Vector3((2.0*uv.x-1.0)*source_aspect*half_fov,(1.0-2.0*uv.y)*half_fov,-1.0)
	if ray.y >= -0.00001:
		return Vector3(INF,INF,INF)
	return Vector3(0,EYE_HEIGHT,0)+ray*(-EYE_HEIGHT/ray.y)

func world_to_uv(p: Vector3) -> Vector2:
	var local: Vector3 = camera_basis.inverse()*(p-Vector3(0,EYE_HEIGHT,0))
	var scale: float = -local.z*tan(deg_to_rad(FOV*0.5))
	return Vector2(0.5+local.x/(2.0*scale*source_aspect),0.5-local.y/(2.0*scale))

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

func material_for(color: Color,use_vertex_color: bool = false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.vertex_color_use_as_albedo = use_vertex_color
	mat.roughness = 0.92
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

func build_water() -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	for id in water_triangles:
		vertices.append(water_points[id])
		normals.append(Vector3.UP)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	# Surface appearance only: keep the triangulated cast plane exactly at y=0.
	# No screen/depth sampling, reflection buffers or extra geometry on mobile.
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode cull_disabled;
uniform vec2 flow_direction = vec2(0.8, -0.6);
uniform float flow_speed = 0.65;
uniform vec4 deep_color : source_color = vec4(0.19, 0.34, 0.36, 1.0);
uniform vec4 sky_tint : source_color = vec4(0.56, 0.68, 0.72, 1.0);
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
	vec3 world_n = normalize(vec3(-slope.x, 1.0, -slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float ripple = 0.5 + 0.5 * sin(a + sin(b) * 0.6);
	ALBEDO = mix(deep_color.rgb * (0.92 + 0.16 * ripple), sky_tint.rgb, fresnel * 0.72);
	ROUGHNESS = 0.30 + 0.09 * ripple;
	METALLIC = 0.05;
	SPECULAR = 0.5;
}
"""
	water_material = ShaderMaterial.new()
	water_material.shader = shader
	# Explicit material value is available even in headless tests where shader defaults are not reflected.
	water_material.set_shader_parameter("flow_speed", 0.65)
	mesh.surface_set_material(0,water_material)
	river_mesh = MeshInstance3D.new()
	river_mesh.name = "OriginalCastWaterSurface"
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
	ROUGHNESS = 0.94;
	SPECULAR = 0.12;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("terrain_tint", base)
	mat.set_shader_parameter("use_vertex_color", use_vertex_color)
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
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var normals := PackedVector3Array()
	var rings: Array[PackedVector3Array] = []
	rings.append(water_points)
	for band in range(2):
		var ring := PackedVector3Array()
		for i in range(outline.size()):
			var uv: Vector2 = outline[i]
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
	var middle := PackedVector3Array()
	for i in range(outline.size()):
		var p: Vector3 = shore[i].lerp(outer_bank[i], 0.5)
		p.y += bank_height_offset(p, 0.5)
		middle.append(p)
	rings.insert(2, middle)
	for band in range(3):
		var inner: PackedVector3Array = rings[band]
		var outer: PackedVector3Array = rings[band+1]
		for i in range(outline.size()):
			var j: int = (i+1)%outline.size()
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
	mesh.surface_set_material(0,terrain_material(Color.WHITE,true))
	banks_mesh = MeshInstance3D.new()
	banks_mesh.name = "ShoreTerrain"
	banks_mesh.mesh = mesh
	world.add_child(banks_mesh)

func update_view(visible_now: bool) -> bool:
	if active == visible_now:
		return false
	active = visible_now
	# Animate only the visible experimental river, never while in menus.
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	return true

func texture() -> Texture2D:
	return view.get_texture()

func verify_geometry() -> bool:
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
	var was_active: bool = active
	update_view(true)
	var running: bool = view.render_target_update_mode == SubViewport.UPDATE_ALWAYS
	update_view(false)
	var stopped: bool = view.render_target_update_mode == SubViewport.UPDATE_DISABLED
	update_view(was_active)
	return running and stopped
