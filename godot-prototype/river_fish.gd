extends MeshInstance3D
# X points from the mouth to the tail. All stations are fractions of body
# length. Shape and length-at-mass are artistic estimates; they do not feed
# back into line tension, weight or the population model.
const SIDES := 24
const BANDS := 36
const SKIN := """shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform float length_m = 1.0;
uniform float phase = 0.0;
uniform float amplitude = 0.0;
uniform float scale_rows = 34.0;
uniform float gill_end = 0.2;
uniform float aspect = 0.13;
uniform int species = 0;
uniform float jaw_hinge;
uniform float jaw_angle;
uniform float vent;
uniform float steering;
uniform sampler2D caustic_tex : hint_default_black,filter_linear_mipmap,repeat_enable;
uniform vec3 sun_flecks = vec3(0.0);
varying vec3 water_position;

void vertex() {
	// A rigid skull, a travelling bend and a flexible peduncle. Each
	// section turns with the local tangent instead of shearing sideways.
	// The shared mesh has unit length. Scale around the anatomical mouth
	// in the shader so a rig can set an orthonormal basis every tick.
	float x = clamp(VERTEX.x,0.0,1.0);
	VERTEX *= length_m;
	float kind = UV2.x;
	// The upper lip remains at the line's knot. The mandible rotates
	// around the jaw joint. Vertex alpha stores flexion weights, including
	// those of the chin barbels, throat and recessed inner lips.
	if (COLOR.a > 0.001 && x < jaw_hinge) {
		float angle = COLOR.a*jaw_angle;
		float c = cos(angle);
		float s = sin(angle);
		mat2 rot = mat2(vec2(c,s),vec2(-s,c));
		vec2 pivot = vec2(jaw_hinge*length_m,0.0);
		VERTEX.xy = pivot + rot*(VERTEX.xy-pivot);
		NORMAL.xy = rot*NORMAL.xy;
	}
	if (kind > 2.5 && kind < 3.5) {
		// Operculum hinges at the preopercle. Dorsal and ventral
		// attachments stay fixed while the free edge lifts.
		VERTEX.z += sign(VERTEX.z)*length_m*(vent*0.013)*UV.y*UV2.y;
		NORMAL.x -= vent*0.17*UV2.y;
	} else if (kind < 0.5) {
		float throat = max(0.0,1.0-abs(x-gill_end+0.042)*10.0);
		VERTEX.y -= length_m*0.005*throat*max(0.0,-UV.y)*vent;
		VERTEX.z *= 1.0+throat*0.042*vent;
		// Extend the soft lip on uptake while keeping the hook at x=0.
		if (species==0 || species==3 || species==6 || species==28) {
			VERTEX.x *= 1.0-0.48*jaw_angle*(1.0-smoothstep(0.0,0.095,x));
		}
	}
	float start = gill_end * 0.81;
	float t = max(0.0,(x-start)/(1.0-start));
	float k = species == 9 ? 6.1 : 4.5;
	// Shoal members share a material. Their different lengths introduce a
	// stable phase lag without creating separate materials or CPU timers.
	float cycle = phase + (1.0-length(MODEL_MATRIX[0].xyz))*21.0;
	float wave = cycle - t*k;
	float speed = amplitude/(1.0-start);
	float gradient = speed*t*(2.0*sin(wave)-t*k*cos(wave));
	// An arcing turn is independent of tail beat. Shorten the projected
	// centreline by the foreshortening of the curved rear body.
	float curve = steering*0.21;
	float turn_rate = 2.0*curve/(1.0-start);
	gradient += turn_rate*t;
	float dx = inversesqrt(1.0+gradient*gradient);
	float dz = gradient*dx;
	float z = VERTEX.z;
	VERTEX.x -= z*dz+length_m*(0.17*k*k*amplitude*amplitude)*t*t*t*t*t;
	VERTEX.x -= length_m*turn_rate*curve*t*t*t/3.0;
	VERTEX.z = z*dx + length_m*t*t*(amplitude*sin(wave)+curve);
	NORMAL.xz = mat2(vec2(dx,dz),vec2(-dz,dx))*NORMAL.xz;
	if (kind > 0.5 && kind < 1.5) {
		// Leading edge remains attached. The membrane trails behind
		// the rays as the paired fins scull and steer.
		float strength = UV.y*UV.y;
		float beat = sin(cycle - 1.3*UV.y + sign(z)*0.63);
		// Spread the outside pectoral on a turn, folding the inside fin.
		float paddle = UV2.y*strength;
		VERTEX.x -= length_m*paddle*(0.012+0.015*beat);
		VERTEX.z += length_m*paddle*(steering*0.039-sign(z)*amplitude*0.24);
		// Caudal membrane follows the tail root with a small lag. The
		// dorsal spines fold as the fish accelerates through open water.
		float free_edge = strength*(1.0-UV2.y);
		float tail = smoothstep(0.77,0.89,x);
		VERTEX.z += length_m*free_edge*tail*amplitude*0.24*sin(wave-0.91);
		float fold = free_edge*(1.0-tail)*amplitude;
		VERTEX.y -= length_m*sign(VERTEX.y)*fold*0.21;
		VERTEX.x += length_m*fold*0.19;
		VERTEX.y += length_m*strength*UV2.y*beat*0.027;
		VERTEX.z += length_m*strength*(UV2.y*sign(z)*0.026+0.007)*beat;
	}
	water_position = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

void fragment() {
	vec3 pigment = COLOR.rgb;
	float kind = UV2.x;
	vec3 n = normalize(NORMAL);
	if (dot(n,VIEW)<0.0) { n = -n; }
	float rough = 0.39;
	float metallic = 0.08;
	float sheen = 0.14;
	float facing = clamp(dot(n,VIEW),0.0,1.0);
	float edge = 1.0-facing;
	vec3 reflection = reflect(-VIEW,n);
	// Project the bright surface window onto the curved flank, in
	// world space, so rolling the camera doesn't roll the highlight.
	float sky = dot(reflection,VIEW_MATRIX[1].xyz);
	float band = exp2(-12.0*(sky-0.68)*(sky-0.68));
	if (kind < 0.5) {
		float x = UV.x;
		float y = UV.y;
		float flank = smoothstep(gill_end-0.03,gill_end+0.04,x);
		float grain = sin(139.0*x+8.0*y)*sin(x*73.0+19.0*y);
		float speck = smoothstep(0.5,0.91,grain)*(1.0-smoothstep(0.2,0.68,fwidth(x)*14.0));
		pigment *= 1.0-0.11*speck*smoothstep(-0.42,0.84,y);
		// Cool dorsal reflection and a softer warm belly.
		pigment += vec3(0.015,0.039,0.046)*smoothstep(0.24,0.92,y);
		pigment *= 1.0+0.058*sin(18.0*x+2.6*y)*flank;
		// Low-contrast lateral line, fading under the operculum.
		float lateral = y+0.065*sin(6.5*x);
		float line = 1.0-smoothstep(0.0,0.014+fwidth(y),abs(lateral));
		pigment *= 1.0-0.21*line*flank;
		if (species == 2 || species == 8) {
			float bars = species == 2 ? 8.6 : 10.5;
			float stripe = cos(6.283185*(x*bars+0.076*sin(5.0*y+12.0*x)+0.14*y));
			float reach = smoothstep(-0.61,0.36,y+0.19*sin(x*24.0)+0.083*grain);
			pigment *= 1.0-smoothstep(0.14,0.92,stripe+0.19*grain)*reach*flank*0.55;
			pigment += vec3(0.047,0.036,0.003)*flank*(1.0-reach);
		} else if (species == 7) {
			vec2 q = vec2(x*18.0+y*0.7,y*2.7+0.57*sin(x*21.0));
			q.x += floor(q.y)*0.5;
			float seed = sin(dot(floor(q),vec2(63.8,94.0)));
			vec2 spot = fract(q)-0.5+vec2(0.07,0.15)*seed;
			float fleck = 1.0-smoothstep(0.05,0.29+seed*0.07,length(spot*vec2(0.82,1.06)));
			pigment = mix(pigment,vec3(0.93,0.89,0.55),fleck*flank*(0.73+seed*0.17));
			pigment *= 1.0 - 0.24*flank*smoothstep(0.18,0.86,sin(x*67.0+y*1.72)+grain*0.58);
		} else if (species == 9 || species == 45 || species == 49) {
			float marks = sin(x*48.0+3.0*sin(y*6.4))+sin(11.0*y+4.0*cos(x*24.0));
			pigment *= 0.9+0.27*smoothstep(-0.48,0.52,marks);
		} else if (species == 32 || species == 47) {
			float stripe = 1.0-smoothstep(0.02,0.17,abs(y+0.18));
			pigment = mix(pigment,vec3(0.09,0.35,0.4),stripe*smoothstep(0.21,0.61,x));
		}
		// Staggered overlapping scales. Fade arcs before a scale occupies
		// less than two pixels to avoid shimmer near the water surface.
		vec2 cell = vec2(x,y*aspect)*scale_rows;
		vec2 rate = fwidth(cell);
		float lod = 1.0-smoothstep(0.20,0.68,max(rate.x,rate.y));
		float scales = flank*lod*UV2.y;
		// Soft countershading and the faint longitudinal glint from
		// layers of iridescent guanine, even beyond scale resolution.
		float silver = 1.0-smoothstep(0.0,0.48,abs(y-0.12+0.19*edge));
		if (species != 9) {
			pigment += silver*flank*vec3(0.025,0.063,0.082);
			pigment += vec3(0.06,0.036,0.021)*smoothstep(0.32,0.85,-y);
		}
		if (scales > 0.001) {
			cell.x += 0.5*floor(cell.y);
			vec2 q = fract(cell)-0.5;
			float arc = q.x+0.97*q.y*q.y-0.24;
			float seam = exp2(-76.0*arc*arc);
			float glint = exp2(-96.0*(arc+0.16)*(arc+0.16));
			// A stable per-scale tilt breaks up the highlights. The
			// scales follow the fish even when the tail is bent.
			vec2 id = floor(cell);
			float seed = fract((id.x*0.4387+id.y*0.723)*(id.x+id.y*1.37));
			float sparkle = glint*smoothstep(0.6,1.0,seed+0.20*band);
			pigment *= 1.0+scales*(glint*0.14-seam*0.34+(seed-0.5)*0.14);
			pigment += scales*sparkle*vec3(0.17,0.19,0.21);
			rough += (seam*0.14-glint*0.076)*scales;
			metallic += 0.065*scales;
		}
		float pore = 0.5+0.5*cos(x*scale_rows*6.283185);
		pigment *= 1.0-0.30*line*scales*pore;
		float seam_y = abs(y);
		// The two independent lip rims close over the recessed tongue.
		// At maximum gape the front part of the oral slit is open.
		float opening = smoothstep(0.08,0.34,jaw_angle);
		float corner = 1.0-smoothstep(0.32,0.89,x/jaw_hinge);
		if (seam_y < opening*corner*0.038) { discard; }
		if (x<0.14 && y>0.14) {
			vec2 nare = vec2((x-(species==7 ? 0.085 : 0.052))*160.0,(y-0.41)*9.0);
			float pocket = dot(nare,nare);
			pigment *= 0.42+0.58*smoothstep(0.2,1.0,pocket);
			pigment += 0.063*(1.0-smoothstep(0.02,0.94,abs(pocket-1.1)));
		}
		float mouth_mask = (1.0-smoothstep(0.014,0.078,seam_y))*(1.0-smoothstep(0.47,1.0,x/jaw_hinge));
		pigment = mix(pigment,vec3(0.15,0.077,0.057),mouth_mask*0.95);
	} else if (kind < 1.5) {
		float ray = 0.5+0.5*cos(UV.x*6.283185);
		float weight = 1.0-smoothstep(0.15,0.58,fwidth(UV.x));
		// Tapered translucent-looking membranes with a dark rim and
		// milky rays. Keep them opaque for correct mobile depth sorting.
		pigment *= 1.0+(ray*ray-0.44)*0.52*weight;
		pigment *= 1.0-0.26*smoothstep(0.85,1.0,UV.y);
		if (species == 7 || species == 8) {
			float dot_mark = sin(UV.x*2.86+UV.y*3.8)*sin(15.0*UV.y-UV.x*0.43);
			pigment *= 1.0-0.46*smoothstep(0.13,0.82,dot_mark)*weight;
		}
		float transmitted = (0.075+0.23*UV.y)*(1.0-ray*weight);
		pigment = mix(pigment,vec3(0.43,0.62,0.52),transmitted);
		sheen = 0.065;
		rough = 0.48;
		metallic = 0.04;
	} else if (kind < 2.5) {
		// Rounded corneal catchlight with an antialiased edge.
		vec2 hit = UV-vec2(-0.26,0.31);
		// The corneal highlight moves with the view, not the painted iris.
		hit += n.xy*0.25;
		float radius = length(hit);
		float blur = clamp(fwidth(radius)*0.56,0.06,0.34);
		float spark = 1.0-smoothstep(0.22-blur,0.22+blur,radius);
		pigment = mix(pigment,vec3(1.0,0.98,0.82),spark);
		rough = 0.23;
		metallic = 0.0;
		sheen = 0.065;
	} else if (kind<3.5) {
		float fringe = smoothstep(0.4,0.9,sin(UV.x*134.0));
		pigment *= 1.0-0.20*fringe*vent*UV.y*(1.0-UV2.y);
		pigment *= 1.0-(0.11+0.32*vent)*(1.0-UV2.y)*UV.y;
		pigment += vec3(0.092,0.078,0.045)*UV2.y*UV.y;
		rough = 0.35;
	}
	pigment += vec3(0.79,0.95,1.0)*sheen*(0.67*edge*edge+0.88*band);
	if (CAMERA_POSITION_WORLD.y < -0.01) {
		float deep = smoothstep(0.1,4.3,-water_position.y);
		pigment *= mix(vec3(1.0),vec3(0.62,0.91,0.88),deep);
		if (sun_flecks.z>0.01) {
			vec2 p = water_position.xz - water_position.y*sun_flecks.xy;
			float a = texture(caustic_tex,p*0.34+vec2(-0.045,0.014)*TIME).r;
			float b = texture(caustic_tex,vec2(p.x+p.y,p.y-p.x)*0.224-vec2(0.012,0.026)*TIME).r;
			pigment *= 1.0+sun_flecks.z*(1.0-deep*0.66)*(a*b+0.12*(a+b)-0.07);
		}
	}
	if (!OUTPUT_IS_SRGB) { pigment = pow(max(pigment,vec3(0.0)),vec3(2.2)); }
	NORMAL = n;
	ALBEDO = pigment;
	ROUGHNESS = rough;
	METALLIC = metallic;
	SPECULAR = 0.47;
}
"""
# Ros catalogue. Half height and width, peak, back rise, caudal base, tail
# radius and notch, eye x/y, gill cover x, scales per length, 1 kg length,
# then dorsal, flank, median and paired fin pigment.
const PROFILES := {
	0: [0.161,0.070,0.38,0.027,0.819,0.131,0.072,0.096,0.31,0.211,34,0.357,"414735","c5c4ae","6d7a70","938768"], # silver crucian
	1: [0.127,0.061,0.39,0.016,0.801,0.128,0.090,0.094,0.29,0.201,46,0.391,"334c50","bac9c6","796c56","ca5830"], # roach
	2: [0.129,0.068,0.35,0.021,0.825,0.119,0.059,0.102,0.34,0.254,56,0.385,"273e32","a2ad6a","665f39","c0542d"], # perch
	3: [0.153,0.086,0.36,0.036,0.81,0.143,0.091,0.105,0.21,0.218,34,0.36,"484128","d0a056","775a34","a56932"], # common carp
	4: [0.133,0.077,0.41,0.008,0.804,0.115,0.025,0.091,0.24,0.204,105,0.372,"324127","8d9049","4c5137","655635"], # tench
	5: [0.138,0.06,0.425,0.009,0.797,0.144,0.114,0.086,0.23,0.184,43,0.377,"4b572f","c6b46b","a34e29","d83823"], # rudd
	6: [0.176,0.054,0.427,0.038,0.78,0.165,0.125,0.08,0.23,0.175,56,0.403,"49504c","bbaa7d","515754","665f4c"], # bream
	7: [0.074,0.051,0.435,0.002,0.835,0.099,0.063,0.167,0.32,0.282,112,0.523,"233b2f","667d42","7e783f","ae7336"], # pike
	8: [0.09,0.052,0.37,0.011,0.823,0.109,0.066,0.119,0.34,0.264,82,0.462,"3c4e37","adb89c","79867a","858769"], # zander
	9: [0.078,0.094,0.24,0.002,0.913,0.064,0.003,0.074,0.41,0.212,38,0.531,"222d2a","615b49","4e4e3f","6f654e"], # wels catfish
	10:[0.103,0.075,0.385,0.016,0.818,0.128,0.079,0.114,0.14,0.22,43,0.414,"3c4b35","b4ad77","717453","89815c"], # grass carp
	11:[0.144,0.066,0.397,0.005,0.797,0.144,0.099,0.13,-0.34,0.274,99,0.401,"455952","c4cbc5","65726b","817c67"], # silver carp
	24:[0.088,0.041,0.399,-0.009,0.771,0.117,0.111,0.08,0.23,0.189,49,0.479,"365864","ced8de","617988","8e9693"], # bleak
	28:[0.16,0.055,0.42,0.028,0.793,0.152,0.113,0.084,0.27,0.182,46,0.396,"405355","bbbfaf","655f51","ae6240"], # silver bream
	29:[0.099,0.063,0.382,0.006,0.793,0.139,0.107,0.098,0.264,0.22,67,0.44,"29434b","b5c4c4","5d6e69","b46749"], # asp
	32:[0.159,0.053,0.414,0.01,0.797,0.148,0.083,0.091,0.26,0.202,38,0.353,"334b46","90bba9","597c77","bd7756"], # bitterling
	45:[0.123,0.09,0.284,0.006,0.784,0.104,0.0,0.104,0.392,0.324,55,0.365,"3d3729","756647","504935","675236"], # Amur sleeper
	47:[0.101,0.054,0.407,0.009,0.791,0.113,0.076,0.095,0.21,0.209,37,0.425,"46584a","adba9d","68765d","8f855a"], # topmouth gudgeon
	49:[0.094,0.071,0.279,0.012,0.814,0.099,0.0,0.092,0.54,0.265,53,0.411,"534e39","aa9d72","79704f","91805c"] # monkey goby
}
# The school and the hooked actor share immutable geometry and shader
# code. Materials are per actor, so a bite cannot move another fish's jaw.
# Only the actors hold strong references. Leaving the river releases them.
static var _shapes: Dictionary[int,WeakRef] = {}
static var _program: WeakRef
var _used: Dictionary[int,ArrayMesh] = {}
var length_m: float
var skin_material: ShaderMaterial
var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()
var _uv := PackedVector2Array()
var _part := PackedVector2Array()
var _id: int
var _profile: Array
var _h: float
var _w: float
var _end: float
var _gill: float
var _hinge: float
var _strike := 0.0
var _inhalation := 0.0
var _effort := 0.0
var _back: Color
var _side: Color
var _median: Color
var _fin_color: Color

