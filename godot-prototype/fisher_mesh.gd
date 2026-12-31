extends RefCounted
# Original river angler. Build a single indexed surface in the rig's rest
# space once. The renderer skins it with the same joints that drive the rod.
const SHELL := Color("#9e5e38")
const GOLD := Color("#c99f65")
const VEST := Color("#304747")
const DARK := Color("#1c3034")
const CLOTH := Color("#435254")
const BOOT := Color("#37362e")
const LEATHER := Color("#654935")
const SKIN := Color("#c38c69")
const LENS := Color("#243e48")
const TAILORING := """shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D weave : filter_linear_mipmap, repeat_enable;
void vertex() {
	// The cuffs and load-bearing straps remain pinned. Rest-space alpha
	// marks the loose shell between seams, including the hood and waist.
	if (UV2.y<0.5 && COLOR.a<0.999) {
		float gust = sin(TIME*2.29+UV.y*1.83+UV.x)+0.44*sin(TIME*3.51-UV.x*2.1);
		VERTEX += NORMAL*((1.0-COLOR.a)*0.0028*gust);
	}
}
void fragment() {
	// Material identifiers are constant over each piece of the indexed skin.
	float kind = UV2.y;
	bool textile = kind < 0.5;
	bool skin = kind > 0.5 && kind < 1.5;
	bool glass = kind > 2.5 && kind < 3.5;
	bool metal = kind > 3.5;
	vec3 cloth = texture(weave,UV).rgb;
	float grain = cloth.r-0.5;
	float variation = textile ? 0.23 : (skin ? 0.065 : 0.09);
	vec3 pigment = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		pigment = pow(pigment,vec3(2.2));
	}
	ALBEDO = pigment*(1.0+variation*grain);
	float grazing = 1.0-clamp(dot(NORMAL,VIEW),0.0,1.0);
	if (skin) {
		float pore = dot(cloth.gb-0.5,vec2(0.04,-0.028));
		ALBEDO += vec3(0.062,0.017,0.006)*grazing + vec3(0.46,0.25,0.17)*pore;
		NORMAL = normalize(NORMAL + vec3(0.044*(cloth.gb-0.5),0.0));
	}
	if (glass) {
		vec3 refl = reflect(-VIEW,NORMAL);
		float sky = smoothstep(-0.16,0.22,refl.y);
		ALBEDO += vec3(0.075,0.16,0.22)*(sky+0.6*grazing);
	}
	if (textile) {
		// Twill shadow at mid distance and a woven surface close up.
		vec2 broad = texture(weave,UV*0.048).rg-0.5;
		float bias = sin(UV.y*9.1+sin(UV.x*3.8)*1.7+broad.y*0.8);
		float ripple = smoothstep(0.45,1.0,bias);
		float drape = (1.0-COLOR.a)*(1.0-smoothstep(0.06,0.34,fwidth(UV.y)));
		// Warped cross-grain and interrupted twin stitched seams remain
		// attached to the cloth as the shoulders turn through a cast.
		float pitch = UV.y*5.0+0.19*broad.y;
		float thread = abs(fract(pitch)-0.5);
		float seam = (1.0-smoothstep(0.01,0.064,abs(thread-0.085)))*(1.0-smoothstep(0.03,0.14,fwidth(pitch)));
		float stitches = 0.5+0.5*sin(102.0*UV.x+0.35*grain);
		ALBEDO *= 1.0+0.23*broad.x-0.21*ripple*drape+(0.19*stitches-0.046)*seam;
		ALBEDO += vec3(0.026,0.022,0.016)*grazing*(0.55+0.45*cloth.r);
		NORMAL = normalize(NORMAL+vec3(cloth.gb-0.5,0.0)*0.13+vec3(broad*0.092,0.0));
	}
	ROUGHNESS = clamp(UV2.x+grain*(textile ? 0.14 : 0.035),0.08,1.0);
	SPECULAR = glass ? 0.72 : (skin ? 0.32 : 0.4);
	METALLIC = metal ? 0.84 : (glass ? 0.42 : 0.0);
	RIM = textile ? 0.16 : (skin ? 0.12 : 0.02);
	RIM_TINT = 0.72;
}
"""
var uvs := PackedVector2Array()
var surfaces := PackedVector2Array()
var joints: Dictionary
var rig: Skeleton3D
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var indices := PackedInt32Array()

# UVs are established in rest space before any skeletal deformation.
# The same single surface carries cloth, skin, leather, glass and metal.
func textile_uv(p: Vector3, tint: Color) -> void:
	var info := Vector2(0.81,0.0)
	if tint==SKIN:
		info = Vector2(0.56,1.0)
	elif tint==LEATHER or tint==BOOT or tint==HAIR:
		info = Vector2(0.65,2.0)
	elif tint==LENS:
		info = Vector2(0.13,3.0)
	elif tint==METAL:
		info = Vector2(0.28,4.0)
	uvs.append(Vector2(p.x+0.62*p.z,p.y-0.3*p.z)*7.5)
	surfaces.append(info)

