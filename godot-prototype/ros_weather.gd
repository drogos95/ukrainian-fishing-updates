extends RefCounted
# The signed pack may update the Day atmosphere after
# scene construction, so capture it when the first override is requested.
const LABELS := ["День","Світанок","Захід сонця","Ніч","Дощ","Туман","Авто"]
const AUTO := 6
const CYCLE := [0,4,2,3,1,5]
const STAGE_S := 40.0
# Gameplay water temperatures for the summer reach, not sensor readings.
const WATER_C := [22.5,18.0,21.5,18.8,19.7,18.3]
const BANK_MIST := [0.0,1.0,0.0,0.13,0.0,0.91]
const NIGHT := [0.0,0.17,0.18,1.0,0.0,0.0]
const TWILIGHT := [0.0,1.0,1.0,0.0,0.1,0.34]
var temperature := 22.5
var night := 0.0
var twilight := 0.0
const DROP_COUNT := 320
const PROFILES := [
	{},
	{"top":Color("#52729a"),"horizon":Color("#ffcca0"),"ambient":Color("#adc2dc"),"fill":0.61,
	"sun":Color("#ffc47f"),"power":0.89,"angles":Vector2(-9.0,167.0),"fog":Color("#c5bdc2"),
	"density":0.0068,"sky_tint":Color("#dfb99e"),"wind":0.12,"rain":0.0,"daylight":0.79},
	{"top":Color("#364b7d"),"horizon":Color("#ff9753"),"ambient":Color("#aba4c8"),"fill":0.56,
	"sun":Color("#ffa357"),"power":1.05,"angles":Vector2(-6.5,-169.0),"fog":Color("#bf8d8b"),
	"density":0.0053,"sky_tint":Color("#f69468"),"wind":0.21,"rain":0.0,"daylight":0.67},
	{"top":Color("#070e21"),"horizon":Color("#344d75"),"ambient":Color("#95aed4"),"fill":0.32,
	"sun":Color("#c1dcff"),"power":0.19,"angles":Vector2(-27.0,153.0),"fog":Color("#263854"),
	"density":0.005,"sky_tint":Color("#577baa"),"wind":0.08,"rain":0.0,"daylight":0.10},
	{"top":Color("#415969"),"horizon":Color("#9eb4c2"),"ambient":Color("#bdd0d9"),"fill":0.66,
	"sun":Color("#cedbe2"),"power":0.16,"angles":Vector2(-36.0,-58.0),"fog":Color("#9aafb8"),
	"density":0.015,"sky_tint":Color("#8ea4ad"),"wind":0.91,"rain":1.0,"daylight":0.68},
	{"top":Color("#aabbbd"),"horizon":Color("#d1d9d4"),"ambient":Color("#d6dfda"),"fill":0.78,
	"sun":Color("#fff2d1"),"power":0.20,"angles":Vector2(-17.0,145.0),"fog":Color("#c2cdcc"),
	"density":0.046,"sky_tint":Color("#bccacb"),"wind":0.04,"rain":0.0,"daylight":0.86}
]

# A single instanced draw. The world-aligned box follows the eye while
# each streak keeps its own absolute path as the camera moves or turns.
const RAIN_SHADER := """shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform float intensity = 1.0;
varying float strength;
void vertex() {
	vec3 box = vec3(8.5,7.5,8.5);
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 speed = vec3(1.6,-mix(7.8,10.3,INSTANCE_CUSTOM.w),0.35);
	vec3 gust = vec3(0.36*sin(TIME*0.65),0.0,0.17*sin(TIME*1.31));
	vec3 local = (fract(INSTANCE_CUSTOM.xyz + (speed*TIME+gust-origin)/box) - 0.5)*box;
	vec3 delta = local + origin - CAMERA_POSITION_WORLD;
	float d2 = dot(delta,delta);
	strength = smoothstep(0.32,2.5,d2) * (1.0-smoothstep(31.0,61.0,d2));
	strength *= smoothstep(0.0,0.15,origin.y+local.y) * intensity;
	strength *= mix(0.53,1.16,INSTANCE_CUSTOM.w);
	VERTEX = local + INV_VIEW_MATRIX[0].xyz * VERTEX.x * (0.005+0.005*INSTANCE_CUSTOM.w)
		+ (speed+gust) * VERTEX.y * 0.019;
}
void fragment() {
	ALBEDO = vec3(0.80,0.88,0.95);
	float drop = 1.0-abs(UV.y*2.0-1.0);
	ALPHA = strength * drop * (0.21+0.26*(1.0-UV.y));
}
"""
var _scene: WeakRef
var _drops: MultiMeshInstance3D
var _mist := preload("res://ros_mist.gd").new()
var _vapour := 0.0
var _mist_economy := false
var _mist_pending := true
var _base: Dictionary = {}
var _day_transform: Transform3D
var _day_density: float
var _day_fog: bool
var _day_sky_fog: float
var _mode: int = 0
var _rain: float = 0.0
var _age: float = 0.0
var _elapsed: float = 0.0
var _sky_elapsed := 0.0
var _dirty: bool = false
var _last_dir := Vector3.ZERO