func _point(p: Vector3, tint: Color, uv: Vector2 = Vector2.ZERO, kind: float = 4.0, amount: float = 0.0, jaw: float = 0.0) -> int:
	_vertices.append(p)
	_colors.append(Color(tint,jaw))
	_normals.append(Vector3.ZERO)
	_uv.append(uv)
	_part.append(Vector2(kind,amount))
	return _vertices.size()-1

func _triangle(a: int, b: int, c: int) -> void:
	_indices.append(a)
	_indices.append(b)
	_indices.append(c)
	var n: Vector3 = (_vertices[c]-_vertices[a]).cross(_vertices[b]-_vertices[a])
	_normals[a] += n
	_normals[b] += n
	_normals[c] += n

# Centre, vertical radius and transverse radius at a station. The gill,
# eye, jaw, fins and barbels sample the same profile as the body mesh.
func _station(x: float) -> Vector3:
	var peak: float = _profile[2]
	var aft := clampf((x-peak)/(_end-peak),0.0,1.0)
	var front := clampf(x/peak,0.0,1.0)
	var neck := 0.265 if _id in [0,3,4,6,28,32] else 0.34
	var body := 0.112+0.888*sin(PI*0.5*pow(front,0.86))
	body -= (1.0-neck)*smoothstep(0.0,0.94,aft)
	body += 0.037*smoothstep(0.91,1.0,aft)
	var breadth: float = 0.11+0.89*sin(PI*0.5*pow(front,0.7))-0.84*smoothstep(0.0,1.0,aft)
	var arch: float = _profile[3]*sin(PI*x/_end)
	if _id==7:
		# Flat duckbill and distinct break behind the orbit.
		body *= 0.40+0.60*smoothstep(0.102,0.252,x)
		body += 0.202*(1.0-smoothstep(0.036,0.13,x))
		breadth += 0.46*(1.0-smoothstep(0.037,0.165,x))
		arch -= 0.0045*sin(PI*minf(1.0,x/0.166))
	elif _id==2:
		# Tall shoulder behind the bony skull and a narrow tail stalk.
		body *= 1.0+0.086*sin(PI*smoothstep(0.161,0.538,x))
		arch += 0.008*sin(PI*smoothstep(0.151,0.514,x))
	elif _id==0:
		arch += 0.012*sin(PI*smoothstep(0.142,0.62,x))
		body *= 0.95+0.085*smoothstep(0.118,0.26,x)
	elif _id==9:
		breadth = (0.28+0.72*sin(PI*0.5*minf(x/0.105,1.0)))*(1.0-0.89*smoothstep(0.177,_end,x))
		body = (0.23+0.77*smoothstep(-0.07,0.273,x))*(1.0-0.63*smoothstep(0.36,_end,x))
		arch -= 0.009*sin(TAU*x/_end)
	elif _id in [45,49]:
		breadth = (0.32+0.68*sin(PI*0.5*minf(x/0.13,1.0)))*(1.0-0.82*smoothstep(0.17,_end,x))
		arch += 0.016*smoothstep(0.0,0.12,x)*(1.0-smoothstep(0.16,0.36,x))
	elif _id in [5,11,24,29,47]:
		arch -= 0.019*smoothstep(0.0,0.1,x)*(1.0-smoothstep(0.1,0.37,x))
	elif _id in [3,6,28]:
		body *= 0.89+0.11*smoothstep(0.12,0.31,x)
	return Vector3(arch,_h*body,_w*breadth)