# A small tile of staggered warp and weft with fibre variation. The
# mip chain removes unresolved threads behind the chase camera.
static func fabric() -> ImageTexture:
	var data := Image.create(64,64,false,Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 83168
	for x in range(64):
		for y in range(64):
			var warp: float = sin(TAU*x/4.0)
			var weft: float = sin(TAU*y/4.0)
			var thread: float = warp if ((x>>2)+(y>>2))%2==0 else weft
			var shade: float = 0.5+0.21*thread+0.07*warp*weft+rng.randf_range(-0.16,0.16)
			data.set_pixel(x,y,Color(shade,0.5+0.41*warp,0.5+0.41*weft))
	data.generate_mipmaps()
	return ImageTexture.create_from_image(data)

func triangle(a: int,b: int,c: int) -> void:
	indices.push_back(a)
	indices.push_back(b)
	indices.push_back(c)
	var normal: Vector3 = (vertices[c]-vertices[a]).cross(vertices[b]-vertices[a])
	normals[a] += normal
	normals[b] += normal
	normals[c] += normal

# Height, X/Z radii, then optional fore/aft shift, adjacent bone weight,
# oblique fold amplitude and shading. Rounded rectangles use power < 1.
# Cloth is shaped and tinted once, without per-frame noise or extra passes.
func loft(label: String, at: Vector3, tint: Color, rows: Array, sides: int = 12, power: float = 1.0, other: String = "") -> void:
	var start: int = vertices.size()
	var bone: int = rig.find_bone(label)
	var second: int = rig.find_bone(other) if not other.is_empty() else bone
	var center: Vector3 = Vector3(joints[label])+at
	var axis_shift := Vector3.ZERO
	if (label.ends_with("_thigh") and other.ends_with("_shin")) or (label.ends_with("_shin") and other.ends_with("_foot")):
		# The rest hips, knees and ankles are slightly offset in X and Z.
		axis_shift = Vector3(joints[other])-Vector3(joints[label])
		axis_shift.y = 0.0
	for row in rows:
		var blend: float = row[4] if row.size()>4 else 0.0
		var z: float = row[3] if row.size()>3 else 0.0
		var crease: float = row[5] if row.size()>5 else 0.0
		var tone: float = row[6] if row.size()>6 else 1.0
		var bearing: float = -1.0 if label.begins_with("left") else 1.0
		for k in range(sides):
			var angle: float = TAU*float(k)/sides
			var x: float = cos(angle)
			var f: float = sin(angle)
			var p := Vector3(row[1]*signf(x)*pow(absf(x),power),row[0],z+row[2]*signf(f)*pow(absf(f),power))
			var shade: float = tone
			if label=="head" and tint==SKIN and at==Vector3.ZERO and p.z<0.0:
				# Model the zygomatic arch in the face itself. Its normals
				# now run continuously from the temples into the cheeks.
				var d := Vector2((absf(p.x)-0.048)/0.029,(p.y+0.039)/0.022)
				p.z -= 0.006*exp(-d.length_squared())
			if crease!=0.0:
				var corrugation: float = cos(3.0*angle+8.0*p.y*bearing)
				var fold: float = 1.0+0.031*corrugation
				p.x *= fold
				p.z = z+(p.z-z)*fold
				p.y += crease*(0.68*x*bearing+0.31*f+0.20*corrugation)
				shade *= 0.95+0.05*corrugation
			if label.ends_with("_upper_arm") and tint==SHELL:
				# Deltoid taper, rolled inner elbow and a raised outer seam.
				var delta := smoothstep(-0.24,-0.06,p.y)*(1.0-smoothstep(0.0,0.065,p.y))
				p.x += bearing*0.006*delta
				var fold := maxf(0.0,1.0-absf(p.y+0.33)*8.0)
				shade *= 1.0-0.23*fold*maxf(0.0,-f)
				p.z += 0.005*fold*maxf(0.0,f)
			if label.ends_with("_thigh") and tint==CLOTH:
				# Fabric tension around the hamstring, curved side seam and
				# the dark compressed folds inside the knee.
				var fold := maxf(0.0,1.0-absf(p.y+0.43)*9.0)
				p.z -= fold*0.012*maxf(0.0,f)
				shade *= 1.0-0.30*fold*maxf(0.0,f)
				p.x += bearing*0.006*smoothstep(-0.43,-0.16,p.y)
			vertices.append(center+p+axis_shift*blend)
			textile_uv(vertices[-1],tint)
			normals.append(Vector3.ZERO)
			var loose := 0.0
			if tint==SHELL or tint==CLOTH:
				loose = 0.42 if crease==0.0 else 0.88
				if label.ends_with("_upper_arm"):
					loose *= smoothstep(-0.56,-0.47,p.y)*(1.0-smoothstep(-0.16,0.03,p.y))
				elif label=="pelvis":
					loose *= 1.0-smoothstep(0.0,0.06,p.y)
			colors.append(Color(tint.r*shade,tint.g*shade,tint.b*shade,1.0-loose))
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
	# Spherical edge normals at the closed rings avoid one artificially
	# bright vertex receiving every triangle normal in a cap fan.
	for k in range(sides):
		normals[start+k] = normals[start+k].normalized()+Vector3.DOWN*0.65
		normals[top+k] = normals[top+k].normalized()+Vector3.UP*0.65
	for k in range(1,sides-1):
		indices.append_array(PackedInt32Array([start,start+k+1,start+k,top,top+k,top+k+1]))

func pad(label: String,at: Vector3,half: Vector3,tint: Color,power: float = 0.46) -> void:
	loft(label,at,tint,[[-half.y,half.x*0.72,half.z*0.74],[-half.y*0.72,half.x,half.z],[half.y*0.66,half.x,half.z],[half.y,half.x*0.78,half.z*0.8]],12,power)

# A tapered sweep in the joint's rest frame. When a second centreline
# is present, it supplies the relaxed pose of this digit in the same skin.
var relaxed: Dictionary = {}
var hand_shapes: Array[Array] = []
const HAIR := Color("#493329")
const SEAM := Color("#162b2d")
const METAL := Color("#a5aba0")
const LINING := Color("#875032")

func sweep(label: String, path: Array, radius: float, axis: Vector3, tint: Color, opened: Array = [], count: int = 6) -> void:
	var first: int = vertices.size()
	var joint: int = rig.find_bone(label)
	var base: Vector3 = joints[label]
	var cloth: Color = tint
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
			var end: int = path.size()-1
			# Rounded pad, interphalangeal creases and tapered nail.
			width *= 0.41 if i==end else (0.84 if i==end-1 else (0.89 if i==end-2 else 1.0))
			if i in [3,5] and end>=7:
				width *= 0.90
			cloth = tint.darkened(0.115 if i in [3,5] else 0.012)
		for k in range(count):
			var a: float = TAU*float(k)/count
			var dx: float = width*cos(a)
			var dy: float = width*sin(a)
			if not opened.is_empty():
				# Flatten the dorsal nail and broaden each finger pad at
				# the contact surface. Use the same section in both poses.
				if i>=path.size()-2:
					dy = minf(dy,0.69*width)
					dx *= 1.06
				elif i==2 or i==4:
					dx *= 1.04
					dy *= 0.94
			if not opened.is_empty():
				relaxed[vertices.size()] = base+opened[i]+u2*dx+v2*dy
			vertices.append(base+path[i]+u*dx+v*dy)
			textile_uv(vertices[-1],tint)
			normals.append(Vector3.ZERO)
			var tone := cloth
			if not opened.is_empty() and i>=path.size()-2 and sin(a)>0.58:
				tone = SKIN.lerp(Color("#f0c5a6"),0.62 if i<path.size()-1 else 0.78)
			colors.append(tone)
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

func ear(side: int) -> void:
	var base := Vector3(0.087*side,-0.031,0.001)
	loft("head",base,SKIN,[[-0.031,0.005,0.007,-0.004],[-0.024,0.011,0.012,-0.003],[-0.008,0.012,0.016],[0.009,0.013,0.019,0.002],[0.022,0.011,0.017,0.004],[0.029,0.006,0.01,0.004]],12)
	loft("head",base+Vector3(0.0115*side,0,0),Color("#9d6049"),[[-0.016,0.002,0.004],[-0.009,0.003,0.009],[0.007,0.003,0.012],[0.017,0.002,0.007]],10)
	var rim := []
	for q in [Vector2(-0.012,0.003),Vector2(-0.015,0.017),Vector2(-0.007,0.026),Vector2(0.006,0.029),Vector2(0.017,0.023),Vector2(0.019,0.011),Vector2(0.014,-0.004),Vector2(0.008,-0.016),Vector2(0.003,-0.021)]:
		rim.append(base+Vector3(0.011*side,q.y,q.x))
	sweep("head",rim,0.0032,Vector3.RIGHT,SKIN,[],8)
	sweep("head",[base+Vector3(0.015*side,-0.012,0.0),base+Vector3(0.015*side,-0.003,0.006),base+Vector3(0.015*side,0.007,0.006),base+Vector3(0.015*side,0.014,-0.002)],0.0023,Vector3.RIGHT,SKIN)

func head_and_cap() -> void:
	loft("neck",Vector3.ZERO,SKIN,[[-0.075,0.108,0.078,0.009],[-0.033,0.078,0.067,0.008],[0.019,0.063,0.064,0.004],[0.04,0.064,0.066,0.003,0.3,0,0.87],[0.087,0.069,0.07,0,0.75,0,0.8]],16,1.0,"head")
	loft("head",Vector3.ZERO,SKIN,[[-0.129,0.036,0.042,-0.057],[-0.106,0.063,0.071,-0.032],[-0.076,0.077,0.086,-0.021],[-0.06,0.081,0.094,-0.014],[-0.047,0.086,0.099,-0.011],[-0.034,0.088,0.103,-0.008],[-0.019,0.089,0.102,-0.005],[0.004,0.09,0.103,-0.002],[0.05,0.089,0.108],[0.108,0.063,0.075]],28,0.88)
	# Short beard and stubble follow the jaw. The nose projects clear of
	# the bridge between the two dark polarised lenses.
	loft("head",Vector3.ZERO,HAIR,[[-0.139,0.034,0.04,-0.065],[-0.116,0.061,0.061,-0.051],[-0.087,0.078,0.079,-0.029],[-0.064,0.081,0.076,-0.018]],18,0.82)
	loft("head",Vector3(0,0,-0.103),SKIN,[[-0.064,0.011,0.01,-0.008],[-0.055,0.017,0.017,-0.013],[-0.043,0.011,0.016,-0.014],[0.003,0.008,0.01,0.003]],10)
	loft("head",Vector3(0,-0.083,-0.109),Color("#854f43"),[[-0.006,0.012,0.004],[-0.003,0.021,0.007],[0.001,0.026,0.006],[0.004,0.017,0.004]],14)
	sweep("head",[Vector3(-0.021,-0.083,-0.112),Vector3(0,-0.084,-0.116),Vector3(0.021,-0.083,-0.112)],0.0012,Vector3.UP,HAIR)
	pad("head",Vector3(0,-0.004,-0.108),Vector3(0.016,0.004,0.005),DARK)
	for side in [-1,1]:
		ear(side)
		# Ala and nostril at the base of the nose.
		loft("head",Vector3(0.014*side,-0.055,-0.111),SKIN,[[-0.007,0.004,0.006],[-0.003,0.008,0.011],[0.004,0.007,0.012],[0.009,0.003,0.007]],12)
		pad("head",Vector3(0.012*side,-0.06,-0.122),Vector3(0.004,0.002,0.004),Color("#643932"),0.96)
		sweep("head",[Vector3(0.002*side,-0.068,-0.11),Vector3(0.017*side,-0.071,-0.108),Vector3(0.032*side,-0.082,-0.1)],0.007,Vector3.BACK,HAIR)
		sweep("head",[Vector3(0.076*side,-0.075,-0.041),Vector3(0.081*side,-0.045,-0.037),Vector3(0.083*side,0.018,-0.033)],0.009,Vector3.BACK,HAIR)
		pad("head",Vector3(0.043*side,-0.011,-0.096),Vector3(0.037,0.024,0.013),SEAM,0.75)
		pad("head",Vector3(0.043*side,-0.012,-0.103),Vector3(0.032,0.019,0.009),LENS,0.74)
		sweep("head",[Vector3(0.067*side,0.002,-0.098),Vector3(0.089*side,0.002,-0.064),Vector3(0.095*side,0.0,0.013)],0.004,Vector3.UP,DARK)
		sweep("head",[Vector3(0.016*side,0.017,-0.107),Vector3(0.041*side,0.02,-0.101),Vector3(0.063*side,0.015,-0.083)],0.004,Vector3.UP,HAIR)
	# A tapered nape follows the back of the head below the cap band.
	loft("head",Vector3.ZERO,HAIR,[[-0.084,0.041,0.017,0.061],[-0.071,0.067,0.027,0.061],[-0.044,0.08,0.046,0.057],[-0.015,0.09,0.064,0.047],[0.028,0.094,0.075,0.039,0,0,0.82],[0.047,0.079,0.071,0.033]],18)
	loft("head",Vector3.ZERO,VEST,[[0.017,0.102,0.119],[0.052,0.102,0.12],[0.082,0.096,0.113],[0.103,0.084,0.097],[0.116,0.071,0.082],[0.128,0.052,0.06],[0.135,0.029,0.034],[0.137,0.009,0.011]],22)
	loft("head",Vector3.ZERO,DARK,[[0.017,0.104,0.122],[0.029,0.103,0.122]],18)
	# Curved stitched peak with rolled-down edges.
	var peak := vertices.size()
	loft("head",Vector3(0,0.034,-0.114),DARK,[[-0.005,0.094,0.076],[-0.003,0.101,0.082],[0.003,0.101,0.082],[0.005,0.094,0.076]],20,0.81)
	for i in range(peak,vertices.size()):
		var q: Vector3 = vertices[i]-Vector3(joints["head"])
		vertices[i].y -= 2.15*q.x*q.x+maxf(0.0,-q.z-0.118)*0.08
		normals[i].x += normals[i].y*4.3*q.x
		if q.z < -0.118:
			normals[i].z -= normals[i].y*0.08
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
		# Arced piping at the flap edge and two straps at the pocket.
		sweep("chest",[Vector3(0,-0.116,0.292),Vector3(0.064*side,-0.116,0.289),Vector3(0.105*side,-0.112,0.283),Vector3(0.125*side,-0.094,0.279)],0.0037,Vector3.UP,Color("#a6ac79"))
		pad("chest",Vector3(0.07*side,-0.224,0.297),Vector3(0.008,0.04,0.004),DARK)
		pad("chest",Vector3(0.07*side,-0.233,0.303),Vector3(0.012,0.011,0.005),LEATHER)
		pad("chest",Vector3(0.07*side,-0.232,0.308),Vector3(0.006,0.004,0.002),METAL)
		pad("pelvis",Vector3(0.101*side,0.049,0.128),Vector3(0.009,0.027,0.009),LEATHER)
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
	# Stitched shoulder panel, cargo pocket gusset, flap and retaining tab.
	sweep(upper,[Vector3(0.014*s,0.039,0.046),Vector3(0.049*s,-0.009,0.071),Vector3(0.052*s,-0.086,0.062),Vector3(0.048*s,-0.135,0.066)],0.0028,Vector3.RIGHT,LINING)
	pad(thigh,Vector3(0.084*s,-0.218,0.005),Vector3(0.029,0.073,0.071),VEST,0.58)
	pad(thigh,Vector3(0.111*s,-0.166,0.005),Vector3(0.009,0.025,0.072),CLOTH)
	pad(thigh,Vector3(0.115*s,-0.189,0.005),Vector3(0.005,0.033,0.014),DARK)
	pad(thigh,Vector3(0.121*s,-0.174,0.005),Vector3(0.003,0.005,0.006),LEATHER)
	pad(thigh,Vector3(0,-0.405,-0.07),Vector3(0.065,0.062,0.026),VEST,0.84)
	# Elbow and boot reinforcement along the rear silhouette.
	pad(upper,Vector3(0,-0.263,0.066),Vector3(0.05,0.047,0.013),LINING,0.76)
	sweep(upper,[Vector3(-0.036,-0.228,0.067),Vector3(0,-0.223,0.078),Vector3(0.036,-0.228,0.067)],0.0022,Vector3.UP,GOLD)
	sweep(thigh,[Vector3(0.063*s,-0.277,0.075),Vector3(0.052*s,-0.305,0.08),Vector3(0.036*s,-0.357,0.075)],0.003,Vector3.RIGHT,VEST)
	var shin := side+"_shin"
	sweep(shin,[Vector3(0,-0.348,0.074),Vector3(0,-0.287,0.084),Vector3(0,-0.212,0.097)],0.005,Vector3.RIGHT,LEATHER)
	pad(shin,Vector3(0,-0.171,0.103),Vector3(0.016,0.026,0.005),LEATHER)

func sleeves(side: String) -> void:
	var upper: String = side+"_upper_arm"
	var lower: String = side+"_forearm"
	# Continuous cloth from the gathered cuff to the shoulder. The soft
	# weights at the elbow put the creases in the actual plane of flexion.
	loft(upper,Vector3.ZERO,SHELL,[
		[-0.597,0.045,0.046,0,1.0],
		[-0.565,0.053,0.055,0,1.0,0.005,0.92],
		[-0.539,0.055,0.057,0,1.0],
		[-0.509,0.055,0.059,0,1.0,-0.004],
		[-0.487,0.061,0.064,0,1.0,-0.008,1.0],
		[-0.474,0.055,0.058,0,1.0,-0.009,0.84],
		[-0.458,0.062,0.063,0,1.0,0.009,1.04],
		[-0.423,0.068,0.066,0,1.0,0.012],
		[-0.401,0.064,0.066,0,1.0,0.008,0.88],
		[-0.378,0.073,0.074,0,0.96,0.006],
		[-0.353,0.079,0.079,0,0.83,-0.008],
		[-0.33,0.077,0.081,0,0.5,-0.006,0.92],
		[-0.308,0.074,0.075,0,0.13,0.004],
		[-0.282,0.066,0.071,0,0.01,0.008,0.88],
		[-0.261,0.07,0.073,0,0,0.006,1.04],
		[-0.238,0.066,0.069,0,0,-0.009,0.9],
		[-0.219,0.075,0.078,0,0,-0.013,1.02],
		[-0.211,0.069,0.071,0,0,-0.014,0.89],
		[-0.203,0.071,0.074,0,0,-0.009],
		[-0.167,0.073,0.076],
		[-0.135,0.074,0.077],
		[-0.094,0.078,0.081,0,0,-0.008],
		[-0.057,0.082,0.086,0,0,0.008],
		[-0.022,0.083,0.087],
		[0.006,0.079,0.082],
		[0.032,0.065,0.067],
		[0.054,0.041,0.042],
		[0.062,0.016,0.016]],14,1.0,lower)
	loft(upper,Vector3.ZERO,GOLD,[[-0.156,0.077,0.081],[-0.144,0.078,0.081]],14)
	loft(lower,Vector3.ZERO,DARK,[[-0.286,0.041,0.04],[-0.267,0.047,0.046],[-0.241,0.054,0.054]],12)
	limb_details(side)

func waders(side: String) -> void:
	var thigh := side+"_thigh"
	var shin := side+"_shin"
	var foot := side+"_foot"
	# Give the thigh and calf separate bulges, a hollow behind the knee,
	# and hanging folds above the top of the boot.
	loft(thigh,Vector3.ZERO,CLOTH,[
		[-0.68,0.065,0.072,0,1.0],
		[-0.617,0.079,0.085,0.008,1.0,0,0.76],
		[-0.593,0.089,0.094,0.009,1.0,0.007],
		[-0.567,0.08,0.087,0.009,1.0,0.011,0.88],
		[-0.546,0.085,0.086,0.008,1.0,0.011],
		[-0.52,0.076,0.08,0.004,1.0,-0.005],
		[-0.498,0.07,0.076,-0.003,0.9,-0.007,0.86],
		[-0.476,0.076,0.082,-0.007,0.73,-0.008],
		[-0.45,0.079,0.087,-0.009,0.5,0.005],
		[-0.425,0.077,0.085,-0.008,0.23,0.005],
		[-0.394,0.074,0.081,-0.004,0.04,0.01,0.9],
		[-0.372,0.081,0.088,-0.003,0,0.008],
		[-0.345,0.079,0.089,-0.002,0,-0.01,0.91],
		[-0.322,0.085,0.098,0,0,-0.016],
		[-0.304,0.08,0.089,0,0,-0.011,0.85],
		[-0.292,0.088,0.098,0,0,-0.009,1.02],
		[-0.256,0.089,0.107,0,0,0.015],
		[-0.172,0.097,0.115,0,0,0.017,1.05],
		[-0.133,0.1,0.117,0,0,0.013],
		[-0.102,0.098,0.113,0.002,0,-0.012,0.93],
		[-0.068,0.103,0.123,0.008,0,-0.007],
		[-0.022,0.102,0.121,0.008,0,0,0.83],
		[0.044,0.078,0.09]],16,0.91,shin)
	# Tapered rubber shaft, rolled welt, raised heel and scalloped tread.
	loft(shin,Vector3.ZERO,BOOT,[[-0.444,0.058,0.072,0,0.9],[-0.404,0.064,0.073,0,0.53],[-0.368,0.059,0.069,0,0.12],[-0.337,0.061,0.073],[-0.274,0.072,0.082,0.003],[-0.203,0.085,0.095,0.004],[-0.17,0.088,0.097,0.005]],14,1.0,foot)
	loft(shin,Vector3.ZERO,LEATHER,[[-0.209,0.088,0.097,0.004],[-0.195,0.089,0.099,0.004]],14)
	loft(shin,Vector3.ZERO,DARK,[[-0.181,0.089,0.098,0.005],[-0.173,0.092,0.102,0.005],[-0.16,0.092,0.102,0.005],[-0.156,0.089,0.099,0.005]],14)
	loft(foot,Vector3.ZERO,BOOT,[[-0.033,0.069,0.142,-0.069],[-0.012,0.07,0.142,-0.069],[0.014,0.068,0.137,-0.066],[0.03,0.064,0.113,-0.053],[0.044,0.063,0.087,-0.027],[0.072,0.062,0.071,-0.01]],16,0.7)
	loft(foot,Vector3.ZERO,Color("#333630"),[[-0.03,0.067,0.055,-0.16],[-0.006,0.068,0.063,-0.151],[0.012,0.064,0.058,-0.147],[0.024,0.055,0.044,-0.139]],14,0.7)
	loft(foot,Vector3.ZERO,LEATHER,[[-0.036,0.072,0.147,-0.069],[-0.026,0.072,0.147,-0.069]],16,0.63)
	loft(foot,Vector3.ZERO,DARK,[[-0.05,0.069,0.144,-0.069],[-0.045,0.073,0.148,-0.069],[-0.034,0.073,0.148,-0.069]],16,0.63)
	for z in [-0.174,-0.134,-0.094,-0.054,0.004,0.044]:
		loft(foot,Vector3(0,0,z),BOOT,[[-0.055,0.06,0.013],[-0.049,0.064,0.016]],8,0.42)

# Each digit follows three articulated segments, with a rounded terminal
# ring. The right grip runs down the rod (+X), the left across the knob
# (+Z). The wrist remains at the actual attachment on the imported model.
func finger_path(left: bool, finger: int, opening: float) -> Array:
	var lengths := Vector3(0.032,0.022,0.016) if not left else Vector3(0.029,0.022,0.017)
	var scale_factor: float = [0.96,1.0,0.95,0.81][finger]
	var axis: Vector3 = Vector3.BACK if left else Vector3.RIGHT
	var radial: Vector3 = Vector3.RIGHT if left else Vector3.BACK
	var spread: float = (0.004 if left else 0.032)-finger*0.0195
	var arch: float = [-0.001,0.0,0.001,0.004][finger]
	var root := axis*spread+radial*((0.024 if left else 0.031)-arch)+Vector3.UP*((0.009 if left else -0.006)+arch)
	var angles: Vector3 = Vector3(0.35,1.64,2.65) if left else Vector3(0.99,1.96,2.85)
	# The small finger closes further and the index finger releases first.
	# For each release the middle joint straightens ahead of the tip.
	var curve: float = [-0.035,0.0,0.036,0.10][finger]
	angles += Vector3(curve*0.5,curve,curve*1.15)
	var ease := opening*(1.0-0.065*finger)
	angles -= Vector3(0.28,0.95,1.39)*ease
	var points: Array = [root+Vector3.UP*0.011,root]
	for j in range(3):
		var direction: Vector3 = Vector3.DOWN*cos(angles[j])-radial*sin(angles[j])
		var segment: Vector3 = direction*lengths[j]*scale_factor
		segment += axis*((1.5-finger)*ease*0.0018)
		segment -= axis*(0.0005*(1.5-finger)*(1.0-ease))
		# A shallow pad broadens each phalanx before the joint crease.
		points.append(root+segment*(0.72 if j==2 else 0.48))
		root += segment
		points.append(root)
	return points

var line_digit: Array = []

func hand(left: bool) -> void:
	var label: String = "left_hand" if left else "right_hand"
	# The raised thenar pad and knuckles remain part of the grip while
	# the more distal joints open around the reel handle.
	if left:
		loft(label,Vector3(0,0.026,-0.029),SKIN,[[-0.014,0.024,0.037],[-0.009,0.033,0.043],[0.004,0.036,0.044],[0.014,0.03,0.038],[0.018,0.016,0.023]],16,0.77)
		pad(label,Vector3(-0.021,0.028,-0.03),Vector3(0.022,0.018,0.036),LEATHER,0.8)
		sweep(label,[Vector3(-0.029,0.022,-0.048),Vector3(-0.032,0.019,-0.032),Vector3(-0.027,0.02,-0.019)],0.013,Vector3.UP,SKIN,[],10)
	else:
		loft(label,Vector3(-0.003,0.009,0.031),SKIN,[[-0.02,0.034,0.009],[-0.014,0.046,0.016],[-0.003,0.048,0.018],[0.012,0.046,0.017],[0.021,0.037,0.013],[0.026,0.023,0.009]],16,0.76)
		pad(label,Vector3(-0.012,0.009,0.045),Vector3(0.033,0.018,0.007),LEATHER,0.72)
		sweep(label,[Vector3(-0.032,0.012,0.031),Vector3(-0.026,0.022,0.027),Vector3(-0.017,0.023,0.019)],0.015,Vector3.BACK,SKIN,[],10)
	# Only the digits deform relative to their wrist. All of the hand and
	# clothing geometry belongs to one surface with the original 19 binds.
	relaxed.clear()
	var first := indices.size()
	var axis: Vector3 = Vector3.BACK if left else Vector3.RIGHT
	for i in range(4):
		var width: float = 0.0094-i*0.00045
		var rest := finger_path(left,i,0.0)
		var open := finger_path(left,i,1.0 if left else (0.94 if i==0 else 0.23))
		sweep(label,rest,width,axis,SKIN,open,10)
		if not left and i==0:
			# Closed palm with just the index finger releasing the line.
			line_digit = [first,indices.size(),relaxed.duplicate()]
	var thumb: Array
	var released: Array
	if left:
		thumb = [Vector3(-0.029,0.023,-0.028),Vector3(-0.03,0.019,-0.01),Vector3(-0.015,0.017,0.003),Vector3(0.002,0.016,0.004),Vector3(0.01,0.014,0.003)]
		released = [thumb[0],thumb[1],Vector3(-0.02,0.016,0.008),Vector3(-0.01,0.017,0.021),Vector3(-0.006,0.016,0.027)]
	else:
		thumb = [Vector3(-0.031,0.019,0.03),Vector3(-0.022,0.031,0.019),Vector3(-0.003,0.03,-0.002),Vector3(0.017,0.025,-0.016),Vector3(0.025,0.02,-0.019)]
		released = [thumb[0],thumb[1],Vector3(-0.002,0.036,0.002),Vector3(0.021,0.034,-0.005),Vector3(0.029,0.033,-0.007)]
	sweep(label,thumb,0.011,Vector3.UP,SKIN,released,10)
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
	loft("pelvis",Vector3.ZERO,CLOTH,[[-0.088,0.124,0.083,0.013],[-0.047,0.175,0.114,0.012],[-0.015,0.19,0.131,0.007],[0.067,0.175,0.121]],18,0.88)
	# The belt and the shell under it share pelvis weighting. A soft hem
	# follows the waist as weight shifts between the two legs.
	loft("pelvis",Vector3.ZERO,SHELL,[
		[-0.017,0.19,0.137,0.004,0,0.003,0.76],
		[-0.008,0.202,0.145,0.004,0,0.003],
		[0.018,0.201,0.146,0.003,0,-0.004,0.97],
		[0.034,0.184,0.133,0,0,0,0.78],
		[0.059,0.182,0.131],
		[0.082,0.194,0.142,0,0,0.006],
		[0.096,0.187,0.134,0,0.08,0.005,0.85],
		[0.121,0.19,0.135,0,0.24,-0.007],
		[0.162,0.17,0.11,0,0.41],
		[0.29,0.18,0.116,0,0.77],
		[0.442,0.207,0.124,0,1.0],
		[0.512,0.084,0.073,0,1.0]],20,0.88,"chest")
	loft("pelvis",Vector3.ZERO,DARK,[[0.029,0.203,0.146],[0.034,0.204,0.147],[0.064,0.202,0.145],[0.068,0.197,0.144]],20,0.88)
	pad("pelvis",Vector3(0,0.048,-0.148),Vector3(0.031,0.021,0.005),METAL)
	pad("pelvis",Vector3(0,0.048,-0.154),Vector3(0.024,0.014,0.003),DARK)
	loft("chest",Vector3.ZERO,VEST,[
		[-0.348,0.187,0.143,0,0.78,0,0.76],
		[-0.332,0.196,0.151,0,0.72],
		[-0.308,0.19,0.144,0,0.59,0.008,0.94],
		[-0.254,0.2,0.156,0,0.4,-0.006],
		[-0.191,0.211,0.159,0,0.17],
		[-0.137,0.227,0.163,0,0.06],
		[-0.084,0.225,0.159],
		[-0.021,0.216,0.146],
		[0.013,0.197,0.134],
		[0.038,0.153,0.112],
		[0.053,0.09,0.09]],20,0.89,"pelvis")
	loft("chest",Vector3.ZERO,SHELL,[[0.0,0.117,0.129,0.035],[0.024,0.155,0.137,0.042],[0.049,0.164,0.134,0.043,0,0.007],[0.062,0.149,0.127,0.036,0,0.004,0.9],[0.079,0.137,0.118,0.03],[0.093,0.09,0.095,0.03]],18)
	# A gathered hood resting on the shoulders. The centre falls lower
	# on the back, leaving room for the head to turn above the collar.
	for side in [-1,1]:
		sweep("chest",[Vector3(0.14*side,0.052,0.028),Vector3(0.127*side,0.049,0.103),Vector3(0.094*side,0.036,0.155),Vector3(0.059*side,0.024,0.179),Vector3(0.003*side,0.018,0.186)],0.023,Vector3.UP,SHELL,[],10)
		sweep("chest",[Vector3(0.121*side,0.053,0.115),Vector3(0.109*side,0.035,0.145),Vector3(0.073*side,0.015,0.185),Vector3(0.003*side,0.003,0.201)],0.0045,Vector3.UP,LINING)
	# Rounded canvas day pack with a reinforced base and exterior pocket.
	loft("chest",Vector3(0,0,0.157),DARK,[[-0.333,0.113,0.074],[-0.322,0.142,0.083],[-0.295,0.157,0.089],[-0.208,0.16,0.091],[-0.108,0.155,0.091],[-0.032,0.147,0.086],[0.012,0.134,0.081],[0.034,0.104,0.067]],16,0.59)
	loft("chest",Vector3(0,0,0.193),Color("#616e4b"),[[-0.307,0.116,0.059,0,0,0,0.71],[-0.291,0.138,0.076],[-0.226,0.149,0.085],[-0.164,0.145,0.089,0,0,0.004,0.96],[-0.094,0.14,0.087],[-0.038,0.134,0.08],[0.014,0.103,0.059]],16,0.55)
	loft("chest",Vector3(0,0,0.269),Color("#758057"),[[-0.28,0.086,0.019],[-0.27,0.102,0.027],[-0.25,0.107,0.03],[-0.189,0.103,0.029],[-0.164,0.091,0.023],[-0.154,0.07,0.015]],16,0.51)
	loft("chest",Vector3(0,0,0.258),Color("#889065"),[[-0.13,0.104,0.027],[-0.119,0.131,0.032],[-0.092,0.147,0.033],[-0.05,0.148,0.032],[-0.021,0.139,0.032],[-0.001,0.12,0.027,-0.007],[0.015,0.091,0.021,-0.025]],16,0.53)
	for sign_x in [-1,1]:
		pad("chest",Vector3(0.114*sign_x,-0.144,0.277),Vector3(0.012,0.128,0.01),DARK)
		pad("chest",Vector3(0.114*sign_x,-0.129,0.288),Vector3(0.017,0.02,0.006),Color("#979677"))
		# Padded webbing curves over each shoulder. A light edge stitch
		# separates the straps from the vest when viewed from the bank.
		loft("chest",Vector3(0.132*sign_x,0,0),DARK,[[-0.178,0.022,0.143],[-0.123,0.027,0.157],[-0.04,0.027,0.151],[0.002,0.029,0.137],[0.031,0.031,0.114],[0.053,0.029,0.074],[0.061,0.023,0.032]],12,0.59)
		sweep("chest",[Vector3(0.151*sign_x,-0.079,0.144),Vector3(0.151*sign_x,0.016,0.116),Vector3(0.151*sign_x,0.049,0.073),Vector3(0.151*sign_x,0.061,0),Vector3(0.151*sign_x,0.049,-0.072),Vector3(0.151*sign_x,0.016,-0.116),Vector3(0.151*sign_x,-0.078,-0.144)],0.003,Vector3.RIGHT,CLOTH)
		pad("chest",Vector3(0.092*sign_x,-0.243,-0.152),Vector3(0.077,0.071,0.036),CLOTH)
		pad("chest",Vector3(0.092*sign_x,-0.2,-0.179),Vector3(0.077,0.021,0.014),VEST)
	pad("chest",Vector3(0,-0.067,0.291),Vector3(0.05,0.034,0.003),DARK)
	pad("chest",Vector3(0,-0.052,0.296),Vector3(0.045,0.015,0.003),Color("#247ed3"))
	pad("chest",Vector3(0,-0.082,0.296),Vector3(0.045,0.015,0.003),Color("#ffd64b"))
	head_and_cap()
	details()
	for side in ["left","right"]:
		sleeves(side)
		waders(side)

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
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = surfaces
	arrays[Mesh.ARRAY_INDEX] = indices
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = TAILORING
	material.set_shader_parameter("weave",fabric())
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_blend_shape("ReleaseKnob")
	mesh.add_blend_shape("RelaxGrip")
	var shapes: Array[Array] = [finger_shape(hand_shapes[0]),finger_shape(hand_shapes[1])]
	# Preserve the support hand at its open cast pose. Overlay only
	# the release digit positions and normals on this same skinned surface.
	var finger := finger_shape(line_digit)
	var released: Array = shapes[0].duplicate(true)
	for attr in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL]:
		var channel: PackedVector3Array = released[attr]
		for id in line_digit[2]:
			channel[id] = finger[attr][id]
		released[attr] = channel
	mesh.add_blend_shape("ReleaseLine")
	shapes.append(released)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,shapes)
	mesh.surface_set_material(0,material)
	var skin := Skin.new()
	for i in range(rig.get_bone_count()):
		skin.add_bind(i,rig.get_bone_global_rest(i).affine_inverse())
	var model := MeshInstance3D.new()
	model.name = "RiverAngler"
	model.layers = 2 # Scenery mirror pass, excluded by the dive camera.
	model.mesh = mesh
	model.skin = skin
	model.skeleton = NodePath("..")
	model.extra_cull_margin = 0.9
	rig.add_child(model)
	skeleton.hand_model = model
	return model
