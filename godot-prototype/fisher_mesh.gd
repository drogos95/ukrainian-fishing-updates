extends RefCounted
# Original river angler. Build a single indexed surface in the rig's rest
# space once. The renderer skins it with the same joints that drive the rod.
const SHELL := Color("#ca7225")
const GOLD := Color("#f1ad47")
const VEST := Color("#28494b")
const DARK := Color("#172b31")
const CLOTH := Color("#455859")
const BOOT := Color("#302e27")
const LEATHER := Color("#654935")
const SKIN := Color("#b97d56")
var joints: Dictionary
var rig: Skeleton3D
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var indices := PackedInt32Array()

func triangle(a: int,b: int,c: int) -> void:
	indices.push_back(a)
	indices.push_back(b)
	indices.push_back(c)
	var normal: Vector3 = (vertices[c]-vertices[a]).cross(vertices[b]-vertices[a])
	normals[a] += normal
	normals[b] += normal
	normals[c] += normal

# Rows are height, X and Z radii, optional fore/aft shift and optional
# weight of the neighbouring joint. Rounded rectangles use power < 1.
func loft(label: String, at: Vector3, tint: Color, rows: Array, sides: int = 12, power: float = 1.0, other: String = "") -> void:
	var start: int = vertices.size()
	var bone: int = rig.find_bone(label)
	var second: int = rig.find_bone(other) if not other.is_empty() else bone
	var center: Vector3 = Vector3(joints[label])+at
	for row in rows:
		var blend: float = row[4] if row.size()>4 else 0.0
		var z: float = row[3] if row.size()>3 else 0.0
		for k in range(sides):
			var angle: float = TAU*float(k)/sides
			var x: float = cos(angle)
			var f: float = sin(angle)
			var p := Vector3(row[1]*signf(x)*pow(absf(x),power),row[0],z+row[2]*signf(f)*pow(absf(f),power))
			vertices.append(center+p)
			normals.append(Vector3.ZERO)
			colors.append(tint.srgb_to_linear())
			bones.append_array(PackedInt32Array([bone,second,0,0]))
			weights.append_array(PackedFloat32Array([1.0-blend,blend,0.0,0.0]))
	for row in range(rows.size()-1):
		var first: int = start+row*sides
		for k in range(sides):
			var a: int = first+k
			var b: int = first+(k+1)%sides
			triangle(a,b,a+sides)
			triangle(b,b+sides,a+sides)
	var top: int = vertices.size()-sides
	for k in range(1,sides-1):
		triangle(start,start+k+1,start+k)
		triangle(top,top+k,top+k+1)

func pad(label: String,at: Vector3,half: Vector3,tint: Color,power: float = 0.46) -> void:
	loft(label,at,tint,[[-half.y,half.x*0.72,half.z*0.74],[-half.y*0.72,half.x,half.z],[half.y*0.66,half.x,half.z],[half.y,half.x*0.78,half.z*0.8]],12,power)

# A tapered sweep in the joint's rest frame. When a second centreline
# is present, it supplies the relaxed pose of this digit in the same skin.
var relaxed: Dictionary = {}
var hand_shapes: Array[Array] = []
const HAIR := Color("#493329")
const SEAM := Color("#162b2d")
const METAL := Color("#a5aba0")
const LINING := Color("#9d481e")

