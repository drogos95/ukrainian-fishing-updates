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
	if density<0.015:
		pause()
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
	if is_instance_valid(node) and node.visible:
		node.hide()
