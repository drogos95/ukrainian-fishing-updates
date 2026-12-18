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

func outfit() -> void:
	loft("pelvis",Vector3.ZERO,CLOTH,[[-0.09,0.143,0.098],[-0.02,0.193,0.13],[0.085,0.18,0.124]])
	loft("pelvis",Vector3.ZERO,SHELL,[[-0.01,0.195,0.137],[0.05,0.193,0.136],[0.14,0.18,0.12,0,0.36],[0.28,0.192,0.134,0,0.8],[0.46,0.211,0.127,0,1.0],[0.512,0.084,0.073,0,1.0]],16,0.88,"chest")
	loft("pelvis",Vector3.ZERO,DARK,[[0.03,0.196,0.141],[0.078,0.19,0.14]])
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
	loft("neck",Vector3.ZERO,SKIN,[[-0.063,0.066,0.064],[0.083,0.066,0.064]])
	loft("head",Vector3.ZERO,SKIN,[[-0.13,0.043,0.056,-0.048],[-0.094,0.074,0.082,-0.027],[-0.025,0.091,0.107,-0.006],[0.048,0.091,0.108],[0.11,0.063,0.075]])
	for side in [-1,1]:
		pad("head",Vector3(0.087*side,-0.03,0.003),Vector3(0.015,0.028,0.018),SKIN,1.0)
		pad("head",Vector3(0.04*side,-0.005,-0.101),Vector3(0.039,0.022,0.013),DARK)
	pad("head",Vector3(0,-0.044,-0.109),Vector3(0.015,0.03,0.019),SKIN)
	pad("head",Vector3(0,0,0.052),Vector3(0.088,0.075,0.061),BOOT,1.0)
	loft("head",Vector3.ZERO,VEST,[[0.017,0.105,0.123],[0.06,0.102,0.121],[0.107,0.084,0.099],[0.13,0.046,0.052],[0.136,0.012,0.012]],16)
	pad("head",Vector3(0,0.022,-0.107),Vector3(0.103,0.009,0.091),DARK,1.0)
	pad("head",Vector3(0,0.04,0.121),Vector3(0.041,0.009,0.006),GOLD)
	for side in ["left","right"]:
		var upper: String = side+"_upper_arm"
		var lower: String = side+"_forearm"
		loft(upper,Vector3.ZERO,SHELL,[[-0.373,0.038,0.04],[-0.32,0.066,0.067],[-0.132,0.076,0.079],[-0.032,0.081,0.083],[0.035,0.059,0.055],[0.049,0.022,0.024]])
		loft(upper,Vector3.ZERO,GOLD,[[-0.16,0.078,0.08],[-0.137,0.078,0.082]])
		loft(lower,Vector3.ZERO,SHELL,[[-0.267,0.046,0.047],[-0.213,0.056,0.055],[-0.082,0.064,0.068],[0.008,0.065,0.066],[0.044,0.042,0.041]])
		loft(lower,Vector3.ZERO,DARK,[[-0.286,0.041,0.04],[-0.24,0.055,0.053]])
		pad(side+"_hand",Vector3.ZERO,Vector3(0.046,0.037,0.034),LEATHER,0.78)
		pad(side+"_hand",Vector3(0.011,0.024,0.013),Vector3(0.035,0.015,0.017),BOOT,0.85)
		loft(side+"_thigh",Vector3.ZERO,CLOTH,[[-0.504,0.051,0.056],[-0.445,0.081,0.092],[-0.329,0.083,0.094],[-0.135,0.101,0.118],[-0.038,0.103,0.12],[0.057,0.078,0.09]])
		var shin: String = side+"_shin"
		loft(shin,Vector3.ZERO,CLOTH,[[-0.39,0.057,0.059],[-0.2,0.084,0.09],[-0.108,0.08,0.085],[0.038,0.076,0.078]])
		loft(shin,Vector3.ZERO,BOOT,[[-0.442,0.065,0.075],[-0.35,0.064,0.074],[-0.178,0.09,0.095],[-0.167,0.085,0.092]])
		loft(shin,Vector3.ZERO,LEATHER,[[-0.218,0.089,0.095],[-0.198,0.092,0.098]])
		pad(side+"_foot",Vector3(0,0.008,-0.063),Vector3(0.068,0.052,0.141),BOOT)
		pad(side+"_foot",Vector3(0,-0.042,-0.068),Vector3(0.071,0.014,0.148),DARK)

func build(skeleton: Skeleton3D, rest: Dictionary) -> MeshInstance3D:
	rig = skeleton
	joints = rest
	outfit()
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
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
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
	return model
