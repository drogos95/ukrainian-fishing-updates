extends RefCounted
# The thin layer just above the river is distinct from distant aerial haze.
# Each bank of vapour stays tied to a station along the winding channel.
const COUNT := 84
const VAPOUR := """shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, fog_disabled;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float density = 0.0;
uniform vec3 tint : source_color;
uniform vec3 sun;
uniform vec3 scatter : source_color;
varying vec3 lit_tint;
varying float amount;
varying vec2 wisp;
void vertex(){
	vec3 centre = MODEL_MATRIX[3].xyz;
	float phase = INSTANCE_CUSTOM.x*6.28318;
	// The same patch is seen in the reflected and the direct view.
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x,0.0,INV_VIEW_MATRIX[0].z));
	float direction = dot(right,vec3(0.73,0.0,0.67))<0.0 ? -1.0 : 1.0;
	vec3 span = right*direction*VERTEX.x*(6.2+10.1*INSTANCE_CUSTOM.y);
	float height = (0.5+VERTEX.y)*(0.52+1.13*INSTANCE_CUSTOM.z);
	float roll = sin(phase+TIME*0.26);
	VERTEX = span + vec3(0.81*roll,height*(0.93+0.085*roll),-0.38*roll);
	vec3 sight = centre-CAMERA_POSITION_WORLD;
	float range_m = length(sight);
	// Evaluate the forward scattering lobe once per vertex. The mirror
	// camera has its own sightline, but sees the same drifting patches.
	float cosine = max(0.0,dot(sight/max(0.1,range_m),sun));
	float phase_lobe = cosine*cosine;
	lit_tint = mix(tint,scatter,phase_lobe*phase_lobe*0.68);
	amount = density*smoothstep(4.0,11.0,range_m)*(1.0-smoothstep(34.0,72.0,range_m));
	amount *= (0.11+0.19*INSTANCE_CUSTOM.w)*(0.82+0.36*phase_lobe);
	wisp = (centre.xz+VERTEX.xz)*vec2(0.060,0.083)+vec2(-TIME*0.0067,height*0.18);
}
void fragment(){
	float n = texture(grain,wisp).r;
	float v = 1.0-UV.y;
	float haze = smoothstep(0.22,0.71,n+0.18*(1.0-v));
	float edges = smoothstep(0.0,0.10,v)*(1.0-smoothstep(0.06,0.94,v+0.38*(0.5-n)));
	float mask = 1.0-smoothstep(0.06,0.49,abs(UV.x-0.5));
	ALBEDO = lit_tint;
	ALPHA = amount*haze*edges*mask;
}
"""

var node: MultiMeshInstance3D
var material: ShaderMaterial

func _build(scene) -> void:
	material = ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = VAPOUR
	material.render_priority = 1
	material.set_shader_parameter("grain",scene.reaches.grain())
	var quad := QuadMesh.new()
	quad.material = material
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = quad
	batch.instance_count = COUNT
	var rng := RandomNumberGenerator.new()
	rng.seed = 410263
	for i in range(COUNT):
		# Interleave the length of the river rather than the bands so
		# reduced budgets still cover both ends of the walkable reach.
		var x := (float((i*31)%COUNT)/COUNT-0.5)*210.0+rng.randf_range(-1.1,1.1)
		var z: float = scene.terrain.streamline(x,rng.randf_range(0.22,0.79))
		batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(x,0.012,z)))
		batch.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
	node = MultiMeshInstance3D.new()
	node.name = "RosSurfaceMist"
	node.layers = scene.MIRROR_LAYER
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.multimesh = batch
	node.extra_cull_margin = 10.0
	scene.world.add_child(node)

func set_density(scene, density: float, economy: bool) -> void:
	_sync_shafts(scene,economy)
	if density<0.015:
		if is_instance_valid(node) and node.visible:
			node.hide()
		return
	if not is_instance_valid(node):
		_build(scene)
	var count := 48 if economy else COUNT
	if node.multimesh.visible_instance_count!=count:
		node.multimesh.visible_instance_count = count
	var fog: Color = scene.river_environment.fog_light_color
	var light: DirectionalLight3D = scene.river_sun
	material.set_shader_parameter("tint",fog.lerp(scene.river_environment.ambient_light_color,0.17))
	material.set_shader_parameter("sun",light.basis.z.normalized())
	material.set_shader_parameter("scatter",light.light_color.lerp(Color.WHITE,0.28)*minf(1.0,light.light_energy*1.5))
	material.set_shader_parameter("density",density*(1.30 if economy else 1.0))
	node.show()

func pause() -> void:
	if is_instance_valid(shafts) and shafts.visible:
		shafts.hide()
	if is_instance_valid(node) and node.visible:
		node.hide()

# Keep the outer crown closest to the water at each station on each bank.
# This hook runs on the generator data before the MultiMesh goes to the GPU.
var _canopy := PackedVector4Array()