func setup(scene) -> void:
	if _scene != null:
		select(0)
		if is_instance_valid(_drops):
			_drops.free()
		_drops = null
		_mist.pause()
		if is_instance_valid(_mist.node):
			_mist.node.free()
		_vapour = 0.0
		_mode = 0
		_rain = 0.0
		_base.clear()
	_mist_pending = true
	temperature = WATER_C[0]
	night = 0.0
	twilight = 0.0
	_scene = weakref(scene)
	_mist.prepare(scene)
	_last_dir = Vector3.ZERO
	_sync_sun(scene)
	_dirty = false

func _sync_sun(scene) -> void:
	var direction: Vector3 = scene.river_sun.basis.z.normalized()
	if not direction.is_equal_approx(_last_dir):
		_last_dir = direction
		scene.water_material.set_shader_parameter("sun_dir",direction)

func _capture(scene) -> void:
	var env: Environment = scene.river_environment
	var sun: DirectionalLight3D = scene.river_sun
	var sky: ProceduralSkyMaterial = env.sky.sky_material
	_day_transform = sun.transform
	_day_density = env.fog_density
	_day_fog = env.fog_enabled
	_day_sky_fog = env.fog_sky_affect
	_base = {"top":sky.sky_top_color,"horizon":sky.sky_horizon_color,
		"ground":sky.ground_horizon_color,"ambient":env.ambient_light_color,"fill":env.ambient_light_energy,
		"sun":sun.light_color,"power":sun.light_energy,"angles":Vector2(sun.rotation_degrees.x,sun.rotation_degrees.y),
		"fog":env.fog_light_color,"density":_day_density if _day_fog else 0.0}
	for key in ["sky_tint","wind","rain","daylight"]:
		_base[key] = scene.water_material.get_shader_parameter(key)

# The directional light moves every displayed frame in Auto. Atmosphere
# colours can update more slowly and the gameplay weather sampler retains
# its own cadence, independent of the light and mirror refresh intervals.
func _aim(scene, first: Vector2, last: Vector2, weight: float) -> void:
	scene.river_sun.rotation = Vector3(deg_to_rad(lerpf(first.x,last.x,weight)),
		lerp_angle(deg_to_rad(first.y),deg_to_rad(last.y),weight),0.0)
	_sync_sun(scene)
	if not scene.submerged:
		scene.atmosphere.material.set_shader_parameter("sun",_last_dir)
		scene.shore_material.set_shader_parameter("sun_beam",_last_dir)
		_mist.aim(_last_dir)

func _apply(scene, a: int, b: int, weight: float, sample_weather := true) -> void:
	var start: Dictionary = _base if a == 0 else PROFILES[a]
	var finish: Dictionary = _base if b == 0 else PROFILES[b]
	var env: Environment = scene.river_environment
	var sun: DirectionalLight3D = scene.river_sun
	var sky: ProceduralSkyMaterial = env.sky.sky_material
	sky.sky_top_color = start.top.lerp(finish.top,weight)
	sky.sky_horizon_color = start.horizon.lerp(finish.horizon,weight)
	sky.ground_horizon_color = start.get("ground",start.horizon).lerp(finish.get("ground",finish.horizon),weight)
	env.ambient_light_color = start.ambient.lerp(finish.ambient,weight)
	env.ambient_light_energy = lerpf(start.fill,finish.fill,weight)
	env.fog_light_color = start.fog.lerp(finish.fog,weight)
	env.fog_density = lerpf(start.density,finish.density,weight)
	env.fog_enabled = env.fog_density > 0.00001
	env.fog_sky_affect = lerpf(0.12,0.95,smoothstep(0.008,0.043,env.fog_density))
	sun.light_color = start.sun.lerp(finish.sun,weight)
	sun.light_energy = lerpf(start.power,finish.power,weight)
	if _mode == 0:
		sun.transform = _day_transform
		env.fog_density = _day_density
		env.fog_enabled = _day_fog
		env.fog_sky_affect = _day_sky_fog
		_sync_sun(scene)
	else:
		_aim(scene,start.angles,finish.angles,weight)
	if sample_weather:
		temperature = lerpf(WATER_C[a],WATER_C[b],weight)
		night = lerpf(NIGHT[a],NIGHT[b],weight)
		twilight = lerpf(TWILIGHT[a],TWILIGHT[b],weight)
		_rain = lerpf(start.rain,finish.rain,weight)
		scene.water_material.set_shader_parameter("rain",_rain)
	_vapour = lerpf(BANK_MIST[a],BANK_MIST[b],weight)
	for key in ["sky_tint","wind","daylight"]:
		scene.water_material.set_shader_parameter(key,lerp(start[key],finish[key],weight))
	if _rain < 0.01 and is_instance_valid(_drops):
		_drops.hide()
	_dirty = true