func sweep(label: String, path: Array, radius: float, axis: Vector3, tint: Color, opened: Array = [], count: int = 6) -> void:
	var first: int = vertices.size()
	var joint: int = rig.find_bone(label)
	var base: Vector3 = joints[label]
	var cloth: Color = tint.srgb_to_linear()
	for i in range(path.size()):
		var left: int = maxi(0,i-1)
		var right: int = mini(path.size()-1,i+1)
		var tangent: Vector3 = (path[right]-path[left]).normalized()
		var u: Vector3 = axis.slide(tangent).normalized()
		var v: Vector3 = u.cross(tangent)
		var u2 := Vector3.ZERO
		var v2 := Vector3.ZERO
		if not opened.is_empty():
			var relaxed_tangent: Vector3 = (opened[right]-opened[left]).normalized()
			u2 = axis.slide(relaxed_tangent).normalized()
			v2 = u2.cross(relaxed_tangent)
		var width: float = radius
		if not opened.is_empty():
			width *= 0.60 if i==path.size()-1 else (0.87 if i==path.size()-2 else 1.0)
		for k in range(count):
			var a: float = TAU*float(k)/count
			var dx: float = width*cos(a)
			var dy: float = width*sin(a)
			if not opened.is_empty():
				relaxed[vertices.size()] = base+opened[i]+u2*dx+v2*dy
			vertices.append(base+path[i]+u*dx+v*dy)
			normals.append(Vector3.ZERO)
			colors.append(cloth)
			bones.append_array(PackedInt32Array([joint,0,0,0]))
			weights.append_array(PackedFloat32Array([1.0,0.0,0.0,0.0]))
		if i==0:
			continue
		for k in range(count):
			var a: int = first+(i-1)*count+k
			var b: int = first+(i-1)*count+(k+1)%count
			triangle(a,b,a+count)
			triangle(b,b+count,a+count)
	var last: int = vertices.size()-count
	for k in range(1,count-1):
		triangle(first,first+k+1,first+k)
		triangle(last,last+k,last+k+1)

func head_and_cap() -> void:
	loft("neck",Vector3.ZERO,SKIN,[[-0.063,0.066,0.064],[0.08,0.066,0.064]])
	loft("head",Vector3.ZERO,SKIN,[[-0.129,0.036,0.042,-0.057],[-0.106,0.063,0.071,-0.032],[-0.076,0.077,0.086,-0.021],[-0.038,0.088,0.104,-0.007],[0.004,0.09,0.103,-0.002],[0.05,0.089,0.108],[0.108,0.063,0.075]],20,0.88)
	# Short beard and stubble follow the jaw. The nose projects clear of
	# the bridge between the two dark polarised lenses.
	loft("head",Vector3.ZERO,HAIR,[[-0.139,0.034,0.04,-0.065],[-0.116,0.061,0.061,-0.051],[-0.087,0.078,0.079,-0.029],[-0.064,0.081,0.076,-0.018]],18,0.82)
	loft("head",Vector3(0,0,-0.103),SKIN,[[-0.064,0.011,0.01,-0.008],[-0.055,0.017,0.017,-0.013],[-0.043,0.011,0.016,-0.014],[0.003,0.008,0.01,0.003]],10)
	pad("head",Vector3(0,-0.083,-0.109),Vector3(0.026,0.004,0.005),Color("#733f33"))
	pad("head",Vector3(0,-0.004,-0.108),Vector3(0.016,0.004,0.005),DARK)
	for side in [-1,1]:
		pad("head",Vector3(0.087*side,-0.031,0.001),Vector3(0.014,0.028,0.018),SKIN,1.0)
		pad("head",Vector3(0.097*side,-0.031,0.001),Vector3(0.005,0.015,0.01),Color("#9c593b"),1.0)
		sweep("head",[Vector3(0.002*side,-0.068,-0.11),Vector3(0.017*side,-0.071,-0.108),Vector3(0.032*side,-0.082,-0.1)],0.007,Vector3.BACK,HAIR)
		sweep("head",[Vector3(0.076*side,-0.075,-0.041),Vector3(0.081*side,-0.045,-0.037),Vector3(0.083*side,0.018,-0.033)],0.009,Vector3.BACK,HAIR)
		pad("head",Vector3(0.043*side,-0.011,-0.096),Vector3(0.037,0.024,0.013),SEAM,0.75)
		pad("head",Vector3(0.043*side,-0.012,-0.103),Vector3(0.032,0.019,0.009),Color("#284657"),0.74)
		sweep("head",[Vector3(0.067*side,0.002,-0.098),Vector3(0.089*side,0.002,-0.064),Vector3(0.095*side,0.0,0.013)],0.004,Vector3.UP,DARK)
		sweep("head",[Vector3(0.016*side,0.017,-0.107),Vector3(0.041*side,0.02,-0.101),Vector3(0.063*side,0.015,-0.083)],0.004,Vector3.UP,HAIR)
	pad("head",Vector3(0,0,0.053),Vector3(0.087,0.075,0.06),HAIR,1.0)
	loft("head",Vector3.ZERO,VEST,[[0.017,0.102,0.119],[0.062,0.101,0.119],[0.105,0.083,0.098],[0.132,0.044,0.05],[0.137,0.01,0.011]],18)
	loft("head",Vector3.ZERO,DARK,[[0.017,0.104,0.122],[0.029,0.103,0.122]],18)
	pad("head",Vector3(0,0.028,-0.114),Vector3(0.101,0.007,0.082),DARK,0.95)
	pad("head",Vector3(0,0.042,0.118),Vector3(0.042,0.008,0.006),LEATHER)
	pad("head",Vector3(0.018,0.042,0.125),Vector3(0.008,0.009,0.002),METAL)
	pad("head",Vector3(0,0.137,0),Vector3(0.01,0.005,0.01),SEAM)
	pad("head",Vector3(0,0.071,-0.115),Vector3(0.032,0.017,0.006),LEATHER)
	# Stitched cap panels, small contrasting fish badge.
	for side in [-1,1]:
		sweep("head",[Vector3(0,0.138,0),Vector3(0.034*side,0.124,0.049),Vector3(0.062*side,0.086,0.085),Vector3(0.073*side,0.029,0.085)],0.0023,Vector3.RIGHT,DARK)
		sweep("head",[Vector3(-0.02,0.071,-0.123),Vector3(-0.003,0.071+0.006*side,-0.123),Vector3(0.012,0.071,-0.123),Vector3(0.02,0.071+0.006*side,-0.123)],0.002,Vector3.BACK,GOLD)

