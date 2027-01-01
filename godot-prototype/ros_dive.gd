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
	vec2 roll=vec2(d.y,-d.x)*age;
	float n=texture(grain,(UV+roll)*0.39-vec2(age*0.045,age*0.125)).r;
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
var _bead := SphereMesh.new()
var next_puff := 0.0
var _cloudiness := 0.0
var _masked := false
var _yaw := 0.0
var _span := 0.91
var _snap := true
var _rig_visible := false
var _lit: ShaderMaterial
var _last_light := Vector3.ZERO
var _last_bed := Vector2.INF
var _bottom := 0.0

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
	env.ambient_light_color = Color("#c7e4da")
	env.fog_enabled = true
	env.fog_sky_affect = 1.0
	env.fog_light_energy = 1.0
	env.fog_density = 0.235
	camera.environment = env
	observer.add_child(camera)
	observer.add_child(bed)
	bed.setup(scene)
	_make_bait()
	var silt_shader := Shader.new()
	silt_shader.code = SILT
	var silt_quad := QuadMesh.new()
	for i in range(5):
		var puff := MeshInstance3D.new()
		puff.mesh = silt_quad
		var mat := ShaderMaterial.new()
		mat.shader = silt_shader
		mat.set_shader_parameter("grain",scene.reaches.grain())
		puff.material_override = mat
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.hide()
		observer.add_child(puff)
		puffs.append(puff)