func _surface(x: float, y: float, side: float) -> Vector3:
	var section := _station(x)
	return Vector3(x,section.x+y*section.y,side*section.z*sqrt(maxf(0.0,1.0-y*y)))

func _body() -> void:
	# Separate upper and lower lip fans, so the nose remains at the
	# attachment when the jaw opens without stretching a membrane across it.
	var nose := _point(Vector3.ZERO,_side.darkened(0.28),Vector2(0.0,0.078),0.0)
	var chin := _point(Vector3(0,-0.001,0),_side,Vector2(0.0,-0.078),0.0,0.0,1.0)
	var ring := _vertices.size()
	var scale_strength := 0.0 if _id==9 else (0.62 if _id in [4,7,11] else 1.0)
	for i in range(BANDS+1):
		var t := float(i)/BANDS
		var x := 0.005+(_end-0.005)*(t-0.048*sin(TAU*t))
		var station := _station(x)
		for j in range(SIDES):
			var angle := TAU*j/SIDES
			var y := cos(angle)
			# Close stations above and below the oral fissure, one
			# recessed row along it. Opening the jaw exposes the palate.
			var jaw := 0.0
			var recess := 0.0
			if x<_hinge:
				var cut := 1.0-smoothstep(0.54,1.0,x/_hinge)
				jaw = 1.0-smoothstep(-0.18,0.18,y)
				if absf(y)<0.01:
					recess = 0.23*cut
				elif absf(y)<0.27:
					y *= 1.0-0.82*cut
			var tint := _side.lerp(_back,smoothstep(-0.05,0.91,y))
			tint = tint.lerp(Color("#e8e1c8"),smoothstep(0.19,0.98,-y))
			tint = tint.darkened(0.16*(1.0-smoothstep(0.0,_gill,x)))
			var z := signf(sin(angle))*sqrt(maxf(0.0,1.0-y*y))*station.z
			var p := Vector3(x,station.x+y*station.y,z*(1.0-recess))
			_point(p,tint,Vector2(x,y),0.0,scale_strength,jaw)
		for j in range(SIDES):
			var a := ring+i*SIDES+j
			var b := ring+i*SIDES+(j+1)%SIDES
			if i==0:
				_triangle(chin if j*4>=SIDES and j*4<SIDES*3 else nose,a,b)
			else:
				_triangle(a-SIDES,a,b-SIDES)
				_triangle(b-SIDES,a,b)
	var cap := _point(Vector3(_end,0,0),_median,Vector2(_end,0.0),0.0)
	for j in range(SIDES):
		_triangle(cap,cap-SIDES+(j+1)%SIDES,cap-SIDES+j)