func details() -> void:
	# Raised piping around the storm collar, webbing and pack loop.
	loft("chest",Vector3.ZERO,LINING,[[0.073,0.145,0.126,0.03],[0.083,0.142,0.122,0.03]],16)
	sweep("chest",[Vector3(-0.062,0.009,0.206),Vector3(-0.044,0.048,0.215),Vector3(0,0.055,0.215),Vector3(0.044,0.048,0.215),Vector3(0.062,0.009,0.206)],0.009,Vector3.BACK,LEATHER)
	pad("chest",Vector3(0,-0.149,-0.15),Vector3(0.009,0.18,0.01),DARK)
	pad("chest",Vector3(0,-0.062,-0.163),Vector3(0.007,0.015,0.004),METAL)
	for side in [-1,1]:
		pad("chest",Vector3(0.113*side,-0.13,0.294),Vector3(0.011,0.012,0.003),DARK)
		pad("chest",Vector3(0.087*side,-0.211,-0.193),Vector3(0.008,0.008,0.003),METAL)
		pad("chest",Vector3(0.116*side,-0.096,-0.153),Vector3(0.022,0.02,0.008),LEATHER)
		pad("chest",Vector3(0.116*side,-0.096,-0.162),Vector3(0.013,0.01,0.004),METAL)
		sweep("chest",[Vector3(0.108*side,-0.118,0.281),Vector3(0.088*side,-0.139,0.283),Vector3(0,-0.142,0.283)],0.003,Vector3.BACK,DARK)
		sweep("chest",[Vector3(0,-0.175,0.296),Vector3(0.063*side,-0.175,0.296),Vector3(0.092*side,-0.19,0.289),Vector3(0.093*side,-0.249,0.288)],0.003,Vector3.BACK,SEAM)
	# Slim flask on the right of the pack, with retention band.
	loft("chest",Vector3(0.173,-0.21,0.173),METAL,[[-0.073,0.031,0.031],[0.07,0.031,0.031],[0.087,0.021,0.021]],10)
	loft("chest",Vector3(0.173,-0.21,0.173),DARK,[[0.084,0.024,0.024],[0.103,0.024,0.024]],10)
	loft("chest",Vector3(0.173,-0.21,0.173),VEST,[[-0.078,0.032,0.032],[0.003,0.034,0.034]],10)

