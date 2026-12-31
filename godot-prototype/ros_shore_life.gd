extends RefCounted
# One pooled shore frog and one fixed-size spray. Both use the scenery
# layer only so they never add shadow or mirror passes.
const HOP := 0.46
const SKIN := """shader_type spatial;
render_mode cull_disabled;
uniform float stretch;
void vertex(){
	// Extend the trailing hind feet while airborne.
	VERTEX.z += stretch*UV.x*0.056;
	VERTEX.y -= stretch*UV.x*0.008;
	VERTEX.y *= 1.0-0.11*stretch;
}
void fragment(){
	ALBEDO=COLOR.rgb;
	ROUGHNESS=0.34;
	SPECULAR=0.42;
}
"""
const SPRAY := """shader_type spatial;
render_mode unshaded,cull_disabled,blend_mix,depth_draw_never;
uniform float age;
uniform float energy;
varying float opacity;
void vertex(){
	vec3 v=INSTANCE_CUSTOM.xyz;
	float t=max(0.0,age-INSTANCE_CUSTOM.w);
	vec3 centre=v*(energy*t);
	centre.y -= 4.905*t*t;
	opacity=smoothstep(0.001,0.018,centre.y)*(1.0-smoothstep(0.29,0.56,age));
	float radius=(0.007+INSTANCE_CUSTOM.w*0.18)*energy;
	VERTEX=centre+radius*(INV_VIEW_MATRIX[0].xyz*VERTEX.x+INV_VIEW_MATRIX[1].xyz*VERTEX.y*(1.0+abs(energy*v.y-9.81*t)*0.46));
}
void fragment(){
	vec2 d=UV*2.0-1.0;
	ALBEDO=mix(vec3(0.41,0.65,0.68),vec3(0.98,0.99,0.93),1.0-UV.y);
	ALPHA=opacity*(1.0-smoothstep(0.28,1.0,dot(d,d)))*0.84;
}
"""
var frog: MeshInstance3D
var spray: MultiMeshInstance3D
var _leap := -1.0
var _start := Vector3.ZERO
var _end := Vector3.ZERO
var _site := INF
var _cool := 0.0
var _age := 1.0
var _scan := 0.0

static func _oval(tool: SurfaceTool, center: Vector3, size: Vector3, tint: Color, reach := 0.0) -> void:
	var shape := SphereMesh.new()
	shape.radial_segments = 8
	shape.rings = 3
	shape.radius = 1.0
	shape.height = 2.0
	var data := shape.surface_get_arrays(0)
	for i in data[Mesh.ARRAY_INDEX]:
		var n: Vector3 = data[Mesh.ARRAY_NORMAL][i]
		tool.set_normal((n/size).normalized())
		tool.set_color(tint.darkened(0.22*maxf(-n.y,0.0)))
		tool.set_uv(Vector2(reach,0))
		tool.add_vertex(center+n*size)

func setup(scene) -> void:
	if is_instance_valid(frog):
		frog.free()
	if is_instance_valid(spray):
		spray.free()
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	_oval(t,Vector3(0,0.026,0.017),Vector3(0.041,0.025,0.052),Color("#68733c"))
	_oval(t,Vector3(0,0.035,-0.033),Vector3(0.042,0.022,0.035),Color("#87964a"))
	_oval(t,Vector3(0,0.019,-0.034),Vector3(0.034,0.014,0.031),Color("#ddcb94"))
	for side in [-1.0,1.0]:
		_oval(t,Vector3(side*0.025,0.053,-0.041),Vector3(0.011,0.011,0.011),Color("#d0af59"))
		_oval(t,Vector3(side*0.025,0.054,-0.05),Vector3(0.009,0.004,0.004),Color("#171e15"))
		_oval(t,Vector3(side*0.034,0.012,-0.024),Vector3(0.009,0.018,0.014),Color("#a3a458"))
		_oval(t,Vector3(side*0.04,0.022,0.03),Vector3(0.018,0.02,0.038),Color("#56612d"),0.36)
		_oval(t,Vector3(side*0.046,0.006,0.053),Vector3(0.009,0.007,0.031),Color("#8b9346"),1.0)
	t.index()
	frog = MeshInstance3D.new()
	frog.mesh = t.commit()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = 18
	for i in range(18):
		var a := i*2.39996
		var v := 0.42+0.86*fposmod(0.381*i,1.0)
		mm.set_instance_transform(i,Transform3D.IDENTITY)
		mm.set_instance_custom_data(i,Color(v*cos(a),1.26+1.19*fposmod(i*0.79,1.0),v*sin(a),i*0.0028))
	spray = MultiMeshInstance3D.new()
	spray.multimesh = mm
	spray.extra_cull_margin = 1.2
	for part: GeometryInstance3D in [frog,spray]:
		part.layers = scene.DRY_DETAIL
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		mat.shader = Shader.new()
		mat.shader.code = SKIN if part==frog else SPRAY
		part.material_override = mat
		part.hide()
		scene.world.add_child(part)

func splash(at: Vector3, strength: float) -> void:
	if not is_instance_valid(spray) or (_age<0.21 and strength<0.49):
		return
	spray.position = Vector3(at.x,0.003,at.z)
	_age = 0.0
	spray.material_override.set_shader_parameter("energy",0.51+0.55*minf(strength,1.0))
	spray.material_override.set_shader_parameter("age",0.0)
	spray.show()

func pause() -> void:
	_age = 1.0
	if is_instance_valid(spray):
		spray.hide()

func tick(scene, delta: float, tier: int) -> void:
	if spray.visible:
		_age += delta
		if _age>=0.57 or tier>=2:
			pause()
		else:
			spray.material_override.set_shader_parameter("age",_age)
	_cool -= delta
	if tier>=2 or scene.weather.night>0.69 or scene.weather._rain>0.73:
		if frog.visible:
			frog.hide()
		_leap = -1.0
		return
	if _leap>=0.0:
		_leap += delta
		var f := minf(1.0,_leap/HOP)
		frog.position = _start.lerp(_end,f)+Vector3.UP*(4.905*HOP*HOP*f*(1.0-f))
		frog.rotation.x = 0.48-1.01*f
		frog.material_override.set_shader_parameter("stretch",sin(f*PI))
		if f>=1.0:
			scene.add_water_ripple(_end,0.26)
			frog.hide()
			_leap = -1.0
			_cool = 12.0
		return
	_scan -= delta
	if _scan>0.0:
		return
	_scan = 0.12
	var boot: Vector3 = scene.camera.position
	var station := clampf(roundf((boot.x+1.05)/11.0)*11.0-1.05,-45.05,42.95)
	if station!=_site:
		_site = station
		_cool = 0.0
		var lip: float = scene.terrain.near_z(station)
		_start = Vector3(station,scene.ground_height_at(Vector2(station,lip+0.19)),lip+0.19)
		_end = Vector3(station+0.19,0.0,scene.terrain.near_z(station+0.19)-0.64)
	var dist := Vector2(boot.x-_start.x,boot.z-_start.z).length_squared()
	frog.visible = dist<18.0 and _cool<=0.0
	if frog.visible:
		frog.position = _start
		frog.rotation = Vector3(0,-0.23,0)
		frog.material_override.set_shader_parameter("stretch",0.0)
		if dist<2.7:
			_leap = 0.0