func capture(poses: Array[Transform3D]) -> void:
	var front := {}
	for pose in poses:
		var p := pose.origin
		var height := pose.basis.y.length()
		if absf(p.x)>68.0 or height<0.78 or p.y<1.8:
			continue
		var key := Vector2i(roundi(p.x/4.5),1 if p.z> -16.0 else -1)
		if front.has(key) and (front[key].z-p.z)*key.y<=0.0:
			continue
		front[key] = Vector4(p.x,p.y,p.z,pose.basis.x.length())
	_canopy.clear()
	for head in front.values():
		_canopy.append(head)

# One depth-tested draw for sunlight leaking through holes in the outer
# boughs. The beam axis is fixed in world space. Only the narrow section
# turns toward the eye. Neither a copy of the screen nor a depth prepass
# is needed. The main camera sees the shafts, the mirror and dive do not.
const SHAFT := """shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled;
uniform vec3 sun;
uniform vec3 light_tint : source_color;
uniform float scattering;
varying float amount;
varying float split_at;
void vertex(){
	vec3 source = MODEL_MATRIX[3].xyz;
	vec3 d = source-CAMERA_POSITION_WORLD;
	float distance_m = length(d);
	vec3 sight = d/max(0.1,distance_m);
	float facing = clamp(dot(sun,sight),0.0,1.0);
	vec3 cross_ray = cross(sun,sight);
	float width2 = dot(cross_ray,cross_ray);
	vec3 right = cross_ray*inversesqrt(max(0.0001,width2));
	float phase = INSTANCE_CUSTOM.x*6.283185;
	float t = 0.5-VERTEX.y;
	float length_m = min(4.9+2.8*INSTANCE_CUSTOM.z,(source.y-0.08)/max(0.04,sun.y));
	float flutter = sin(phase+TIME*0.92+0.4*sin(TIME*0.47));
	float width = (0.69+INSTANCE_CUSTOM.y*0.86)*(0.68+0.65*t);
	VERTEX = -sun*(length_m*t)+right*width*(VERTEX.x+0.023*flutter);
	split_at = 0.62+0.17*INSTANCE_CUSTOM.w;
	amount = smoothstep(2.5,9.0,distance_m)*(1.0-smoothstep(26.0,55.0,distance_m));
	amount *= smoothstep(0.001,0.028,width2)*(0.08+0.92*facing*facing);
	amount *= (0.88+0.12*flutter)*(0.66+0.34*INSTANCE_CUSTOM.z)*scattering;
	// Collapse all four vertices of a far or nearly axial shaft.
	if (amount<0.0003) {
		VERTEX = vec3(0.0);
	}
}
void fragment(){
	// Broad glow and the thinner band after the intervening branch.
	float lobe = 1.0-smoothstep(0.01,0.29,abs(UV.x-0.30));
	float streak = 1.0-smoothstep(0.0,0.108,abs(UV.x-split_at));
	float tail = smoothstep(0.02,0.21,UV.y)*(1.0-smoothstep(0.24,1.0,UV.y));
	ALBEDO = light_tint;
	ALPHA = amount*tail*(lobe+0.57*streak);
}
"""
var shafts: MultiMeshInstance3D

func prepare(scene) -> void:
	if _canopy.is_empty() or is_instance_valid(shafts):
		return
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = SHAFT
	mat.render_priority = 1
	var quad := QuadMesh.new()
	quad.material = mat
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = quad
	batch.instance_count = _canopy.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 410266
	for i in range(_canopy.size()):
		var h := _canopy[i]
		var angle := rng.randf_range(0.42,2.72)
		var edge := Vector3(cos(angle),0.03,sin(angle)*(1.0 if h.z< -16.0 else -1.0))
		var gap := Vector3(h.x,h.y,h.z)+edge*(h.w*0.53)
		batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,gap))
		batch.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
	shafts = MultiMeshInstance3D.new()
	shafts.name = "RosCanopyLight"
	shafts.layers = scene.DRY_DETAIL
	shafts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shafts.multimesh = batch
	shafts.extra_cull_margin = 8.8
	shafts.hide()
	scene.world.add_child(shafts)

func _sync_shafts(scene, economy: bool) -> void:
	var light: DirectionalLight3D = scene.river_sun
	var weather = scene.weather
	var clear: float = (1.0-weather._rain)*(1.0-weather.night)
	var air: float = scene.river_environment.fog_density if scene.river_environment.fog_enabled else 0.0
	var strength := minf(1.0,light.light_energy)*clear*(1.0-smoothstep(0.009,0.023,air))
	strength *= lerpf(0.076,0.21,smoothstep(0.002,0.007,air))
	if economy or strength<0.016 or _canopy.is_empty() or light.basis.z.y<=0.01:
		if is_instance_valid(shafts) and shafts.visible:
			shafts.hide()
		return
	var mat: ShaderMaterial = shafts.multimesh.mesh.material
	mat.set_shader_parameter("sun",light.basis.z.normalized())
	mat.set_shader_parameter("light_tint",light.light_color.lerp(Color.WHITE,0.12))
	mat.set_shader_parameter("scattering",strength)
	shafts.show()

func aim(direction: Vector3) -> void:
	if is_instance_valid(shafts) and shafts.visible:
		shafts.multimesh.mesh.material.set_shader_parameter("sun",direction)
	if is_instance_valid(node) and node.visible:
		material.set_shader_parameter("sun",direction)