func limb_details(side: String) -> void:
	var s: float = -1.0 if side=="left" else 1.0
	var upper := side+"_upper_arm"
	var lower := side+"_forearm"
	var thigh := side+"_thigh"
	loft(upper,Vector3.ZERO,LINING,[[-0.333,0.059,0.061],[-0.302,0.069,0.07],[-0.294,0.065,0.066]],10)
	loft(lower,Vector3.ZERO,LINING,[[-0.23,0.054,0.052],[-0.216,0.059,0.06],[-0.206,0.055,0.053]],10)
	loft(lower,Vector3.ZERO,LEATHER,[[-0.28,0.046,0.044],[-0.269,0.049,0.049]],12)
	loft(lower,Vector3.ZERO,GOLD,[[-0.203,0.058,0.059],[-0.197,0.059,0.061]],12)
	pad(thigh,Vector3(0.085*s,-0.219,0),Vector3(0.034,0.079,0.076),VEST)
	pad(thigh,Vector3(0.116*s,-0.161,0),Vector3(0.009,0.026,0.077),CLOTH)
	pad(thigh,Vector3(0.126*s,-0.169,0),Vector3(0.004,0.009,0.01),DARK)
	pad(thigh,Vector3(0,-0.402,-0.077),Vector3(0.069,0.076,0.024),DARK)
	loft(side+"_shin",Vector3.ZERO,DARK,[[-0.174,0.093,0.097],[-0.162,0.093,0.098]],12)
	pad(side+"_foot",Vector3(0,-0.002,-0.151),Vector3(0.069,0.043,0.06),Color("#393c35"))
	pad(side+"_foot",Vector3(0,-0.026,-0.068),Vector3(0.072,0.008,0.146),LEATHER)

# Each digit follows three articulated segments, with a rounded terminal
# ring. The right grip runs down the rod (+X), the left across the knob
# (+Z). The wrist remains at the actual attachment on the imported model.
func finger_path(left: bool, finger: int, opening: float) -> Array:
	var lengths := Vector3(0.032,0.022,0.016) if not left else Vector3(0.029,0.022,0.017)
	var scale_factor: float = [0.98,1.0,0.95,0.85][finger]
	var axis: Vector3 = Vector3.BACK if left else Vector3.RIGHT
	var radial: Vector3 = Vector3.RIGHT if left else Vector3.BACK
	var spread: float = (0.004 if left else 0.032)-finger*0.0195
	var root := axis*spread+radial*(0.024 if left else 0.031)+Vector3.UP*(0.009 if left else -0.006)
	var angles: Vector3 = Vector3(0.35,1.64,2.65) if left else Vector3(0.99,1.96,2.85)
	angles -= Vector3(0.25,0.72,0.98)*opening
	var points: Array = [root+Vector3.UP*0.011,root]
	for j in range(3):
		var direction: Vector3 = Vector3.DOWN*cos(angles[j])-radial*sin(angles[j])
		var segment: Vector3 = direction*lengths[j]*scale_factor
		segment += axis*((1.5-finger)*opening*0.0016)
		if j==2:
			points.append(root+segment*0.76)
		root += segment
		points.append(root)
	return points

