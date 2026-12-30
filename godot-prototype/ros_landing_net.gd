extends Node3D
# Landing head is an oval aluminium rim and two diagonal sets of knotted
# cords. The shaft runs from the support wrist to the socket at the rim.
const RADIUS := 0.31
const LENGTH := 0.38
const KNOTS := 36
const ROWS := 11
var head: MeshInstance3D
var shaft: MeshInstance3D
var size_factor := 1.0

static func finish_mesh(points: PackedVector3Array, colors: PackedColorArray, normals: PackedVector3Array, indices: PackedInt32Array, primitive: Mesh.PrimitiveType) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(primitive,arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.42
	result.surface_set_material(0,mat)
	return result

static func build_head() -> ArrayMesh:
	var pts := PackedVector3Array()
	var colors := PackedColorArray()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	# Closed tube around the mouth, including reinforced brass binding.
	const SIDES := 8
	for i in range(KNOTS):
		var angle := TAU*float(i)/KNOTS
		var centre := Vector3(RADIUS*sin(angle),0,LENGTH*cos(angle))
		var axis := Vector3(sin(angle)/RADIUS,0,cos(angle)/LENGTH).normalized()
		for j in range(SIDES):
			var phi := TAU*float(j)/SIDES
			var normal := Vector3.UP*sin(phi)+axis*cos(phi)
			pts.append(centre+0.012*normal)
			normals.append(normal)
			colors.append(Color("#cd9849") if mini(i,KNOTS-i)<=2 else Color("#8b9c92"))
			var a := i*SIDES+j
			var b := i*SIDES+(j+1)%SIDES
			var c := (a+SIDES)%(SIDES*KNOTS)
			var d := (b+SIDES)%(SIDES*KNOTS)
			indices.append_array(PackedInt32Array([a,b,c,c,b,d]))
	var result := finish_mesh(pts,colors,normals,indices,Mesh.PRIMITIVE_TRIANGLES)
	pts.clear()
	colors.clear()
	normals.clear()
	indices.clear()
	# Offset alternate rows by half a cell to form a diamond weave.
	for row in range(ROWS+1):
		var u := float(row)/ROWS
		var width := sqrt(maxf(0.0,1.0-pow(u,3.0)))
		for i in range(KNOTS):
			var angle := TAU*(float(i)+float(row%2)*0.5)/KNOTS
			pts.append(Vector3(RADIUS*sin(angle)*width,-0.39*u,LENGTH*cos(angle)*width))
			normals.append(Vector3(sin(angle),-u,cos(angle)).normalized())
			colors.append(Color("#365249"))
			if row>0:
				var a := row*KNOTS+i
				indices.append_array(PackedInt32Array([a,a-KNOTS,a,(row-1)*KNOTS+posmod(i+(1 if row%2 else -1),KNOTS)]))
	var cord := finish_mesh(pts,colors,normals,indices,Mesh.PRIMITIVE_LINES)
	result.add_surface_from_arrays(Mesh.PRIMITIVE_LINES,cord.surface_get_arrays(0))
	result.surface_set_material(1,cord.surface_get_material(0))
	return result

func initialize() -> void:
	head = MeshInstance3D.new()
	head.name = "Hoop"
	head.mesh = build_head()
	shaft = MeshInstance3D.new()
	shaft.name = "Shaft"
	var pole := CylinderMesh.new()
	pole.top_radius = 0.012
	pole.bottom_radius = 0.018
	pole.height = 1.0
	pole.radial_segments = 8
	var carbon := StandardMaterial3D.new()
	carbon.albedo_color = Color("#384a43")
	carbon.metallic = 0.38
	carbon.roughness = 0.27
	pole.material = carbon
	shaft.mesh = pole
	for part: MeshInstance3D in [head,shaft]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)

func place(hand: Vector3, mouth: Vector3, fish_length: float, phase: float) -> void:
	var forward := mouth-hand
	forward.y = 0.0
	forward = forward.normalized() if forward.length_squared()>0.00001 else Vector3.FORWARD
	var side := forward.cross(Vector3.UP)
	size_factor = clampf((fish_length+0.18)/(2.0*LENGTH),0.89,1.75)
	# Come in from the left, pass below the fish, then bring the rim up.
	var sweep := smoothstep(0.03,0.55,phase)
	var lift := smoothstep(0.57,0.97,phase)
	var centre := mouth+forward*minf(fish_length*0.34,LENGTH*size_factor*0.6)-side*((1.0-sweep)*0.86)
	centre.y = lerpf(0.40,mouth.y-0.16*size_factor,smoothstep(0.0,0.37,phase))+lift*0.39*size_factor
	var pitch := lerpf(-0.35,0.04,lift)
	var basis_head := Basis(side,Vector3.UP,-forward)*Basis(Vector3.RIGHT,pitch)
	head.global_transform = Transform3D(basis_head.scaled(Vector3.ONE*size_factor),centre)
	var socket := centre+basis_head.z*(LENGTH*size_factor)
	var axis := socket-hand
	var reach := axis.length()
	var along := axis.normalized()
	var base := hand-along*0.16
	var pose := Basis(Quaternion(Vector3.UP,along))
	pose.y *= reach+0.16
	shaft.global_transform = Transform3D(pose,(base+socket)*0.5)
	show()
