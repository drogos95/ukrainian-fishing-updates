extends Node
# Static native river foundation. Source UV is authoritative for gameplay.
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
	var water_mat: StandardMaterial3D = material_for(Color("#4f737a"))
	water_mat.roughness = 0.28
	water_mat.metallic = 0.12
	mesh.surface_set_material(0,water_mat)
	river_mesh = MeshInstance3D.new()
	river_mesh.name = "OriginalCastWaterSurface"
	river_mesh.mesh = mesh
	world.add_child(river_mesh)

func build_terrain() -> void:
	var ground := MeshInstance3D.new()
	var ground_mesh := PlaneMesh.new()
	ground_mesh.size = Vector2(1400,1400)
	ground_mesh.material = material_for(Color("#53633b"))
	ground.mesh = ground_mesh
	ground.position = Vector3(0,-0.12,-350)
	world.add_child(ground)
	# Two continuous strips around the source river contour. First strip is
	# shallow gravel, second strip rises gently into grassy banks.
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
	for band in range(2):
		var inner: PackedVector3Array = rings[band]
		var outer: PackedVector3Array = rings[band+1]
		for i in range(outline.size()):
			var j: int = (i+1)%outline.size()
			var shade: Color = Color("#96876b").lerp(Color("#81795d"),0.5+0.5*sin(float(i)*2.4)) if band == 0 else Color("#617540").lerp(Color("#435b32"),0.5+0.5*sin(float(i)*1.9))
			var tri: Array[Vector3] = [inner[i],inner[j],outer[j],inner[i],outer[j],outer[i]]
			for p in tri:
				vertices.append(p)
				normals.append(Vector3.UP)
				colors.append(shade)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,material_for(Color.WHITE,true))
	banks_mesh = MeshInstance3D.new()
	banks_mesh.name = "ShoreTerrain"
	banks_mesh.mesh = mesh
	world.add_child(banks_mesh)

func update_view(visible_now: bool) -> bool:
	if active == visible_now:
		return false
	active = visible_now
	# Static foundation renders just once when entering the location.
	view.render_target_update_mode = SubViewport.UPDATE_ONCE if active else SubViewport.UPDATE_DISABLED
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
	return river_mesh.mesh.get_surface_count() == 1 and banks_mesh.mesh.get_surface_count() == 1