func hand(left: bool) -> void:
	var label: String = "left_hand" if left else "right_hand"
	if left:
		pad(label,Vector3(0,0.026,-0.029),Vector3(0.033,0.015,0.041),LEATHER,0.76)
		pad(label,Vector3(-0.019,0.027,-0.029),Vector3(0.022,0.018,0.035),BOOT,0.76)
	else:
		pad(label,Vector3(-0.003,0.009,0.031),Vector3(0.047,0.025,0.015),LEATHER,0.72)
		pad(label,Vector3(-0.012,0.007,0.045),Vector3(0.031,0.019,0.005),BOOT)
	# Only the digits deform relative to their wrist. All of the hand and
	# clothing geometry belongs to one surface with the original 19 binds.
	relaxed.clear()
	var first := indices.size()
	var axis: Vector3 = Vector3.BACK if left else Vector3.RIGHT
	for i in range(4):
		var width: float = 0.0094-i*0.00045
		var rest := finger_path(left,i,0.0)
		var open := finger_path(left,i,1.0 if left else 0.45)
		sweep(label,rest,width,axis,SKIN,open,7)
	var thumb: Array
	var released: Array
	if left:
		thumb = [Vector3(-0.029,0.023,-0.028),Vector3(-0.03,0.019,-0.01),Vector3(-0.015,0.017,0.003),Vector3(0.002,0.016,0.004),Vector3(0.01,0.014,0.003)]
		released = [thumb[0],thumb[1],Vector3(-0.02,0.016,0.008),Vector3(-0.01,0.017,0.021),Vector3(-0.006,0.016,0.027)]
	else:
		thumb = [Vector3(-0.031,0.019,0.03),Vector3(-0.022,0.031,0.019),Vector3(-0.003,0.03,-0.002),Vector3(0.017,0.025,-0.016),Vector3(0.025,0.02,-0.019)]
		released = [thumb[0],thumb[1],Vector3(-0.002,0.036,0.002),Vector3(0.021,0.034,-0.005),Vector3(0.029,0.033,-0.007)]
	sweep(label,thumb,0.011,Vector3.UP,SKIN,released,8)
	hand_shapes.append([first,indices.size(),relaxed.duplicate()])

func finger_shape(data: Array) -> Array:
	var alternate: Dictionary = data[2]
	# Compatibility renderer packs normals as unit directions. Give both
	# shapes absolute positions and unit normals, even outside the hands.
	var positions := vertices.duplicate()
	var directions := normals.duplicate()
	for i in alternate:
		positions[i] = alternate[i]
		directions[i] = Vector3.ZERO
	for offset in range(data[0],data[1],3):
		var a := indices[offset]
		var b := indices[offset+1]
		var c := indices[offset+2]
		var n: Vector3 = (alternate[c]-alternate[a]).cross(alternate[b]-alternate[a])
		directions[a] += n
		directions[b] += n
		directions[c] += n
	for i in alternate:
		directions[i] = directions[i].normalized()
	var result: Array = []
	result.resize(Mesh.ARRAY_MAX)
	result[Mesh.ARRAY_VERTEX] = positions
	result[Mesh.ARRAY_NORMAL] = directions
	return result

