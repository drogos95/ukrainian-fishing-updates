extends RefCounted
# Observation only. Neither the cast ray nor the first-person IK origin
# follows this camera. The actual tackle and swimming bodies stay in world.
const SPECIES := [2,0,7]
const NAMES := ["Окунь","Карась","Щука"]
const SILT := """shader_type spatial;
render_mode unshaded,cull_disabled,blend_mix,depth_draw_never;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float age=0.0;
void vertex(){
	vec3 centre=MODEL_MATRIX[3].xyz;
	vec3 local=VERTEX*(0.16+age*0.35);
	local.y*=0.68;
	VERTEX=(VIEW_MATRIX*vec4(centre,1.0)).xyz+local;
	POSITION=PROJECTION_MATRIX*vec4(VERTEX,1.0);
}
void fragment(){
	vec2 d=UV-0.5;
	float n=texture(grain,UV*0.32-vec2(age*0.045,age*0.125)).r;
	float mask=1.0-smoothstep(0.12,0.49,length(d)+(n-0.5)*0.31);
	ALBEDO=vec3(0.54,0.48,0.29)*(0.66+n*0.58);
	ALPHA=mask*0.46*(1.0-smoothstep(0.25,1.0,age));
}
"""
var scene
var schools
var camera: Camera3D
var bed := preload("res://ros_submerged.gd").new()
var observer: Node3D
var swim := preload("res://ros_swim.gd").new()
var active := false
var species := 0
var group
var target := Vector3.ZERO
var bait: Node3D
var spoon: Node3D
var leader: MeshInstance3D
var puffs: Array[MeshInstance3D] = []
var next_puff := 0.0
var _yaw := 0.0
var _span := 0.91
var _snap := true
var _rig_visible := false

func setup(river, shoals) -> void:
	scene = river
	schools = shoals
	observer = Node3D.new()
	observer.name = "RosDive"
	scene.world.add_child(observer)
	observer.hide()
	camera = Camera3D.new()
	camera.name = "ShoalCamera"
	camera.fov = 58.0
	camera.near = 0.024
	camera.far = 24.0
	camera.cull_mask = 1
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#afd9bd")
	env.fog_enabled = true
	env.fog_sky_affect = 1.0
	env.fog_light_energy = 1.0
	env.fog_density = 0.235
	camera.environment = env
	observer.add_child(camera)
	observer.add_child(bed)
	bed.setup(scene)
	_make_bait()
	for i in range(5):
		var puff := MeshInstance3D.new()
		puff.mesh = QuadMesh.new()
		var mat := ShaderMaterial.new()
		mat.shader = Shader.new()
		mat.shader.code = SILT
		mat.set_shader_parameter("grain",scene.reaches.grain())
		puff.material_override = mat
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.hide()
		observer.add_child(puff)
		puffs.append(puff)

