extends MeshInstance3D
# Local origin is the hook. Profiles and length-at-mass are visual estimates
# for the Ros catalogue, independent of the forces at the end of the line.
const SIDES := 14
const BANDS := 24
const SKIN := """shader_type spatial;
render_mode cull_disabled;
uniform float length_m = 1.0;
uniform float phase = 0.0;
uniform float amplitude = 0.0;
void vertex() {
	float t = clamp(VERTEX.x / length_m, 0.0, 1.0);
	float a = phase - t * 5.4;
	float gradient = amplitude * t * (2.0 * sin(a) - 5.4 * t * cos(a));
	VERTEX.z += length_m * amplitude * t * t * sin(a);
	NORMAL = normalize(vec3(NORMAL.x - NORMAL.z * gradient, NORMAL.yz));
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.28;
	SPECULAR = 0.52;
}
"""
var length_m: float
var skin_material: ShaderMaterial
var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()

func _point(p: Vector3, tint: Color) -> int:
	_vertices.append(p * length_m)
	_colors.append(tint)
	_normals.append(Vector3.ZERO)
	return _vertices.size() - 1

func _triangle(a: int, b: int, c: int) -> void:
	_indices.append(a)
	_indices.append(b)
	_indices.append(c)
	var n: Vector3 = (_vertices[c]-_vertices[a]).cross(_vertices[b]-_vertices[a])
	_normals[a] += n
	_normals[b] += n
	_normals[c] += n

func _fin(base: Vector3, tips: Array[Vector3], tint: Color) -> void:
	var root: int = _point(base, tint.darkened(0.32))
	for tip in tips:
		var i: int = _point(tip, tint)
		if i > root + 1:
			_triangle(root, i - 1, i)