# A ray is a tapered ribbon from the inserted root to the margin. Alternating
# high and low ridges give a visible fan even when viewed end-on.
func _ray(base: Vector3, tip: Vector3, i: int, tint: Color, paired: bool = false) -> void:
	var offset := _vertices.size()
	for k in range(3):
		var u := float(k)*0.5
		var p := base.lerp(tip,u)
		var rib := 0.0016 if i%2==0 else -0.0016
		if paired:
			p.x += rib+0.005*sin(u*PI)
		else:
			p.z += rib+0.004*sin(u*PI)
		var shade := tint.lerp(_back,0.3*(1.0-u))
		if k==2:
			shade = tint.lightened(0.2)
		_point(p,shade,Vector2(0.5*i,u),1.0,1.0 if paired else 0.0)
	if i>0:
		for k in range(2):
			var a := offset+k
			_triangle(a-3,a,a-2)
			_triangle(a-2,a,a+1)

func _tail() -> void:
	var radius: float = _profile[5]
	var notch: float = _profile[6]
	var bream := _id in [6,28]
	var color := _fin_color if _id in [1,2,3,5,7,32] else _median
	for i in range(33):
		var y := i/16.0-1.0
		var a := absf(y)
		var edge: float
		if notch<0.035:
			edge = 1.0-0.098*(1.0-sqrt(maxf(0.0,1.0-y*y)))-notch*(1.0-a)
		else:
			edge = 1.0-notch*(1.0-pow(a,1.4))-0.027*smoothstep(0.87,1.0,a)
		var hook := -0.016*smoothstep(0.1,1.0,y) if bream else 0.0
		var tip := Vector3(edge+hook,y*radius*(1.12 if bream and y<0.0 else 1.0),0.0)
		var base := _surface(_end-0.038+0.028*a,0.91*y,0.0)
		_ray(base,tip,i,color)