func outfit() -> void:
	loft("pelvis",Vector3.ZERO,CLOTH,[[-0.09,0.143,0.098],[-0.02,0.193,0.13],[0.085,0.18,0.124]])
	loft("pelvis",Vector3.ZERO,SHELL,[[-0.01,0.195,0.137],[0.05,0.193,0.136],[0.14,0.18,0.12,0,0.36],[0.28,0.192,0.134,0,0.8],[0.46,0.211,0.127,0,1.0],[0.512,0.084,0.073,0,1.0]],16,0.88,"chest")
	loft("pelvis",Vector3.ZERO,DARK,[[0.03,0.201,0.144],[0.078,0.197,0.14,0,0.112]],16,0.88,"chest")
	loft("chest",Vector3.ZERO,VEST,[[-0.35,0.192,0.143],[-0.29,0.198,0.15],[-0.16,0.215,0.161],[-0.04,0.225,0.15],[0.023,0.182,0.122],[0.049,0.094,0.099]],16,0.88)
	loft("chest",Vector3.ZERO,SHELL,[[0.0,0.117,0.129,0.035],[0.03,0.161,0.142,0.046],[0.086,0.134,0.112,0.03],[0.093,0.09,0.095,0.03]])
	# Canvas day pack, gusset, flap, webbing and embroidered flag.
	pad("chest",Vector3(0,-0.145,0.157),Vector3(0.162,0.186,0.089),DARK)
	pad("chest",Vector3(0,-0.136,0.191),Vector3(0.15,0.166,0.085),Color("#596543"))
	pad("chest",Vector3(0,-0.213,0.268),Vector3(0.107,0.068,0.028),Color("#788057"))
	pad("chest",Vector3(0,-0.057,0.26),Vector3(0.151,0.07,0.03),Color("#878e60"))
	for sign_x in [-1,1]:
		pad("chest",Vector3(0.114*sign_x,-0.144,0.277),Vector3(0.012,0.128,0.01),DARK)
		pad("chest",Vector3(0.114*sign_x,-0.129,0.288),Vector3(0.017,0.02,0.006),Color("#979677"))
		pad("chest",Vector3(0.128*sign_x,-0.075,0),Vector3(0.026,0.127,0.15),DARK)
		pad("chest",Vector3(0.092*sign_x,-0.243,-0.152),Vector3(0.077,0.071,0.036),CLOTH)
		pad("chest",Vector3(0.092*sign_x,-0.2,-0.179),Vector3(0.077,0.021,0.014),VEST)
	pad("chest",Vector3(0,-0.052,0.293),Vector3(0.045,0.015,0.003),Color("#247ed3"))
	pad("chest",Vector3(0,-0.082,0.293),Vector3(0.045,0.015,0.003),Color("#ffd64b"))
	head_and_cap()
	details()
	for side in ["left","right"]:
		var upper: String = side+"_upper_arm"
		var lower: String = side+"_forearm"
		loft(upper,Vector3.ZERO,SHELL,[[-0.373,0.038,0.04],[-0.32,0.066,0.067],[-0.132,0.076,0.079],[-0.032,0.081,0.083],[0.035,0.059,0.055],[0.049,0.022,0.024]])
		loft(upper,Vector3.ZERO,GOLD,[[-0.16,0.078,0.08],[-0.137,0.078,0.082]])
		loft(lower,Vector3.ZERO,SHELL,[[-0.267,0.046,0.047],[-0.213,0.056,0.055],[-0.082,0.064,0.068],[0.008,0.065,0.066],[0.044,0.042,0.041]])
		loft(lower,Vector3.ZERO,DARK,[[-0.286,0.041,0.04],[-0.24,0.055,0.053]])
		limb_details(side)
		loft(side+"_thigh",Vector3.ZERO,CLOTH,[[-0.504,0.051,0.056],[-0.445,0.081,0.092],[-0.329,0.083,0.094],[-0.135,0.101,0.118],[-0.038,0.103,0.12],[0.057,0.078,0.09]])
		var shin: String = side+"_shin"
		loft(shin,Vector3.ZERO,CLOTH,[[-0.39,0.057,0.059],[-0.2,0.084,0.09],[-0.108,0.08,0.085],[0.038,0.076,0.078]])
		loft(shin,Vector3.ZERO,BOOT,[[-0.442,0.065,0.075],[-0.35,0.064,0.074],[-0.178,0.09,0.095],[-0.167,0.085,0.092]])
		loft(shin,Vector3.ZERO,LEATHER,[[-0.218,0.089,0.095],[-0.198,0.092,0.098]])
		pad(side+"_foot",Vector3(0,0.008,-0.063),Vector3(0.068,0.052,0.141),BOOT)
		pad(side+"_foot",Vector3(0,-0.042,-0.068),Vector3(0.071,0.014,0.148),DARK)

const FisherRig = preload("res://fisher_skeleton.gd")

func build(skeleton: FisherRig, rest: Dictionary) -> MeshInstance3D:
	rig = skeleton
	joints = rest
	outfit()
	hand(true)
	hand(false)
	for i in range(normals.size()):
		normals[i] = normals[i].normalized()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.87
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_blend_shape("ReleaseKnob")
	mesh.add_blend_shape("RelaxGrip")
	var shapes: Array[Array] = [finger_shape(hand_shapes[0]),finger_shape(hand_shapes[1])]
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,shapes)
	mesh.surface_set_material(0,material)
	var skin := Skin.new()
	for i in range(rig.get_bone_count()):
		skin.add_bind(i,rig.get_bone_global_rest(i).affine_inverse())
	var model := MeshInstance3D.new()
	model.name = "RiverAngler"
	model.mesh = mesh
	model.skin = skin
	model.skeleton = NodePath("..")
	model.extra_cull_margin = 0.9
	rig.add_child(model)
	skeleton.hand_model = model
	return model