func _piece(parent: Node3D, pos: Vector3, size: Vector3, tint: Color, metal := false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = _bead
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

# A single continuous, tapered tube replaces nine overlapping spheres.
# Offset the ridges around a gently flexed centreline. Its origin stays
# exactly at the point used by the approach and hook-set simulation.
func _worm() -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const RINGS := 28
	const SIDES := 8
	for row in range(RINGS+1):
		var t := float(row)/RINGS
		var curve := Vector3(0.008*sin(6.2*t),0.019-0.049*t,0.003*cos(4.1*t))
		var tangent := Vector3(0.0496*cos(6.2*t),-0.049,-0.0123*sin(4.1*t)).normalized()
		var across := Vector3.BACK.cross(tangent).normalized()
		var side := tangent.cross(across)
		var band := smoothstep(0.24,0.31,t)*(1.0-smoothstep(0.38,0.43,t))
		var size := 0.0036+0.00053*band-0.00033*(row%2)
		size *= smoothstep(0.0,0.12,t)*(1.0-smoothstep(0.73,1.0,t))
		var tone := Color("#a54a37").lerp(Color("#c97b5b"),band)
		for j in range(SIDES):
			var phi := TAU*j/SIDES
			var n := across*cos(phi)+side*sin(phi)
			tool.set_normal(n)
			tool.set_color(tone.darkened(0.12*(row%2)))
			tool.add_vertex(curve+n*size)
			if row>0:
				var a := (row-1)*SIDES+j
				var b := (row-1)*SIDES+(j+1)%SIDES
				for k in [a,a+SIDES,b,b,a+SIDES,b+SIDES]:
					tool.add_index(k)
	var part := MeshInstance3D.new()
	part.mesh = tool.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.33
	part.material_override = mat
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part

func _make_bait() -> void:
	_bead.radial_segments = 12
	_bead.rings = 6
	bait = _worm()
	observer.add_child(bait)
	spoon = Node3D.new()
	observer.add_child(spoon)
	_piece(spoon,Vector3.ZERO,Vector3(0.079,0.025,0.009),Color("#dce4d9"),true)
	_piece(spoon,Vector3(-0.036,0,0),Vector3(0.026,0.019,0.011),Color("#e05a24"))
	leader = MeshInstance3D.new()
	var line := CylinderMesh.new()
	line.top_radius = 0.5
	line.bottom_radius = 0.5
	line.height = 1.0
	line.radial_segments = 6
	line.rings = 0
	leader.mesh = line
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#b4c7ad",0.38)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	leader.material_override = mat
	leader.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	observer.add_child(leader)

func enter() -> void:
	active = true
	_snap = true
	scene.set_submerged(true)
	observer.show()
	camera.make_current()
	choose(0)

func leave() -> void:
	if not active:
		return
	active = false
	_clear_corridor()
	_cloudiness = 0.0
	_clear_shadow()
	swim.stop()
	observer.hide()
	schools.watch(null,Vector2.INF)
	group = null
	scene.set_submerged(false)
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

func _lift_silt(at: Vector2, column: float, strength: float) -> void:
	for puff in puffs:
		if puff.visible:
			continue
		var flow: Vector2 = scene.terrain.current(at)
		puff.position = Vector3(at.x,-column+0.027,at.y)
		puff.set_meta("drift",Vector3(flow.x,0.063+0.041*strength,flow.y))
		puff.set_meta("age",0.0)
		puff.material_override.set_shader_parameter("age",0.0)
		puff.show()
		next_puff = 0.34
		return

func _silt(dt: float) -> void:
	next_puff -= dt
	var near_cloud := 0.0
	for puff in puffs:
		if not puff.visible:
			continue
		var age: float = puff.get_meta("age")+dt*0.67
		var drift: Vector3 = puff.get_meta("drift")
		puff.position += drift*dt
		puff.set_meta("age",age)
		puff.material_override.set_shader_parameter("age",age)
		puff.visible = age<1.0 and puff.position.y< -0.02
		var dist2 := puff.position.distance_squared_to(camera.position)
		near_cloud = maxf(near_cloud,(1.0-smoothstep(0.04,1.12,dist2))*(1.0-age))
	_cloudiness = lerpf(_cloudiness,near_cloud,1.0-exp(-3.2*dt))
	if next_puff>0.0:
		return
	# Stir the bed only when actually swimming close to it. The sounder
	# is the same ground sample that constrained the free camera.
	if swim.active and swim.stick.length_squared()>0.13 and swim.sounder+camera.position.y<0.38:
		var here := Vector2(camera.position.x,camera.position.z)
		var at := here+swim.stick.rotated(-swim.yaw)*0.47
		var column: float = scene.terrain.depth(at)
		if column>0.31 and absf(column-swim.sounder)<0.34:
			_lift_silt(at,column,1.0)
			return
	# A short cooldown also bounds the cost of an empty search through
	# the shoals when no bottom feeders are nearby.
	next_puff = 0.12
	for g in schools.groups:
		if not g.grazing or g.p.distance_squared_to(schools.focus)>12.0:
			continue
		var column: float = scene.terrain.depth(g.p)
		if column-g.depth<=0.16:
			_lift_silt(g.p,column,0.64)
			return

# Keep the lens-to-subject corridor clear of unrelated shoals. Layer
# filtering affects only this camera. Visibility still drives simulation
# updates and the bodies reappear immediately outside observation mode.
func _clear_corridor() -> void:
	if _masked:
		for body in schools.members:
			body.layers = 1
		_masked = false

func _frame_shoal() -> void:
	var depth := camera.position.distance_to(target)
	var view := camera.transform.affine_inverse()
	for i in range(schools.members.size()):
		var fish: MeshInstance3D = schools.members[i]
		var layer := 1
		if i>0 and fish.visible:
			var span := fish.custom_aabb.size.x
			var center: Vector3 = view*(fish.position+fish.basis.x*(span*0.43))
			var distance_z := -center.z
			var pad := 0.04 if fish.layers==0 else 0.0
			if distance_z>0.0 and distance_z<depth+0.20+pad:
				if absf(center.x)<0.22*distance_z+0.56*span+pad and absf(center.y)<0.093*distance_z+0.22*span+pad:
					layer = 0
		if fish.layers!=layer:
			fish.layers = layer
	_masked = true

func track(dt: float, rig, point: Vector3, fighting: bool) -> void:
	if not active:
		return
	if swim.active and not point.is_finite():
		_clear_corridor()
		target = swim.advance(dt,camera,scene.terrain)
		schools.watch(null,Vector2(camera.position.x,camera.position.z))
		_illuminate(dt,null)
		return
	var subject: MeshInstance3D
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
		if bait.visible:
			bait.rotation = Vector3(0.19*sin(schools.clock*2.6),0.53*sin(schools.clock*1.7),0.13*sin(schools.clock*3.1))
		spoon.position = point
		spoon.rotation = Vector3(0.52*sin(schools.clock*6.0),0.11,0.19*sin(schools.clock*4.3))
		var close: bool = is_instance_valid(rig.fish_mesh) and rig.fish_mesh.visible
		if close:
			subject = rig.fish_mesh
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
		if not schools.members.is_empty() and schools.members[0].visible and schools.members[0].get_meta("group",null)==group:
			subject = schools.members[0]
		schools.watch(group,group.p)
		var length_m := 0.28
		if schools.shoal_meshes.has(group.id):
			length_m = schools.shoal_meshes[group.id].length_m
		var heading: Vector2 = group.heading
		var p: Vector2 = group.p+group.v*schools.remainder-heading*length_m*0.39
		point = Vector3(p.x,-group.depth,p.y)
		approach = Vector2(-heading.y,heading.x)+heading*0.21
		span = clampf(length_m*2.85,0.61,2.85)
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
	if leader.visible:
		_place_leader(bait.global_position,rig.marker.global_position)
	if not fishing and group!=null and subject!=null:
		_frame_shoal()
	else:
		_clear_corridor()
	_illuminate(dt,subject)

# Compute the leader's diameter after the camera has moved. The far end
# must cover a pixel even across the flats of the hexagon at 540p.
func _place_leader(hook: Vector3, knot: Vector3) -> void:
	var span := knot-hook
	var length_m := span.length()
	if length_m < 0.001:
		leader.hide()
		return
	var depth := maxf(-camera.to_local(hook).z,-camera.to_local(knot).z)
	var pixels := maxf(1.0,camera.get_viewport().get_visible_rect().size.y)
	var diameter := maxf(0.0016,1.65*2.0*depth*tan(deg_to_rad(camera.fov*0.5))/pixels)
	var frame := Basis(Quaternion(Vector3.UP,span/length_m))
	leader.global_transform = Transform3D(frame.scaled_local(Vector3(diameter,length_m,diameter)),hook.lerp(knot,0.5))

func _clear_shadow() -> void:
	if _lit:
		_lit.set_shader_parameter("sun_flecks",Vector3.ZERO)
		_lit = null
		_last_light = Vector3.ZERO
		_last_bed = Vector2.INF
		scene.shore_material.set_shader_parameter("fish_shadow",Vector4.ZERO)

# One contact ellipse, projected on the real bottom, including the
# watched fish's pitch. No shadow pass or extra decal geometry underwater.
func _shade(subject: MeshInstance3D,beam: Vector3) -> void:
	if not is_instance_valid(subject) or not subject.visible or scene.render_budget.tier>=2:
		_clear_shadow()
		return
	var mat := subject.material_override as ShaderMaterial
	if not mat:
		_clear_shadow()
		return
	if _lit!=mat:
		_clear_shadow()
		_lit = mat
		_lit.set_shader_parameter("caustic_tex",scene.shore_material.get_shader_parameter("caustic_tex"))
	if _last_light!=beam:
		_lit.set_shader_parameter("sun_flecks",beam)
		_last_light = beam
	var body: float = mat.get_shader_parameter("length_m")
	var tangent := subject.global_basis.x
	var centre := subject.global_position+tangent*(body*0.43)
	var at := Vector2(centre.x,centre.z)
	if at.distance_squared_to(_last_bed)>0.0009:
		_bottom = scene.terrain.depth(at)
		_last_bed = at
	var axis := Vector2(tangent.x,tangent.z)
	scene.shore_material.set_shader_parameter("fish_shadow",Vector4(at.x,at.y,_bottom+centre.y,body*axis.length()))
	scene.shore_material.set_shader_parameter("fish_axis",axis.normalized())

func _illuminate(dt: float,subject: MeshInstance3D) -> void:
	var env := camera.environment
	var daylight: float = 1.0-0.74*scene.weather.night
	# Green-gold shallows grade into cooler, darker, bluer water.
	var depth := smoothstep(0.18,4.5,-camera.position.y)
	var silt: float = minf(1.0,scene.weather._rain+0.86*_cloudiness)
	var tint := Color("#407c6a").lerp(Color("#123e48"),depth)
	env.background_color = tint.lerp(Color("#445a4c"),silt*0.56)*daylight
	env.fog_light_color = env.background_color
	env.fog_density = 0.18+0.048*depth+0.16*silt
	env.ambient_light_energy = (0.72-0.18*depth)*daylight
	var sun: Vector3 = scene.river_sun.basis.z
	var flux: float = scene.shore_material.get_shader_parameter("sun_flux")
	var beam := Vector3(sun.x*0.78,sun.z*0.78,flux if scene.render_budget.tier<2 else 0.0)
	_shade(subject,beam)
	bed.refresh(target,scene.render_budget.tier,beam)
	_silt(dt)