func _crest(a: float, b: float, amount: float, spines: int, tint: Color, rake: float, spiny: bool = false, long_base: bool = false) -> void:
	var sign_y := signf(amount)
	for i in range(spines*2+1):
		var t := float(i)/(2*spines)
		var x := lerpf(a,b,t)
		var outline := 0.12+0.88*pow(maxf(0.0,sin(PI*pow(t,0.63))),0.66)
		if long_base:
			outline = smoothstep(0.0,0.16,t)*(1.0-0.65*t)*0.83+0.14
		if spiny and i%2!=0:
			outline *= 0.81
		var base := _surface(x,sign_y*0.77,0.0)
		var tip := _surface(x,sign_y,0.0)
		tip.x += rake*(0.72+0.28*outline)
		tip.y += amount*outline
		var color := tint
		if _id==2 and spiny and t>0.69 and t<0.92:
			color = _back.darkened(0.56)
		_ray(base,tip,i,color)

func _fins() -> void:
	_tail()
	if _id in [2,8]:
		_crest(0.259,0.508,0.081 if _id==2 else 0.059,13,_median,0.057,true)
		_crest(0.514,0.679,0.057 if _id==2 else 0.049,11,_median,0.067)
	elif _id==7:
		_crest(0.601,0.756,0.066,14,_median,0.066)
	elif _id==9:
		_crest(0.247,0.303,0.045,6,_median,0.034)
	elif _id in [45,49]:
		_crest(0.281,0.438,0.044,7,_median,0.033)
		_crest(0.46,0.699,0.052,13,_median,0.046,false,true)
	elif _id in [0,3]:
		_crest(0.299,0.654,0.091,18,_median,0.037,false,true)
	elif _id in [6,28]:
		_crest(0.391,0.502,0.119,10,_median,0.053)
	elif _id in [4,5,24,32]:
		_crest(0.427,0.567,0.061,10,_median,0.065)
	else:
		_crest(0.362,0.494,0.077,10,_median,0.049)
	if _id==9:
		_crest(0.364,0.88,-0.041,33,_median,0.035,false,true)
	elif _id in [6,24,28,45,49]:
		_crest(0.445,0.716,-0.052,21,_median,0.045,false,true)
	else:
		_crest(0.602 if _id==7 else 0.559,0.714 if _id==7 else 0.671,-0.047,10,_fin_color,0.065)
	for s: float in [-1,1]:
		for pelvic in [false,true]:
			var root_x: float = _gill+0.004
			var spread: float = 0.105
			if pelvic:
				root_x = 0.271 if _id in [2,8,45,49] else 0.419
				spread = 0.064
			for i in range(15):
				var u := float(i)/14.0
				var y := lerpf(-0.81,-0.94,u) if pelvic else lerpf(-0.13,-0.53,u)
				var base := _surface(root_x+u*0.033,y,s*0.93)
				var edge := 0.51+0.49*pow(maxf(0.0,sin(PI*pow(u,0.71))),0.6)
				var sweep := 0.109 if pelvic else 0.164
				var tip := base+Vector3(sweep,-0.034-u*0.034,s*spread)*edge
				_ray(base,tip,i,_fin_color,true)