func _piece(parent: Node3D, pos: Vector3, size: Vector3, tint: Color, metal := false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var shape := SphereMesh.new()
	shape.radial_segments = 12
	shape.rings = 6
	shape.height = 1.0
	shape.radius = 0.5
	part.mesh = shape
	part.scale = size
	part.position = pos
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.metallic = 0.71 if metal else 0.04
	material.roughness = 0.18 if metal else 0.46
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

func _make_bait() -> void:
	bait = Node3D.new()
	observer.add_child(bait)
	spoon = Node3D.new()
	observer.add_child(spoon)
	_piece(spoon,Vector3.ZERO,Vector3(0.079,0.025,0.009),Color("#dce4d9"),true)
	_piece(spoon,Vector3(-0.036,0,0),Vector3(0.026,0.019,0.011),Color("#e05a24"))
	for i in range(9):
		var t := i/8.0
		_piece(bait,Vector3(sin(5.5*t)*0.009,0.02-0.046*t,0),Vector3(0.009,0.013,0.008),Color("#a5553e").lightened(0.045*(i%2)))
	leader = MeshInstance3D.new()
	var line := CylinderMesh.new()
	line.top_radius = 0.0008
	line.bottom_radius = 0.0008
	line.height = 1.0
	line.radial_segments = 4
	line.rings = 0
	leader.mesh = line
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#b4c7ad")
	leader.material_override = mat
	leader.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	observer.add_child(leader)

func enter() -> void:
	active = true
	_snap = true
	scene.submerged = true
	scene.reflection.render_target_update_mode = SubViewport.UPDATE_DISABLED
	observer.show()
	camera.make_current()
	choose(0)

func leave() -> void:
	if not active:
		return
	active = false
	swim.stop()
	observer.hide()
	schools.watch(null,Vector2.INF)
	group = null
	scene.submerged = false
	var original: Camera3D = scene.follow_camera if scene.third_person else scene.camera
	original.make_current()
	scene.mirror_stale = true

func choose(index: int) -> void:
	swim.stop()
	species = posmod(index,SPECIES.size())
	var best := INF
	group = null
	for g in schools.groups:
		var score: float = absf(g.p.x-scene.camera.position.x)
		if g.id!=SPECIES[species]:
			continue
		score += 10.0*maxf(0.0,1.3-scene.terrain.depth(g.p))
		if score<best:
			group = g
			best = score
	if group==null and not schools.groups.is_empty():
		group = schools.groups[0]
	_snap = true
	for puff in puffs:
		puff.hide()

func _silt(dt: float) -> void:
	next_puff -= dt
	for puff in puffs:
		if puff.visible:
			var age: float = puff.get_meta("age")+dt*0.76
			puff.position += Vector3(0.08,0.081,0.012)*dt
			puff.set_meta("age",age)
			puff.material_override.set_shader_parameter("age",age)
			puff.visible = age<1.0
	if next_puff>0.0:
		return
	for g in schools.groups:
		if not g.grazing or g.p.distance_squared_to(schools.focus)>12.0:
			continue
		var column: float = scene.terrain.depth(g.p)
		if column-g.depth>0.16:
			continue
		for puff in puffs:
			if not puff.visible:
				puff.position = Vector3(g.p.x,-column+0.027,g.p.y)
				puff.set_meta("age",0.0)
				puff.material_override.set_shader_parameter("age",0.0)
				puff.show()
				next_puff = 0.32
				return

func track(dt: float, rig, point: Vector3, fighting: bool) -> void:
	if not active:
		return
	if swim.active and not point.is_finite():
		target = swim.advance(dt,camera,scene.terrain)
		schools.watch(null,Vector2(camera.position.x,camera.position.z))
		_illuminate(dt)
		return
	var fishing := point.is_finite()
	_snap = _snap or fishing!=_rig_visible
	_rig_visible = fishing
	leader.visible = fishing and not fighting and rig.tackle_mode=="float"
	bait.visible = fishing and not fighting and rig.tackle_mode!="spin"
	spoon.visible = fishing and not fighting and rig.tackle_mode=="spin"
	var span := 0.91
	var approach := Vector2(0.68,-0.73)
	if fishing:
		schools.watch(null,Vector2(point.x,point.z))
		if not fighting:
			point.y = minf(-0.012,point.y)
		bait.position = point
		spoon.position = point
		spoon.rotation = Vector3(0.52*sin(schools.clock*6.0),0.11,0.19*sin(schools.clock*4.3))
		if leader.visible:
			leader.position = point.lerp(rig.marker.global_position,0.5)
			leader.scale.y = maxf(0.005,point.distance_to(rig.marker.global_position))
		var close: bool = is_instance_valid(rig.fish_mesh) and rig.fish_mesh.visible
		if not fighting and close:
			var mouth: Vector3 = rig.fish_mesh.global_position
			var length_m: float = rig.fish_mesh.length_m
			var fluke: Vector3 = rig.fish_mesh.global_basis.x
			var alongside := Vector2(-fluke.z,fluke.x).normalized()
			# Keep the camera on the same side when the fish turns to taste.
			if alongside.dot(approach if _snap else Vector2.from_angle(_yaw))<0:
				alongside *= -1.0
			var amount := 1.0-smoothstep(0.46,1.35,point.distance_to(mouth))
			approach = approach.lerp(alongside,amount*0.88)
			span = lerpf(0.91,clampf((length_m+minf(0.50,point.distance_to(mouth)))*2.75,0.94,4.0),amount)
			point = point.lerp(mouth+fluke*length_m*0.80,amount*0.41)
			if rig.visitor.phase==rig.visitor.Phase.HOLD:
				bait.hide()
				spoon.hide()
		if fighting and close:
			var body: float = rig.fish_mesh.length_m
			point += rig.fish_mesh.global_basis.x*body*0.41
			span = clampf(body*3.0,0.92,3.95)
	elif group!=null:
		schools.watch(group,group.p)
		var length_m := 0.28
		if schools.shoal_meshes.has(group.id):
			length_m = schools.shoal_meshes[group.id].length_m
		var heading: Vector2 = group.heading
		var p: Vector2 = group.p+group.v*schools.remainder-heading*length_m*0.39
		point = Vector3(p.x,-group.depth,p.y)
		approach = Vector2(-heading.y,heading.x)+heading*0.29
		span = clampf(length_m*3.15,0.76,2.85)
	else:
		leave()
		return
	var angle := approach.angle()
	if _snap:
		_yaw = angle
		_span = span
		target = point
	else:
		_span = lerpf(_span,span,1.0-exp(-dt*8.0))
		_yaw = lerp_angle(_yaw,angle,1.0-exp(-dt*3.3))
		target = target.lerp(point,1.0-exp(-dt*(18.0 if fishing else 11.0)))
	_snap = false
	span = _span
	var at := Vector2(target.x,target.z)
	var offset := Vector2.from_angle(_yaw)*span
	var eye := at+offset
	# Seek a wet camera position even when the bait touches a shelf.
	var column: float = scene.terrain.depth(eye)
	if column<0.34:
		var centre_z: float = scene.terrain.streamline(at.x,0.5)
		eye = at+Vector2(0.46,signf(centre_z-at.y)*0.89)*span
		column = scene.terrain.depth(eye)
	var height := clampf(target.y+0.106*span,-column+0.16,-0.104)
	camera.position = Vector3(eye.x,height,eye.y)
	camera.look_at(target,Vector3.UP)
	_illuminate(dt)

func _illuminate(dt: float) -> void:
	var env := camera.environment
	var daylight: float = 1.0-0.74*scene.weather.night
	env.background_color = Color("#286663")*daylight
	env.fog_light_color = env.background_color
	env.fog_density = 0.217+0.12*scene.weather._rain
	env.ambient_light_energy = 0.66*daylight
	bed.refresh(target,scene.render_budget.tier)
	_silt(dt)