func build(species_id: int, mass_kg: float) -> void:
	var pike: bool = species_id == 7
	var cat: bool = species_id == 9
	var perch: bool = species_id in [2,8]
	var carp: bool = species_id in [3,4]
	var deep: bool = species_id in [0,3,6,11,28,32]
	var slender: bool = species_id in [7,8,9,24,29,47]
	var h: float = 0.077 if slender else (0.162 if deep else 0.122)
	var w: float = 0.09 if cat else (0.057 if slender else (0.088 if carp else 0.069))
	var back := Color("#344c48")
	var side := Color("#b3bfb8")
	var fin := Color("#a69775")
	if carp:
		back = Color("#47442b")
		side = Color("#ca9e53") if species_id == 3 else Color("#8d8a46")
		fin = Color("#a16a38")
	elif perch:
		back = Color("#303e24")
		side = Color("#9eab53") if species_id == 2 else Color("#a4ad91")
		fin = Color("#db5d24") if species_id == 2 else Color("#84876f")
	elif pike:
		back = Color("#35442b")
		side = Color("#848e44")
		fin = Color("#ad7f41")
	elif cat:
		back = Color("#2c3331")
		side = Color("#655d4d")
		fin = Color("#675845")
	elif species_id in [1,5]:
		fin = Color("#c75b36")
	length_m = clampf(pow(maxf(0.002, mass_kg), 1.0/3.0) * (0.52 if slender else (0.365 if deep else 0.414)), 0.055, 2.3)
	var nose: int = _point(Vector3.ZERO, side.darkened(0.35))
	var end_x: float = 0.9 if cat else 0.825
	for i in range(BANDS+1):
		var t: float = float(i) / BANDS
		var x: float = end_x*t
		var girth: float = 0.235 + 0.78 * sin(PI * pow(t, 0.8))
		var width: float = girth * w
		if cat:
			width = w * (0.22 + 0.78 * smoothstep(0.0, 0.12, t)) * (1.0 - 0.86 * smoothstep(0.18, 1.0, t))
		if pike:
			girth *= 0.42 + 0.58 * smoothstep(0.14, 0.39, t)
		var arch: float = (0.025 if deep else 0.009) * sin(PI*t)
		for j in range(SIDES):
			var angle: float = TAU * j / SIDES
			var y: float = cos(angle)
			var tint: Color = side.lerp(back, smoothstep(0.0, 0.91, y))
			tint = tint.lerp(Color("#e6dec3"), smoothstep(0.16, 0.97, -y))
			if perch and i > 5 and i % 3 == 1:
				tint = tint.lerp(back, 0.9 * smoothstep(-0.4, 0.55, y))
			if pike and i > 6 and (i + mini(j,SIDES-j)*2) % 5 == 0:
				tint = tint.lerp(Color("#d9cc7a"), 0.69)
			_point(Vector3(x, arch + y*h*girth, sin(angle)*width), tint)
		for j in range(SIDES):
			var a: int = 1 + i*SIDES + j
			var b: int = 1 + i*SIDES + (j+1)%SIDES
			if i == 0:
				_triangle(nose, a, b)
			else:
				_triangle(a-SIDES, a, b-SIDES)
				_triangle(b-SIDES, a, b)
	var cap: int = _point(Vector3(end_x,0,0),fin)
	for j in range(SIDES):
		_triangle(cap, cap-SIDES+(j+1)%SIDES, cap-SIDES+j)
	# Forked caudal fin, rear-set dorsal on pike and low rounded tail on catfish.
	var tail: float = 0.075 if cat else (0.11 if slender else 0.138)
	for s: float in [-1.0,1.0]:
		_fin(Vector3(end_x-0.03,0,0), [Vector3(end_x,0.32*tail*s,0), Vector3(0.982,tail*s,0), Vector3(1.0,0.84*tail*s,0), Vector3(1.0 if cat else 0.916,0,0)], fin)
		_fin(Vector3(0.21,-h*0.18,s*w*0.52), [Vector3(0.27,-h*0.35,s*w),Vector3(0.395,-h*0.83,s*w*1.83),Vector3(0.32,-h*0.66,s*w*1.66)],fin)
		if cat:
			_fin(Vector3(0.028,0,s*w*0.39), [Vector3(0.035,0.007,s*w*0.46),Vector3(0.12,-0.018,s*0.14),Vector3(0.2,-0.07,s*0.165)],back)
		var eye: Vector3 = _vertices[1+4*SIDES+3]/length_m
		eye.z *= s * 1.03
		var pupil: int = _point(eye + Vector3(0,0,s*0.006),Color("#101510"))
		for k in range(10):
			var angle: float = TAU*k/10.0
			_point(eye+Vector3(cos(angle),sin(angle),0)*0.017,Color("#d7b458"))
		for k in range(10):
			_triangle(pupil,pupil+1+k,pupil+1+(k+1)%10)
	var dx: float = 0.61 if pike else 0.285
	var height: float = h * (1.87 if perch else (1.25 if cat else 1.55))
	_fin(Vector3(dx,h*0.45,0), [Vector3(dx+0.07,height,0),Vector3(dx+0.16,height*0.82,0),Vector3(0.79 if pike else 0.62,h*0.42,0)],back.lightened(0.12))
	_fin(Vector3(0.39 if cat else 0.58,-h*0.27,0), [Vector3(0.65,-h*1.11,0),Vector3(0.89 if cat else 0.755,-h*0.51,0)],fin)
	for i in range(_normals.size()):
		_normals[i] = _normals[i].normalized()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	var body := ArrayMesh.new()
	body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_vertices.clear()
	_normals.clear()
	_colors.clear()
	_indices.clear()
	if skin_material == null:
		skin_material = ShaderMaterial.new()
		skin_material.shader = Shader.new()
		skin_material.shader.code = SKIN
	skin_material.set_shader_parameter("length_m",length_m)
	body.surface_set_material(0,skin_material)
	mesh = body
	extra_cull_margin = length_m * 0.16
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pose(0.0, 0.0)

func pose(elapsed_s: float, effort: float) -> void:
	if skin_material == null:
		return
	var rate: float = clampf(2.25 / sqrt(length_m), 1.6, 5.0)
	skin_material.set_shader_parameter("phase",fposmod(elapsed_s*TAU*rate,TAU))
	skin_material.set_shader_parameter("amplitude",lerpf(0.022,0.145,clampf(effort,0.0,1.0)))