# Rounded iris, limbal ring, pupil and a little corneal catchlight.
func _eye(s: float) -> void:
	var radius := 0.023 if _id in [2,8,24,28,32,47] else 0.018
	if _id==9:
		radius = 0.009
	var center := _surface(_profile[7],_profile[8],s)
	var iris := Color("#cda449")
	if _id in [1,4,5]:
		iris = Color("#dc5e2e")
	if _id in [8,11,24]:
		iris = Color("#c3d1b1")
	var pupil := Color("#0e1618")
	var count := 16
	var start := _vertices.size()
	for ring in range(6):
		var r: float = [1.18,1.01,0.91,0.6,0.54,0.22][ring]
		var z: float = [-0.48,0.15,0.31,0.48,0.51,0.61][ring]
		for i in range(count):
			var angle := TAU*i/count
			var color: Color = [_back,pupil,iris,iris.lightened(0.19),pupil,pupil][ring]
			var disc := Vector2(cos(angle),sin(angle))*r
			_point(center+Vector3(disc.x,disc.y,s*z)*radius,color,disc,2.0)
		if ring==0:
			continue
		for i in range(count):
			var a: int = start+ring*count+i
			var b: int = start+ring*count+(i+1)%count
			_triangle(a-count,a,b-count)
			_triangle(b-count,a,b)
	var apex := _point(center+Vector3(0,0,s*radius*0.64),pupil,Vector2.ZERO,2.0)
	for i in range(count):
		_triangle(apex,apex-count+(i+1)%count,apex-count+i)

