extends RefCounted
# Two small instanced meshes. Birds trace banked loops down the channel.
# Dragonflies patrol the reed beds by day, with fireflies over grass by night.
const BIRDS := 6
const INSECTS := 32
const WING_SHADER := """shader_type spatial;
render_mode cull_disabled;
uniform float dusk = 0.0;
uniform bool insect = false;
void vertex() {
	float phase = INSTANCE_CUSTOM.x;
	float time = TIME*INSTANCE_CUSTOM.y+phase;
	float hand = abs(VERTEX.x);
	float sweep = sin(5.4*time)*0.07;
	float flap = sin(time*30.0) * smoothstep(-0.28,0.28,sin(2.7*time));
	if (insect) {
		bool butterfly = INSTANCE_CUSTOM.z>0.5;
		flap = sin((butterfly ? 33.0 : 78.0)*time)*(1.0-dusk);
		if (butterfly) {
			// A short abdomen and broad paired wings. The lower pair
			// overlaps the forewings. Fold up on the recovery stroke.
			flap = 0.62+0.89*flap;
			VERTEX.z *= mix(0.48,1.85,UV.y);
			VERTEX.x *= 0.82;
			float border = smoothstep(0.67,0.95,UV.x);
			vec3 tone = mix(vec3(0.94,0.49,0.11),vec3(0.97,0.89,0.64),INSTANCE_CUSTOM.w);
			COLOR.rgb = mix(vec3(0.16,0.11,0.08),tone,UV.y*(1.0-border));
		}
		sweep = 0.0;
	}
	// Inner wing lifts first, outer primaries flex slightly behind it.
	float angle = 0.13 + flap*0.74 + sweep + sin(time*30.0-0.8)*UV.x*0.18;
	VERTEX.y += hand*sin(angle)*UV.y;
	VERTEX.x *= mix(1.0,cos(angle),UV.y);
	if (insect) {
		VERTEX *= mix(1.0,mix(1.28,0.0,UV.y),dusk);
		// Hover between darts. The wing beat runs at display rate, while
		// flight stays within the conservative two-metre culling margin.
		float a = time*1.32 + 0.93*sin(time*1.31);
		if (INSTANCE_CUSTOM.z>0.5) {
			a = time*0.92+0.54*sin(time*1.84);
			VERTEX.y += 0.095*sin(time*5.2+phase)+0.13*cos(a*2.0);
		}
		float ca = cos(a);
		float sa = sin(a);
		VERTEX.xz = mat2(vec2(sa,ca),vec2(-ca,sa))*VERTEX.xz;
		VERTEX += vec3(sa*1.10,0.24*sin(a*2.13+phase)+0.09*sin(4.4*time),ca*0.73);
		COLOR.rgb = mix(COLOR.rgb,vec3(1.0,0.89,0.36),dusk);
		COLOR.a = dusk*pow(0.5+0.5*sin(3.16*time),3.0);
	} else {
		// Forked tail fans in a turn and contracts during a power stroke.
		float tail = smoothstep(0.074,0.139,VERTEX.z);
		VERTEX.x *= 1.0+tail*(0.18+0.31*sin(time*2.14));
		VERTEX.y += 0.012*tail*sin(time*4.9);
		COLOR.a = 0.0;
	}
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.78;
	EMISSION = COLOR.rgb*COLOR.a*2.1;
}
"""
var shore_life := preload("res://ros_shore_life.gd").new()
var _scene: WeakRef
var _birds: MultiMeshInstance3D
var _bugs: MultiMeshInstance3D
var _t := 0.0
var _elapsed := 0.0
var _dusk := -1.0
var _last_wind := -1.0

func setup(scene) -> void:
	if is_instance_valid(_birds):
		_birds.free()
	if is_instance_valid(_bugs):
		_bugs.free()
	_scene = weakref(scene)
	_t = 0.0
	_elapsed = 0.0
	_dusk = -1.0
	_last_wind = -1.0
	var shader := Shader.new()
	shader.code = WING_SHADER
	_birds = _build(shader,false)
	_bugs = _build(shader,true)
	scene.world.add_child(_birds)
	scene.world.add_child(_bugs)
	# Space the insects along the actual shoreline, never parented to the
	# camera. A coprime ordering preserves coverage when tiers trim the tail.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1741
	for i in range(INSECTS):
		var x := ((i*13)%INSECTS-16)*3.5+rng.randf_range(-0.55,0.55)
		var z: float = scene.terrain.near_z(x)+rng.randf_range(-0.95,0.9)
		var pos := Vector3(x,rng.randf_range(0.61,1.37),z)
		if i%4==1:
			pos.z += 1.62
			pos.y = scene.ground_height_at(Vector2(x,pos.z))+0.72
		_bugs.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,pos))
	_bugs.extra_cull_margin = 2.3
	shore_life.setup(scene)
	tick(0.0,scene.camera,0)

func _build(shader: Shader, insect: bool) -> MultiMeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("insect",insect)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = _flyer(insect)
	batch.instance_count = INSECTS if insect else BIRDS
	for i in range(batch.instance_count):
		batch.set_instance_custom_data(i,Color(fposmod(i*2.4,TAU),0.89+0.22*fposmod(i*0.69,1.0),1.0 if insect and i%4==1 else 0.0,float(i%3)*0.5))
	var group := MultiMeshInstance3D.new()
	group.name = "RosDragonflies" if insect else "RosSwallows"
	group.layers = 64 if insect else 2
	group.multimesh = batch
	group.material_override = mat
	group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return group

