extends RefCounted
# Relative body scale and water resistance for the seven inventory floats.
# Nominal grams are carrying capacities, separate from total casting mass.
const CAPACITY_G := [1.0,2.0,4.0,8.0,15.0,30.0,2.0]
const PAINT := ["#d5c8a0","#b53723","#3c6035","#30567b","#863321","#314045","#294739"]
const DARK := Color("#252823")
const LIGHT := Color("#f9efcb")
var index := -1
var heave_m := 0.0
var tilt := Vector3.ZERO
var tilt_rate := Vector3.ZERO
var elapsed_s := 0.0
var drag_area := 0.0025
var sensitivity := 1.0
var scale_factor := 1.0

func reset() -> void:
	tilt = Vector3.ZERO
	tilt_rate = Vector3.ZERO
	elapsed_s = 0.0
	heave_m = 0.0

static func lathe(profile: Array[Vector2], bands: Array[Color], luminous: bool) -> ArrayMesh:
	var pts := PackedVector3Array()
	var colors := PackedColorArray()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	const SIDES := 12
	for j in range(profile.size()-1):
		var a: Vector2 = profile[j]
		var b: Vector2 = profile[j+1]
		var slope := (a.y-b.y)/maxf(0.0001,b.x-a.x)
		var start := pts.size()
		for k in range(SIDES):
			var t := TAU*float(k)/SIDES
			var axis := Vector3(cos(t),0,sin(t))
			var normal := (axis+Vector3.UP*slope).normalized()
			for cross: Vector2 in [a,b]:
				pts.append(axis*cross.y+Vector3.UP*cross.x)
				normals.append(normal)
				colors.append(bands[j])
			var u := start+2*k
			var v := start+2*((k+1)%SIDES)
			indices.append_array(PackedInt32Array([u,v,u+1,u+1,v,v+1]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.34
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if luminous:
		mat.emission_enabled = true
		mat.emission = Color("#9bed3b")
		mat.emission_energy_multiplier = 1.45
	result.surface_set_material(0,mat)
	return result

func select(i: int, body: MeshInstance3D, stem: MeshInstance3D) -> void:
	if i==index or i<0 or i>=CAPACITY_G.size():
		return
	index = i
	var cap := float(CAPACITY_G[index])
	sensitivity = clampf(pow(2.0/cap,0.20),0.65,1.1)
	scale_factor = pow(cap,0.105)
	drag_area = 0.0025*scale_factor
	var color := Color(PAINT[index])
	var r := 0.009 if i==0 else 0.0145
	var night := index==6
	var hi := Color("#d3fd54") if night else Color("#ff3c15")
	body.mesh = lathe([Vector2(-0.079,0.0),Vector2(-0.078,0.0022),Vector2(-0.041,0.0022),
		Vector2(-0.021,r*0.76),Vector2(-0.002,r),Vector2(0.016,r*0.82),
		Vector2(0.024,r*0.66),Vector2(0.030,0.0042),Vector2(0.039,0.0042)],
		[DARK,DARK,color,color,color,LIGHT,DARK,LIGHT],false)
	stem.mesh = lathe([Vector2(0.039,0.0042),Vector2(0.051,0.0042),Vector2(0.060,0.0042),
		Vector2(0.073,0.0042),Vector2(0.078,0.0065),Vector2(0.119,0.0065),Vector2(0.122,0.0)],
		[hi,DARK,LIGHT,hi,hi,hi],night)
	reset()

# Roll and pitch are a damped pendulum excited by the submerged stem,
# stream shear and bite. The physical endpoint integrates buoyancy relative
# to the local wave height. Rendering samples the resulting pose only.
func step(p: Vector3, velocity: Vector3, flow: Vector3, tension: Vector3, dt: float) -> void:
	elapsed_s += dt
	var a := 5.4*(p.x-flow.x*elapsed_s)+3.5*p.z-3.2*elapsed_s
	var b := 7.7*p.z-4.2*elapsed_s
	heave_m = 0.007*sin(a)+0.004*cos(b)
	var dip := flow-velocity
	dip.y = 0.0
	var target := Vector3(-0.038*cos(a),0.0,-0.024*cos(a)+0.031*sin(b))
	target -= dip*0.56
	target += Vector3(tension.x,0.0,tension.z)*0.74*sensitivity
	var omega := 12.0*sensitivity
	tilt_rate += ((target.limit_length(0.67)-tilt)*omega*omega-tilt_rate*omega*1.18)*dt
	tilt += tilt_rate*dt

func pose(body: MeshInstance3D, stem: MeshInstance3D, origin: Vector3, axis: Vector3, camera: Camera3D = null) -> void:
	var rotation := Basis(Quaternion(Vector3.UP,axis.normalized()))
	# Keep the antenna readable on a phone as its diameter drops below
	# one pixel. Only the rendered mesh grows. Knot and buoyancy stay put.
	var width := scale_factor
	if camera != null:
		var pixels := maxf(360.0,camera.get_viewport().get_visible_rect().size.y)
		var footprint := camera.global_position.distance_to(origin)*2.0*tan(deg_to_rad(camera.fov*0.5))/pixels
		# A red core plus a second sample keeps the antenna distinct from
		# the one-pixel filament when the scene is scaled to the display.
		width = clampf(footprint*2.1/0.013,scale_factor,scale_factor*3.4)
	var height := lerpf(scale_factor,width,0.18)
	var frame := Transform3D(rotation.scaled_local(Vector3(width,height,width)),origin)
	body.global_transform = frame
	stem.global_transform = frame