# Tapered tubes for lips, the raised operculum and species-specific barbels.
func _tube(path: PackedVector3Array, width: float, tint: Color, taper: float = 0.7, gill: bool = false, jaw := 0.0) -> void:
	var start := _vertices.size()
	var cross_axis := Vector3.BACK
	for i in range(path.size()):
		var f := float(i)/(path.size()-1)
		var tangent := (path[mini(i+1,path.size()-1)]-path[maxi(i-1,0)]).normalized()
		if absf(cross_axis.dot(tangent))>0.97:
			cross_axis = Vector3.UP if absf(tangent.y)<0.96 else Vector3.RIGHT
		cross_axis = cross_axis.slide(tangent).normalized()
		var other := cross_axis.cross(tangent)
		for k in range(6):
			var a := TAU*k/6
			var p := path[i]+(cos(a)*cross_axis+sin(a)*other)*width*lerpf(1.0,taper,f)
			_point(p,tint,Vector2(f,sin(PI*f)),3.0 if gill else 4.0,1.0 if gill else 0.0,jaw)
		if i==0:
			continue
		for k in range(6):
			var a := start+6*i+k
			var b := start+6*i+(k+1)%6
			_triangle(a-6,b-6,a)
			_triangle(b-6,b,a)
	var last := _vertices.size()-6
	for i in range(1,5):
		_triangle(start,start+i+1,start+i)
		_triangle(last,last+i,last+i+1)

# The curved plate rises over a recessed gill slit with a fleshy inner
# edge. All connected strips belong to the same GPU surface as the body.
func _operculum(s: float) -> void:
	var rim := PackedVector3Array()
	for i in range(15):
		var t := float(i)/14.0
		var hinge_weight := sin(t*PI)
		var x := _gill-0.052+0.055*hinge_weight
		var y := lerpf(0.74,-0.79,t)
		for k in range(6):
			var dx: float = [-0.05,-0.029,-0.012,-0.004,0.00,0.005][k]
			var bulge: float = [0.98,1.031,1.054,1.048,1.011,0.975][k]
			var lift: float = [0.0,0.22,0.76,1.0,0.0,0.0][k]
			var tint := _side.lerp(_back,smoothstep(-0.05,0.91,y)).lerp(Color("#e8e1c8"),smoothstep(0.19,0.98,-y))
			if k==4:
				tint = Color("#67382b")
			elif k==5:
				tint = _back.darkened(0.20)
			else:
				tint = tint.lightened(0.066*lift)
			var a := _point(_surface(x+dx,y,s*bulge),tint,Vector2(t,hinge_weight),3.0,lift)
			if k>0 and i>0:
				_triangle(a-7,a-6,a-1)
				_triangle(a-1,a-6,a)
		rim.append(_surface(x-0.004,y,s*1.05))
	_tube(rim,0.0022,_side.lightened(0.105),0.56,true)

# A dark buccal floor beneath the lip slit. The upper palate stays
# attached to the skull while the lower fan follows the mandible.
func _palate() -> void:
	for bottom in [false,true]:
		var sign_y := -1.0 if bottom else 1.0
		var weight := 1.0 if bottom else 0.0
		var pivot := _point(_surface(_hinge*0.96,0.0,0.0),Color("#321e1c"))
		for i in range(11):
			var a := (float(i)/10.0-0.5)*PI
			var x := _hinge*(0.86-0.75*cos(a))
			var lip := _surface(x,0.029*sign_y,0.84*sin(a))
			var color := Color("#8a5546") if bottom else Color("#583227")
			var index := _point(lip,color,Vector2.ZERO,4.0,0.0,weight)
			if i>0:
				_triangle(pivot,index-1,index)