# Body with a tapered breast and throat. Local -Z points along the flight.
func _flyer(insect: bool) -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var back := Color("#20948c") if insect else Color("#2b3c52")
	var throat := Color("#95c382") if insect else Color("#c69672")
	var half := 0.006 if insect else 0.027
	var nose := Vector3(0,0,-0.034 if insect else -0.093)
	var tail := Vector3(0,0,0.052 if insect else 0.074)
	for i in range(6):
		var a := Vector3(cos(i*TAU/6.0),sin(i*TAU/6.0),0.0)
		var b := Vector3(cos((i+1)*TAU/6.0),sin((i+1)*TAU/6.0),0.0)
		mesh.set_normal((a+b).normalized())
		mesh.set_uv(Vector2.ZERO)
		mesh.set_color(back if a.y+b.y>0.0 else throat)
		for p: Vector3 in [nose,a*half,b*half,b*half,a*half,tail]:
			mesh.add_vertex(p)
	for s: float in [-1.0,1.0]:
		mesh.set_normal(Vector3.UP)
		mesh.set_color(Color("#c4dfd3") if insect else Color("#263443"))
		if insect:
			for z: float in [-0.011,0.004]:
				for p: Vector3 in [Vector3(0,0,z),Vector3(s*0.058,0,z+0.007),Vector3(s*0.038,0,z+0.016)]:
					mesh.set_uv(Vector2(absf(p.x)*16.0,1.0))
					mesh.add_vertex(p)
		else:
			var shoulder := Vector3(0,0,-0.044)
			var elbow := Vector3(s*0.093,0.009,-0.054)
			var tip := Vector3(s*0.224,0.001,0.056)
			var rear := Vector3(0,0,0.029)
			var edge := Vector3(s*0.105,0.001,0.019)
			for p: Vector3 in [shoulder,elbow,rear,rear,elbow,edge,edge,elbow,tip]:
				mesh.set_uv(Vector2(absf(p.x)*4.3,1.0))
				mesh.add_vertex(p)
			mesh.set_uv(Vector2.ZERO)
			for p: Vector3 in [Vector3(0,0,0.036),Vector3(s*0.046,0.011,0.145),Vector3(0,0,0.086)]:
				mesh.add_vertex(p)
	return mesh.commit()

# Three overlapping circuits. Use the local river centre and tangent,
# so the diving swallows turn with the channel.
static func flight(terrain, t: float, i: int) -> Transform3D:
	var speed := 0.42+i*0.014
	var a := t*speed+(i-1)*1.93-0.12
	var x := (i%3-1)*31.0+18.0*sin(a)
	var centre: float = (terrain.near_z(x)+terrain.far_z(x))*0.5
	var slope: float = ((terrain.near_z(x+0.1)+terrain.far_z(x+0.1))*0.5-centre)*10.0
	var z := centre+5.3*cos(a)
	var y := 4.46+3.18*sin(2.0*a+i*0.52)+0.45*cos(t+i)
	var dx := 18.0*cos(a)*speed
	var dy := 6.36*cos(2.0*a+i*0.52)*speed-0.45*sin(t+i)
	var dir := Vector3(dx,dy,dx*slope-5.3*sin(a)*speed)
	var axes := Basis.looking_at(dir).rotated(dir.normalized(),-0.59*pow(absf(sin(a)),6.0))
	return Transform3D(axes,Vector3(x,y,z))

func tick(delta: float, eye: Camera3D, tier: int) -> void:
	if _scene == null or not is_instance_valid(eye) or delta<0.0 or not is_finite(delta):
		return
	var scene = _scene.get_ref()
	if not is_instance_valid(scene):
		return
	shore_life.tick(scene,delta,tier)
	_elapsed += delta
	# CPU trajectories at 30 or 15 Hz, wing motion between samples.
	if _t>0.0 and _elapsed<1.0/(15.0 if tier>=2 else 30.0):
		return
	_t += _elapsed
	_elapsed = 0.0
	var mat: ShaderMaterial = scene.water_material
	var daylight: float = mat.get_shader_parameter("daylight")
	var rain: float = mat.get_shader_parameter("rain")
	var wind: float = mat.get_shader_parameter("wind")
	if absf(wind-_last_wind)>0.001:
		for batch in scene.vegetation_batches:
			if batch.name == &"BranchFoliage" and batch.material_override is ShaderMaterial:
				batch.material_override.set_shader_parameter("wind",wind)
		_last_wind = wind
	_birds.visible = rain<0.76 and daylight>0.3
	_bugs.visible = rain<0.24 and tier<3
	if _birds.visible:
		var count := BIRDS if tier<2 else 3
		_birds.multimesh.visible_instance_count = count
		for i in range(count):
			_birds.multimesh.set_instance_transform(i,flight(scene.terrain,_t,i))
	if _bugs.visible:
		var dusk := 1.0-smoothstep(0.24,0.63,daylight)
		if absf(dusk-_dusk)>0.001:
			_bugs.material_override.set_shader_parameter("dusk",dusk)
			_dusk = dusk
		_bugs.multimesh.visible_instance_count = INSECTS if tier<2 else 16