func select(index: int) -> void:
	if index < 0 or index >= LABELS.size() or index == _mode or _scene == null:
		return
	var scene = _scene.get_ref()
	if not is_instance_valid(scene):
		return
	if _mode == 0:
		_capture(scene)
	if index == AUTO:
		_age = CYCLE.find(_mode) * STAGE_S
		_elapsed = 0.0
		_sky_elapsed = 0.0
	_mode = index
	if index != AUTO:
		_apply(scene,index,index,0.0)
		if index == 0:
			_base.clear()

func _build_rain(world: Node3D) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = RAIN_SHADER
	mat.render_priority = 1
	var quad := QuadMesh.new()
	quad.material = mat
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = quad
	batch.instance_count = DROP_COUNT
	var rng := RandomNumberGenerator.new()
	rng.seed = 247
	for i in range(DROP_COUNT):
		batch.set_instance_transform(i,Transform3D.IDENTITY)
		batch.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
	_drops = MultiMeshInstance3D.new()
	_drops.name = "RosRain"
	_drops.layers = 1
	_drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drops.multimesh = batch
	_drops.custom_aabb = AABB(Vector3(-4.5,-4.0,-4.5),Vector3(9,8,9))
	world.add_child(_drops)

func tick(delta: float, eye: Camera3D, economy: bool) -> bool:
	if _scene == null or not is_finite(delta) or delta < 0.0:
		return false
	var scene = _scene.get_ref()
	if not is_instance_valid(scene) or not is_instance_valid(eye):
		return false
	if _mode == AUTO:
		_age = fposmod(_age+delta,STAGE_S*CYCLE.size())
		_elapsed += delta
		_sky_elapsed += delta
		var interval: float = 0.5 if economy else 0.25
		var sky_interval := interval if scene.submerged else interval*0.5
		var sample_weather := _elapsed >= interval
		var stage := floori(_age/STAGE_S)
		var a: int = CYCLE[stage]
		var b: int = CYCLE[(stage+1)%CYCLE.size()]
		var blend := smoothstep(0.0,1.0,fposmod(_age,STAGE_S)/STAGE_S)
		if sample_weather or _sky_elapsed >= sky_interval:
			if sample_weather:
				_elapsed = fposmod(_elapsed,interval)
			_sky_elapsed = fposmod(_sky_elapsed,sky_interval)
			_apply(scene,a,b,blend,sample_weather)
		elif not scene.submerged:
			var first: Vector2 = _base.angles if a==0 else PROFILES[a].angles
			var last: Vector2 = _base.angles if b==0 else PROFILES[b].angles
			_aim(scene,first,last,blend)
	elif _mode == 0:
		_sync_sun(scene)
	if scene.submerged:
		pause()
	elif _dirty or _mist_pending or economy!=_mist_economy:
		_mist_pending = false
		_mist_economy = economy
		_mist.set_density(scene,_vapour,economy)
	if _rain >= 0.01 and not scene.submerged:
		if not is_instance_valid(_drops):
			_build_rain(scene.world)
		var count: int = roundi((144.0 if economy else float(DROP_COUNT))*sqrt(_rain))
		if _drops.multimesh.visible_instance_count != count:
			_drops.multimesh.visible_instance_count = count
		if not _drops.visible or _dirty:
			_drops.multimesh.mesh.material.set_shader_parameter("intensity",_rain)
			_drops.show()
		_drops.global_position = eye.global_position - eye.global_basis.z * 3.65
	var changed: bool = _dirty
	_dirty = false
	return changed

func pause() -> void:
	if not _mist_pending:
		_mist.pause()
		_mist_pending = true
	if is_instance_valid(_drops):
		_drops.hide()