func _head() -> void:
	_palate()
	for s: float in [-1,1]:
		_eye(s)
		_operculum(s)
		var mouth := PackedVector3Array()
		var lip := PackedVector3Array()
		for i in range(9):
			var x := lerpf(0.003,_hinge,i/8.0)
			mouth.append(_surface(x,0.046,s*1.01))
			lip.append(_surface(x,-0.046,s*1.011))
		_tube(mouth,0.0025,_side.darkened(0.25),0.40)
		_tube(lip,0.0034,_side.lightened(0.15),0.45,false,1.0)
		if _id==9:
			var root := _surface(0.044,-0.12,s)
			_tube(PackedVector3Array([root,root+Vector3(0.024,0.001,s*0.066),root+Vector3(0.088,0.004,s*0.108),root+Vector3(0.196,-0.012,s*0.15),root+Vector3(0.332,-0.085,s*0.17)]),0.0048,_side.lightened(0.16),0.14)
			for i in range(2):
				root = _surface(0.037+i*0.039,-0.88,s)
				_tube(PackedVector3Array([root,root+Vector3(0.01,-0.026,s*0.042),root+Vector3(0.041,-0.054,s*0.064),root+Vector3(0.087+i*0.036,-0.08,s*0.074)]),0.0034,_side.lightened(0.31),0.14,false,1.0)
		elif _id in [3,4]:
			for i in range(2 if _id==3 else 1):
				var root := _surface(0.02+i*0.025,-0.28,s)
				_tube(PackedVector3Array([root,root+Vector3(0.006,-0.022,s*0.012),root+Vector3(0.026,-0.041,s*0.017)]),0.003,_fin_color,0.21,false,1.0)

func build(species_id: int, mass_kg: float) -> void:
	_id = species_id
	_profile = PROFILES.get(_id,PROFILES[1])
	_h = _profile[0]
	_w = _profile[1]
	_end = _profile[4]
	_gill = _profile[9]
	_hinge = 0.067
	if _id in [2,8,45,49]:
		_hinge = 0.131
	elif _id in [7,9]:
		_hinge = 0.191 if _id==7 else 0.096
	_back = Color(_profile[12])
	_side = Color(_profile[13])
	_median = Color(_profile[14])
	_fin_color = Color(_profile[15])
	length_m = clampf(pow(maxf(0.002,mass_kg),1.0/3.0)*float(_profile[11]),0.055,2.3)
	if not _used.has(_id):
		var shared: ArrayMesh = _shapes[_id].get_ref() if _shapes.has(_id) else null
		if not shared:
			shared = _model()
			_shapes[_id] = weakref(shared)
		_used[_id] = shared
	var body: ArrayMesh = _used[_id]
	if skin_material==null:
		skin_material = ShaderMaterial.new()
		var program: Shader = _program.get_ref() if _program else null
		if not program:
			program = Shader.new()
			program.code = SKIN
			_program = weakref(program)
		skin_material.shader = program
		material_override = skin_material
	skin_material.set_shader_parameter("species",_id)
	skin_material.set_shader_parameter("length_m",length_m)
	skin_material.set_shader_parameter("gill_end",_gill)
	skin_material.set_shader_parameter("jaw_hinge",_hinge)
	_strike = 0.0
	set_turn(0.0)
	skin_material.set_shader_parameter("aspect",_h)
	skin_material.set_shader_parameter("scale_rows",float(_profile[10]))
	mesh = body
	var bounds := body.get_aabb()
	custom_aabb = AABB(bounds.position*length_m,bounds.size*length_m)
	extra_cull_margin = length_m*0.37
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pose(0.0,0.0)

func _model() -> ArrayMesh:
	_body()
	_head()
	_fins()
	for i in range(_normals.size()):
		_normals[i] = _normals[i].normalized()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_TEX_UV2] = _part
	arrays[Mesh.ARRAY_INDEX] = _indices
	var body := ArrayMesh.new()
	body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	_vertices.clear()
	_normals.clear()
	_colors.clear()
	_uv.clear()
	_part.clear()
	_indices.clear()
	return body

func pose(elapsed_s: float, effort: float) -> void:
	if skin_material==null:
		return
	_effort = clampf(effort,0.0,1.0)
	var rate := clampf(1.42/sqrt(length_m),1.1,4.1)
	var phase := elapsed_s*TAU*rate
	var cycle := elapsed_s*TAU*clampf(0.68/sqrt(length_m),0.66,1.91)+_id*1.9
	_inhalation = 0.5+0.5*sin(cycle)
	skin_material.set_shader_parameter("phase",fposmod(phase+0.37*sin(cycle),TAU))
	skin_material.set_shader_parameter("amplitude",lerpf(0.016,0.13,_effort))
	# Buccal intake precedes opening of the opercular valves.
	var vent := (0.5+0.5*sin(cycle-1.92))*(0.53+0.47*_effort)
	skin_material.set_shader_parameter("vent",vent)
	_update_jaw()

func _update_jaw() -> void:
	var breath := 0.013+(0.044+0.055*_effort)*_inhalation
	var limit := 0.53 if _id==7 else (0.61 if _id in [2,8,9,45,49] else 0.49)
	skin_material.set_shader_parameter("jaw_angle",lerpf(breath,limit,_strike))

func set_mouth(amount: float) -> void:
	_strike = clampf(amount,0.0,1.0)
	if skin_material:
		_update_jaw()

func set_turn(amount: float) -> void:
	if skin_material:
		skin_material.set_shader_parameter("steering",clampf(amount,-1.0,1.0))
