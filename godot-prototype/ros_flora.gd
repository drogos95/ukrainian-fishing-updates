extends RefCounted
# Ros, in metres. Keep a common seed for the terrain, walking and previews.
# Only the central silhouettes are permanently resident. Finer layers are
# partitioned by ros_lod using their parent tree, not each twig's centre.
const SEED: int = 172047
# Baked by integration/bake-ros-canopy.gd. No per-tree texture creation.
const CANOPY := preload("res://materials/canopy.png")

class Batch:
	var poses: Array[Transform3D] = []
	var tints: Array[Color] = []
	var bends := PackedColorArray()
	var anchors := 0
	var principal: Dictionary[Vector3,bool] = {}
	var stand := Vector2.INF
	var owners := PackedVector2Array()
	var root_y := -1.0

	# RGB is the pigment. The two halves of A distinguish birch or willow
	# from other trees, and give every joint of the same tree its root Y.
	# Unmarked stones, grass and distant instances keep their original A.
	func anchored(tint: Color) -> Color:
		if root_y>=0.0:
			tint.a = (0.0 if tint.a<0.5 else 0.5)+clampf((root_y+0.25)/22.0,0.01,0.48)
		return tint

	func add(position: Vector3, size: Vector3, tint: Color, yaw: float) -> void:
		var axes := Basis(Vector3.UP,yaw)*Basis.from_scale(size)
		poses.append(Transform3D(axes,position))
		tints.append(anchored(tint))
		if stand.is_finite():
			owners.append(stand)

	# Keep one leafy silhouette per shrub or tree under all quality
	# presets. Only the outer boughs are eligible for random thinning.
	func crown(position: Vector3, size: Vector3, tint: Color, yaw: float) -> void:
		add(position,size,tint,yaw)
		_exchange(poses.size()-1,anchors)
		anchors += 1

	func _exchange(i: int, j: int) -> void:
		if not owners.is_empty():
			var parent := owners[i]
			owners[i] = owners[j]
			owners[j] = parent
		var pose: Transform3D = poses[i]
		var tint: Color = tints[i]
		poses[i] = poses[j]
		tints[i] = tints[j]
		poses[j] = pose
		tints[j] = tint

	func branch(a: Vector3, b: Vector3, diameter: float, tint: Color) -> void:
		var span := b-a
		var y := span.normalized()
		var x := y.cross(Vector3.FORWARD if absf(y.z)<0.98 else Vector3.RIGHT).normalized()
		var axes := Basis(x*diameter,span,x.cross(y)*diameter)
		poses.append(Transform3D(axes,(a+b)*0.5))
		tints.append(anchored(tint))
		if stand.is_finite():
			owners.append(stand)

	# One continuous tapered surface, with a ring exactly at the branch
	# junction. The fork offset is stored once, only on permanent trunks.
	func stem(a: Vector3, fork: Vector3, b: Vector3, diameter: float, tint: Color) -> void:
		var bend := (fork-a.lerp(b,0.4))/a.distance_to(b)
		bends.append(Color(0.5+bend.x,0.5+bend.y,0.5+bend.z,0.5))
		branch(a,b,diameter,tint)
		_exchange(poses.size()-1,anchors)
		anchors += 1

	func publish(scene, label: String, mesh: Mesh) -> void:
		# A shortened MultiMesh must thin the whole bank evenly instead of
		# dropping the last stretch of the river or a complete shore.
		if label=="BankGrasses" or label=="BranchFoliage":
			var order := RandomNumberGenerator.new()
			order.seed = 8531
			for i in range(poses.size()-1,anchors,-1):
				_exchange(i,order.randi_range(anchors,i))
		if not principal.is_empty():
			# Each sector shortens its own prefix on small devices. Keep
			# the leaves on the largest forks ahead of the fine twigs.
			var front := anchors
			for i in range(anchors,poses.size()):
				if principal.has(poses[i].origin):
					_exchange(i,front)
					front += 1
		scene.lod.prefix(label,anchors,owners)
		scene.plant_batch(label,mesh,poses,tints,bends)

static func build(scene) -> void:
	var rng := RandomNumberGenerator.new()
	var wood := Batch.new()
	var crowns := Batch.new()
	var leaves := Batch.new()
	var reeds := Batch.new()
	var grass := Batch.new()
	var stones := Batch.new()
	for far_bank: bool in [false,true]:
		# Distinct streams keep the tree locations stable when the ground
		# cover density or the other bank changes.
		rng.seed = SEED + (100 if far_bank else 0)
		_grove(scene,rng,far_bank,wood,crowns,leaves)
		rng.seed = SEED + (101 if far_bank else 1)
		_shore(scene,rng,far_bank,grass,reeds,stones)
	_landing(scene,grass,reeds,stones)
	_verge(scene,grass,stones)
	_willow(scene,wood,crowns,leaves)
	preload("res://ros_skyline.gd").ridge_gardens(scene,crowns,leaves)
	scene.weather._mist.capture(crowns.poses)
	preload("res://ros_soil.gd").bake_shade(scene,crowns.poses)
	var stem := CylinderMesh.new()
	stem.radial_segments = 8
	stem.rings = 3
	stem.bottom_radius = 0.5
	stem.top_radius = 0.15
	stem.height = 1.0
	stem.cap_bottom = false
	stem.cap_top = false
	wood.publish(scene,"TreeTrunks",stem)
	crowns.publish(scene,"TreeAndShrubCrowns",crown_core())
	leaves.publish(scene,"BranchFoliage",_sprays())
	grass.publish(scene,"BankGrasses",_blades(false))
	reeds.publish(scene,"ShoreReeds",_blades(true))
	stones.publish(scene,"RiverStones",_clump(5,0.22))
	_detail_tiles(scene)

# Shared displacement keeps a branch socket attached even where a thin
# branch joins the upper stem. Evaluate before deformation, in world metres.
# The outer groves and driftwood are unmarked and require no bending.
const TREE_WIND := """
uniform float wind = 0.35;
vec2 flex(vec3 point,float code) {
	if (code>=0.99) { return vec2(0.0); }
	float reach = clamp(point.y-22.0*mod(code,0.5)+0.25,0.0,9.0);
	float pulse = sin(1.31*TIME-0.064*point.x+0.032*point.z);
	float sway = 0.48+0.51*pulse+0.33*sin(1.91*TIME-0.26*point.x+0.18*point.z);
	return vec2(0.0042,-0.0025)*reach*reach*wind*sway;
}
"""

# Roughness texture shared by bark and the dense, shaded heart of each
# tree. Leaf clusters in front of it contribute actual gaps and silhouettes.
const BARK := """shader_type spatial;
render_mode world_vertex_coords,specular_disabled;
""" + TREE_WIND + """
uniform sampler2D ridges : filter_linear_mipmap, repeat_enable;
uniform sampler2D bark_map : source_color, filter_linear_mipmap, repeat_enable;
uniform bool photo = false;
varying vec2 bark_uv;
varying float foot;
void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 axis = MODEL_MATRIX[1].xyz;
	float height = length(axis);
	bool bole = abs(INSTANCE_CUSTOM.w-0.5)<0.01;
	// Only permanent trunks have bend data. Sticks, submerged logs,
	// roots and distant wood share this material but have no socket.
	if (bole) {
		vec3 offset = height*(INSTANCE_CUSTOM.xyz-vec3(0.5));
		float ring = clamp(0.5+dot(VERTEX-centre,axis)/dot(axis,axis),0.0,1.0);
		vec3 radial = VERTEX-centre-axis*(ring-0.5);
		// Concentrate a ring at the collar and keep the third at the fork.
		// From there each branch socket lies on the same line as its parent.
		float t = ring<0.30 ? ring*0.328 : ring*1.2-0.2;
		float bend = min(t/0.4,(1.0-t)/0.6);
		float base = 1.0-smoothstep(0.0,0.16,t);
		float flutes = sin(18.84956*UV.x+COLOR.a*46.0);
		// Follow the grain through a slight swell at the first union.
		float knot = (1.0-smoothstep(0.0,0.27,abs(t-0.4)))*(0.07+0.045*flutes);
		VERTEX += axis*(t-ring)+offset*bend+radial*(base*(0.37+0.16*flutes)+knot);
		vec3 tangent = normalize(axis+offset*mix(2.5,-1.66667,smoothstep(0.18,0.62,t)));
		vec3 n = normalize(radial);
		NORMAL = normalize(n+tangent*(0.028+0.22*base-dot(n,tangent)));
	}
	float rise = VERTEX.y-22.0*mod(COLOR.a,0.5)+0.25;
	foot = COLOR.a<0.99 ? 1.0-smoothstep(-0.04,0.62,rise) : 0.0;
	VERTEX.xz += flex(VERTEX,COLOR.a);
	if (bole) {
		// Keep the long grooves in proportion on slim birches. An entire
		// turn in U keeps both copies of the cylinder seam coincident.
		float scale = clamp(0.31/length(MODEL_MATRIX[0].xyz),0.94,2.35);
		bark_uv = vec2(UV.x,-VERTEX.y*scale)+fract(COLOR.a*vec2(94.0,31.0));
	} else {
		bark_uv = UV*vec2(1.0,height*1.23)+fract(centre.xz*vec2(0.84,0.29));
	}
}
void fragment() {
	float furrow = texture(ridges,bark_uv*vec2(1.3,0.36)).r;
	vec3 wood = COLOR.rgb*(0.70+0.60*furrow);
	vec3 detail = vec3(0.40);
	if (photo) {
		detail = texture(bark_map,bark_uv).rgb;
		wood *= 0.63+1.14*detail;
	}
	// Birch bark has horizontal lenticels over the vertical relief.
	if (COLOR.a < 0.5) {
		float fissure = texture(ridges,bark_uv*vec2(0.60,1.92)).r;
		float scar = smoothstep(0.57,0.74,fissure+0.20*(furrow-0.5));
		vec3 birch = COLOR.rgb*(0.51+0.44*detail.g+0.28*furrow);
		wood = mix(birch,vec3(0.145,0.135,0.115),scar*0.88);
	}
	// Perturb close bark from the sampled relief, no extra map or tap.
	// Fade before individual grooves become smaller than a pixel.
	float grain = detail.g+0.16*furrow;
	vec3 grad = vec3(dFdx(grain),dFdy(grain),0.0);
	float relief = 1.0-smoothstep(1.5,34.0,dot(VERTEX,VERTEX));
	NORMAL = normalize(NORMAL-(grad-NORMAL*dot(grad,NORMAL))*relief*1.36);
	float moss = smoothstep(0.41,0.76,furrow)*(0.25+foot*0.7);
	ALBEDO = mix(wood,wood*vec3(0.56,1.08,0.38),moss)*(1.0-0.28*foot);
	ROUGHNESS = 0.94;
	SPECULAR = 0.09;
}
"""
const PEBBLE := """shader_type spatial;
uniform sampler2D stone_map : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 rock;
void vertex() {
	// Shade the skirt where each stone meets the ground.
	vec3 root = MODEL_MATRIX[3].xyz;
	float seam = sin(3.41*root.x-4.2*root.z);
	VERTEX.x += 0.15*seam*VERTEX.y;
	VERTEX.y += 0.14*seam*VERTEX.z;
	rock = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	COLOR.rgb *= mix(0.42,1.0,smoothstep(-0.12,0.26,VERTEX.y));
}
void fragment() {
	vec2 p = rock.xz+rock.y*vec2(0.74,-0.62);
	vec3 texture_color = texture(stone_map,p*1.93).rgb;
	float line = rock.y+0.04*(texture_color.g-0.3);
	float damp = 1.0-smoothstep(0.015,0.133,line);
	float algae = damp*smoothstep(0.31,0.52,texture_color.g);
	ALBEDO = COLOR.rgb*(vec3(0.19)+1.46*texture_color)*(1.0-0.37*damp);
	ALBEDO *= mix(vec3(1.0),vec3(0.59,0.91,0.53),algae);
	SPECULAR = 0.17+0.30*damp;
	ROUGHNESS = 0.96-0.56*damp+0.18*algae;
}
"""
const CROWN := """shader_type spatial;
render_mode world_vertex_coords,specular_disabled;
""" + TREE_WIND + """
uniform sampler2D ridges : filter_linear_mipmap, repeat_enable;
uniform sampler2D canopy : filter_linear_mipmap, repeat_enable;
varying vec2 plane;
void vertex() {
	// The same hollow crown is instanced hundreds of times along both
	// bends. Break up the outline in local space, including on the coarse
	// five-sided distant core. The mask remains pinned to each tree.
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 arm = VERTEX-root;
	float h = max(0.01,length(MODEL_MATRIX[1].xyz));
	float v = arm.y/h;
	float phase = dot(root.xz,vec2(1.93,-2.81));
	float side = sin(phase + dot(arm,vec3(4.07,7.9,6.4)));
	float off = cos(phase*2.1+v*3.92);
	VERTEX.xz += arm.xz*0.21*side + MODEL_MATRIX[0].xz*off*(0.07+v*0.13);
	VERTEX.y += side*0.067*h;
	// Use a tilted projection per clump so the grain does not line up
	// across the bank. The same positions drive mirror and main views.
	vec2 along = normalize(MODEL_MATRIX[0].xz);
	plane = vec2(dot(arm.xz,along),arm.y+0.51*dot(arm.xz,vec2(-along.y,along.x)))+root.xz*0.31;
	VERTEX.xz += flex(VERTEX,COLOR.a);
	// Dark, cool lower branches carry the weight of the canopy even on
	// devices running without dynamic shadows.
	COLOR.rgb *= mix(vec3(0.38,0.48,0.55),vec3(0.87,0.92,0.76),clamp(0.5+v,0.0,1.0));
}
void fragment() {
	// A leaf-scale pattern breaks up the broad shadow masses. Solid inner
	// clumps remain visible even when distant boughs are thinned.
	float tuft = texture(ridges,plane*0.21).r;
	vec2 spray = texture(canopy,plane*vec2(0.22,0.43)).rg;
	float edge = 1.0-abs(dot(normalize(NORMAL),VIEW));
	float density = tuft*0.65+spray.r*0.35;
	if (density<0.275+0.45*edge) { discard; }
	float lit = smoothstep(0.28,0.78,tuft*0.58+spray.g*0.65);
	ALBEDO = COLOR.rgb*mix(vec3(0.53,0.67,0.73),vec3(1.34,1.32,1.07),lit);
	ROUGHNESS = 0.98;
	SPECULAR = 0.08;
}
"""
const BOUGHS := """shader_type spatial;
render_mode cull_disabled,world_vertex_coords,specular_disabled;
uniform sampler2D leaves : filter_linear_mipmap, repeat_disable;
""" + TREE_WIND + """
void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	// UV2 carries the horizontal axis of this individual spray. Give
	// each facet its own tile, light and sweep, including in reflections.
	float pick = fract(centre.y*1.73+centre.x*0.73-centre.z*2.83+dot(UV2,vec2(0.73,0.37)));
	float along = pick>0.5 ? UV.x : 1.0-UV.x;
	float across = UV.x-0.5;
	UV.x = (step(0.5,fract(pick*2.0))+0.007+along*0.986)*0.5;
	float a = dot(centre.xz,vec2(0.68,0.39));
	// Offset irregular tufts along each branch without adding cards.
	float split = sin(a*3.81+dot(VERTEX-centre,vec3(2.3,-1.82,1.29)));
	COLOR.rgb *= mix(vec3(0.68,0.74,0.81),vec3(0.97,0.96,0.92),clamp(1.12-UV.y+0.22*split,0.0,1.0));
	float gust = 1.0+0.22*sin(0.65*TIME)+0.27*sin(1.31*TIME-0.064*centre.x+0.032*centre.z);
	float wave = gust*(sin(a-TIME*2.3)+sin(a*1.42-TIME*3.82)*0.4);
	float rustle = sin(TIME*5.7+dot(VERTEX,vec3(2.7,1.3,-0.8)));
	if (COLOR.a<0.5) {
		// Spring out of the socket, then droop. The middle row of the
		// first two fans carries the bow. Short, oblique sprays overlap
		// longer ones without three identical lines ending at one height.
		vec2 axis = MODEL_MATRIX[0].xz*UV2.x+MODEL_MATRIX[2].xz*UV2.y;
		vec2 outwards = vec2(-axis.y,axis.x);
		float t = UV.y;
		float bow = 4.0*t*(1.0-t);
		float fall = t*(0.86+0.26*pick+0.23*across*split);
		float width = 0.44+0.89*t+0.42*bow;
		VERTEX = centre;
		VERTEX.y += MODEL_MATRIX[1].y*(0.43-fall);
		VERTEX.xz += axis*(across*width+t*(pick-0.5)*0.81);
		VERTEX.xz += outwards*((0.24+0.31*pick)*bow+0.35*t);
		VERTEX.xz += vec2(0.29,-0.15)*wind*t*t*(0.56+wave+rustle*0.23);
		VERTEX.y += t*t*(0.067*wind*wave*wave-0.043*split);
		// No horizontal top card on a hanging shoot.
		if (dot(UV2,UV2)<0.01) { VERTEX = centre; }
		COLOR.rgb *= vec3(0.94,0.98,1.03)*(0.87+0.24*pick);
	} else {
		// Offset the apex of each leafy spray. Offsets are continuous in
		// world space, independent of the instance order used by LOD.
		float arch = 1.0-UV.y;
		VERTEX.y += arch*min(0.26,length(VERTEX-centre)*0.17)*sin(a+VERTEX.z*2.2);
		VERTEX.xz += vec2(sin(a),cos(a))*arch*0.081;
		VERTEX.xyz += (VERTEX-centre)*(0.18*split);
	}
	// Light follows the volume of the entire cluster, including the
	// undersides of its crossed planes. Keep normals in world space.
	vec3 radial = VERTEX-centre;
	radial.y = radial.y*(COLOR.a<0.5 ? 0.31 : 0.86)+0.31*MODEL_MATRIX[1].y;
	NORMAL = normalize(radial+NORMAL*0.047);
	// Flex the deformed socket, so wind never separates it from its limb.
	VERTEX.xz += flex(VERTEX,COLOR.a)+vec2(0.068,-0.042)*wind*(wave+0.31*rustle)*min(1.0,length(VERTEX-centre))*(COLOR.a<0.5 ? UV.y : 1.0);
}
void fragment() {
	bool willow = COLOR.a<0.5;
	vec3 sprig = texture(leaves,UV).rgb;
	float cover = willow ? sprig.b : sprig.r;
	float dist2 = dot(VERTEX,VERTEX);
	float far_view = smoothstep(16.0,1050.0,dist2);
	// A wider, irregular opening between leaves near the viewer. Keep
	// the long willow cords visible at low mip levels across the river.
	float threshold = willow ? mix(0.32,0.205,far_view)+0.082*UV.y : mix(0.61-0.095*sprig.g,0.39,far_view);
	// Thin, nearly edge-on sheets must not become solid pointed streaks
	// when the sampler switches to the coarsest mip.
	vec2 local = UV*vec2(2.0,1.0);
	vec2 gx = dFdx(local);
	vec2 gy = dFdy(local);
	float area = max(0.00000002,abs(gx.x*gy.y-gy.x*gx.y));
	float extent = dot(gx,gx)+dot(gy,gy);
	// Preserve thin upright poplars and the long willow tassels.
	float stretch = extent/(area*(willow ? 2.1 : 1.0));
	threshold += 0.68*smoothstep(3.4,6.8,stretch);
	threshold += 0.14*smoothstep(0.028,0.26,extent);
	if (cover < threshold) { discard; }
	float tone = willow ? 0.27+0.76*sprig.b : sprig.g/max(0.39,sprig.r);
	float twig = willow ? 0.0 : 1.0-smoothstep(0.085,0.25,tone);
	float lightness = (0.43+0.91*tone)*(1.0-0.11*UV.y);
	vec3 green = mix(vec3(0.72,0.84,0.99),vec3(1.01,1.02,0.93),tone);
	// Leaf undersides catch light filtering through the crown.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
		green *= vec3(0.89,0.94,1.01);
	}
	ALBEDO = mix(COLOR.rgb*green*lightness,vec3(0.165,0.125,0.079),twig);
	BACKLIGHT = ALBEDO*vec3(0.14,0.18,0.10)*(1.0-twig);
	ROUGHNESS = 0.92;
	SPECULAR = 0.16;
}
"""

static func _mat(source: String, uniform_name: String, tile: Texture2D) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = source
	mat.set_shader_parameter(uniform_name,tile)
	return mat

static func _detail_tiles(scene) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = SEED
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.frequency = 0.14
	noise.fractal_octaves = 3
	var texture := noise.get_seamless_image(128,128,false,false,0.18)
	texture.generate_mipmaps()
	var ridges := ImageTexture.create_from_image(texture)
	for batch in scene.vegetation_batches:
		match batch.name:
			&"TreeTrunks":
				var bark := _mat(BARK,"ridges",ridges)
				if ResourceLoader.exists("res://materials/bark.jpg"):
					bark.set_shader_parameter("bark_map",load("res://materials/bark.jpg"))
					bark.set_shader_parameter("photo",true)
				batch.material_override = bark
			&"RiverStones":
				if ResourceLoader.exists("res://materials/stone.jpg"):
					batch.material_override = _mat(PEBBLE,"stone_map",load("res://materials/stone.jpg"))
			&"TreeAndShrubCrowns":
				var core := _mat(CROWN,"ridges",ridges)
				core.set_shader_parameter("canopy",CANOPY)
				batch.material_override = core
			&"BranchFoliage":
				batch.material_override = _mat(BOUGHS,"leaves",CANOPY)
				batch.extra_cull_margin = 0.93

# Three offset, crossing sprays and a tilted cap. Every card has its own
# gradient of outward normals, keeping the bough round in directional light.
static func _sprays(coarse := false) -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var index := 0
	for i in range(2 if coarse else 4):
		var a := i*PI/(2.0 if coarse else 3.0)+0.19*sin(i*3.9)
		var x := Vector3(cos(a),0.0,sin(a))
		var y := (Vector3.UP+x*(0.27*cos(i*2.31))+x.cross(Vector3.UP)*0.2).normalized() if i!=3 else Vector3(0,0.33,0.91)
		var origin := x.cross(y)*(0.085 if i!=3 else -0.09)
		mesh.set_uv2(Vector2(x.x,x.z) if i!=3 else Vector2.ZERO)
		# Two bent planes and two flat ones have the same triangle
		# budget as the previous centre fans. The extra centre edge
		# lets the whole bough curve without pinching the atlas.
		var spans := 2 if not coarse and i<2 else 1
		for row in range(spans+1):
			var t := float(row)/spans
			for side in range(2):
				var p := (x*(side-0.5)+y*(0.5-t))*1.23
				if spans==2 and row==1:
					p += x.cross(y)*(0.135+0.092*side+0.048*i)
				mesh.set_normal((p+Vector3.UP*0.34).normalized())
				mesh.set_color(Color.WHITE.darkened(0.18*t))
				mesh.set_uv(Vector2(side,t))
				mesh.add_vertex(origin+p)
			if row>0:
				for k: int in [0,1,3,0,3,2]:
					mesh.add_index(index+k)
				index += 2
		index += 2
	return mesh.commit()


static func _ground(scene, x: float, inland: float, far_bank: bool) -> Vector3:
	var z: float = scene.terrain.far_z(x)-inland if far_bank else scene.terrain.near_z(x)+inland
	return Vector3(x,scene.terrain.height_at(Vector2(x,z)),z)

# The reference spot has a tuft on the left and a low lip of stones.
# Keep the centre open for casts and for following the angler from behind.
static func _landing(scene, grass: Batch, reeds: Batch, stones: Batch) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED+300
	for i in range(7):
		var root := _ground(scene,rng.randf_range(-1.34,-0.98),rng.randf_range(0.18,0.48),false)
		scene.vegetation_roots.append(root)
		var h := rng.randf_range(0.77,1.48)
		reeds.add(root,Vector3(0.47,h,0.47),Color("#8c9c54").darkened(rng.randf()*0.22),rng.randf()*TAU)
	for i in range(27):
		var x := rng.randf_range(-1.28,1.06)
		var root := _ground(scene,x,rng.randf_range(0.56,0.86),false)
		scene.vegetation_roots.append(root)
		var h := rng.randf_range(0.11,0.32)+0.16*absf(x)
		grass.add(root,Vector3(0.23,h,0.23),Color("#a3b757").darkened(rng.randf()*0.24),rng.randf()*TAU)
	stones.add(_ground(scene,-0.72,0.26,false),Vector3(0.59,0.45,0.45),Color("#867866"),0.36)
	stones.add(_ground(scene,-0.40,0.34,false),Vector3(0.42,0.24,0.30),Color("#a0917c"),1.14)

# The bank in the photograph has irregular rows of weeping willows and
# dark trees behind them. The terrace between x=5.4 and 11.7 stays open.
static func _willow(scene, wood: Batch, crowns: Batch, leaves: Batch) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED+612
	for place: Vector3 in [
		Vector3(-0.79,1.91,3.42),Vector3(-8.84,1.15,3.85),
		Vector3(-14.3,2.67,6.24),Vector3(15.18,2.66,6.14),Vector3(23.50,1.65,5.26),
		Vector3(-35.20,2.06,6.84),Vector3(48.4,1.7,6.21),
		Vector3(-60.53,1.87,7.12)]:
		var root := _ground(scene,place.x,place.y,true)
		var h := place.z
		scene.vegetation_roots.append(root)
		# Older willows split low, lean over the river and carry a heavier
		# crown to the water side. Derive the habit from the site, leaving
		# the original placement stream untouched.
		var lean := sin(place.x*2.37)
		var fork := root+Vector3(0.082*lean,0.22+0.035*lean,0.059)*h
		var trunk := fork+Vector3(-0.041*lean,0.34,0.048+0.035*cos(place.x))*h
		var bark := Color("#483a2d").lerp(Color("#6a5b44"),0.42+0.31*lean)
		wood.root_y = root.y
		leaves.root_y = root.y
		crowns.root_y = root.y
		wood.stand = Vector2(root.x,root.z)
		leaves.stand = wood.stand
		wood.stem(root-Vector3.UP*0.11,fork,trunk,0.078*h,bark)
		crowns.add(trunk,Vector3(0.48,0.36,0.39)*h,Color("#43582d"),place.x)
		var willow_green := Color("#47633b").lerp(Color("#809953"),0.42+0.32*lean)
		for i in range(10):
			var a := i*2.4+place.x+0.26*sin(1.81*i+lean)
			var direction := Vector3(cos(a),0,sin(a))
			# A river-facing side spreads over the shallows. Upper stems
			# rise more steeply in the lee of the heavier outer branches.
			var drape := 0.5+0.5*cos(a+lean*1.7)
			var radius := h*rng.randf_range(0.22,0.40)*(1.07-0.023*i+0.16*direction.z+0.15*drape)
			var rise := h*(0.23+0.021*i+0.035*sin(3.14*a)-0.054*drape)
			var origin := fork.lerp(trunk,i/11.0)
			var bend := direction.rotated(Vector3.UP,0.39*sin(a*2.17))
			var elbow := origin+bend*radius*0.48+Vector3.UP*rise
			var tip := origin+direction*radius+Vector3.UP*(rise-h*(0.055+0.047*cos(1.83*a)))
			var gauge := h*(0.029-0.0018*i)
			wood.branch(origin,elbow,gauge,bark)
			wood.branch(elbow.lerp(origin,0.047),tip,gauge*0.62,bark)
			# Small hanging forks following the weight of the outer bough.
			var joint := elbow.lerp(tip,0.64)
			var side := direction.rotated(Vector3.UP,1.17 if i%2==0 else -1.17)
			var shoot := joint+(side*0.14+direction*0.087-Vector3.UP*0.062)*h
			wood.branch(joint,shoot,gauge*0.36,bark)
			var tint := willow_green.lerp(Color("#91a765"),0.30*rng.randf()+0.028*i)
			var crest := elbow.lerp(tip,0.47)+Vector3.UP*h*(0.072-0.046*drape)
			var fan := Vector3(0.33+0.058*drape,0.26+0.054*cos(a),0.33)*h
			# Alternating crests bridge the spaces between draping ends
			# even when dense foliage sectors have been unloaded.
			if i%2==0:
				leaves.crown(crest,fan,tint,a)
			else:
				leaves.add(crest,fan,tint,a)
			# Lower branches retain one hanging spray even in the low tier.
			# Alpha distinguishes the drooping shoots from the crest.
			tint.a = 0.25
			for row in range(2):
				var end := tip if row==0 else shoot
				var length := (end.y-root.y)*rng.randf_range(0.56,0.93)*(0.89+0.14*drape)
				var width := h*(0.184-0.048*row+0.026*sin(a*1.75))
				length = minf(length,width*(3.24+0.47*sin(1.81*a)))
				var size := Vector3(width,length,width*(0.87+0.10*cos(a)))
				var position := end-Vector3.UP*length*0.40
				if row == 0 and i<7:
					leaves.crown(position,size,tint,a)
				else:
					leaves.add(position,size,tint.darkened(0.12*row),a+0.72*row)
	# Screen the straight base of the hill. The low front row leaves both
	# domes above the canopy when looking across from the angler's bank.
	for place: Vector3 in [
		Vector3(-10.9,7.0,7.6),Vector3(-8.45,10.7,4.21),
		Vector3(-5.14,7.18,3.19),Vector3(-2.89,11.3,2.77),
		Vector3(-1.1,10.50,3.32),Vector3(2.66,10.33,2.91),
		Vector3(4.8,8.21,3.48),Vector3(6.47,11.4,6.71),Vector3(8.1,14.7,7.9),
		Vector3(9.36,11.54,6.26),Vector3(12.75,6.43,7.42)]:
		var root := _ground(scene,place.x,place.y,true)
		scene.vegetation_roots.append(root)
		var h := place.z
		var bark := Color("#463c32")
		var fork := root+Vector3(0.062*cos(place.x),0.31+0.058*sin(place.x),-0.022)*h
		var top := fork+Vector3(rng.randf_range(-0.45,0.45),h*0.35,0.2)
		wood.root_y = root.y
		leaves.root_y = root.y
		crowns.root_y = root.y
		wood.stand = Vector2(root.x,root.z)
		leaves.stand = wood.stand
		wood.stem(root-Vector3.UP*0.09,fork,top,h*0.036,bark)
		var shade := Color("#2d4737").lerp(Color("#587840"),rng.randf())
		var spread := 0.48+0.08*cos(place.x*2.1)
		crowns.add(top,Vector3(spread,0.32,0.42)*h,shade.darkened(0.19),place.x)
		leaves.crown(top,Vector3(spread*1.14,0.46,0.51)*h,shade,place.x)
		for i in range(7):
			var a := place.x+i*2.4
			var start := fork.lerp(top,i/8.0)
			var radius := (0.54-0.027*i+0.094*sin(a*2.3))*spread
			var end := start+Vector3(cos(a)*radius,rng.randf_range(0.08,0.21),sin(a)*radius)*h
			wood.branch(start,end,h*(0.014-0.0014*i),bark)
			var tuft := Vector3(0.37+0.07*sin(a),0.28+0.059*cos(a),0.38)
			leaves.add(end,tuft*h,shade.lerp(Color("#91a356"),0.055*i),a)

	# A low, uneven fringe of blackthorn and dogwood sits in front of the
	# hill. The first row of the promenade and both towers stay unobstructed.
	for i in range(19):
		var x := -9.4+i*0.73+rng.randf_range(-0.25,0.25)
		var root := _ground(scene,x,rng.randf_range(4.2,7.1),true)
		scene.vegetation_roots.append(root)
		var h := rng.randf_range(0.68,1.55)+0.32*cos(x*2.05)
		var width := rng.randf_range(1.55,2.14)
		var centre := root+Vector3.UP*(h*0.43)
		var tint := Color("#344f38").lerp(Color("#748543"),rng.randf())
		var size := Vector3(width,h,width*0.77)
		crowns.root_y = root.y
		crowns.add(centre,size*0.72,tint.darkened(0.23),x)
		leaves.root_y = root.y
		leaves.stand = Vector2(root.x,root.z)
		leaves.crown(centre,size*1.22,tint,x*2.74)

# The walkable front row has three established trees by the approaches.
# Keep these at their actual metre coordinates. Spread the rest around
# the clear casting area rather than clumping at one end of the trail.
const TRAIL_TREES := [
	Vector2(-77.8,6.3),Vector2(-66.1,8.0),Vector2(-55.7,5.7),Vector2(-44.3,7.7),
	Vector2(-33.8,6.1),Vector2(-21.5,8.0),Vector2(-9.74263,6.37019),
	Vector2(12.76908,6.36926),Vector2(23.29160,6.30612),Vector2(35.0,7.8),
	Vector2(45.6,5.9),Vector2(56.1,7.3),Vector2(68.5,6.7),Vector2(78.4,8.3)
]

# Stagger the inland rows. A separate stream controls the positions so
# changing a leaf, or its level of detail, cannot move a collision shape.
static func _stand_sites(far_bank: bool, row: int) -> Array[Vector2]:
	var sites: Array[Vector2] = []
	if not far_bank and row==0:
		sites.assign(TRAIL_TREES)
		return sites
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED+782+row+(40 if far_bank else 0)
	var count: int = [14,12,14,13][row] if far_bank else [14,16,15][row]
	for i in count:
		var d := 5.7+row*(5.0+row)+rng.randf_range(0.0,3.4+row*0.77)
		var x: float
		if far_bank:
			# Leave the original sightlines to the towers and promenade.
			var left := i<(count>>1)
			var half := (count>>1) if left else count-(count>>1)
			var index := (count>>1)-1-i if left else i-(count>>1)
			var margin := (14.3+0.17*d) if left else (12.9+0.10*d)
			x = lerpf(margin,78.0,(float(index)+0.28*(row%2))/(half-0.72))
			x *= -1.0 if left else 1.0
		else:
			x = lerpf(-77.0,77.0,float(i)/(count-1))
		x += rng.randf_range(-1.76,1.76)
		sites.append(Vector2(x,d))
	return sites

static func _grove(scene, rng: RandomNumberGenerator, far_bank: bool, wood: Batch, crowns: Batch, leaves: Batch) -> void:
	var shoots := PackedVector3Array()
	var clusters := PackedVector3Array()
	shoots.resize(5)
	clusters.resize(5)
	for row in range(4 if far_bank else 3):
		for site in _stand_sites(far_bank,row):
			var root := _ground(scene,site.x,site.y,far_bank)
			var h := rng.randf_range(4.1,7.8)+1.45*row
			# Clusters belong to a species so height and breadth read as a
			# coherent stand. Split long poplar crowns into compact tiers.
			var stand := sin(root.x*0.24+row*2.62)+cos(root.z*0.63)*0.48
			var poplar := stand>0.74
			var birch := stand< -0.51
			var diameter := h*rng.randf_range(0.030,0.047)*(0.72 if birch or poplar else 1.0)
			if poplar:
				h *= 1.23
			var bark := Color("#483c32").lerp(Color("#8a775e"),rng.randf())
			var tint := Color("#2e4936").lerp(Color("#6b864c"),rng.randf())
			if birch:
				# Birch bark darkens at the base and on younger outer twigs.
				bark = bark.lerp(Color("#c4bfab"),0.64+0.17*cos(root.x))
				bark.a = 0.2
				tint = tint.lerp(Color("#8b9e4f"),0.39+0.12*sin(root.z))
			elif poplar:
				tint = tint.lerp(Color("#426449"),0.42)
			var yaw := rng.randf()*TAU
			var lean := rng.randf_range(0.04,0.14)
			var width := rng.randf_range(0.38,0.68)*h
			for i in shoots.size():
				shoots[i] = Vector3(rng.randf_range(-0.32,0.32),rng.randf_range(0.34,0.56),rng.randf_range(0.105,0.28))
				clusters[i] = Vector3(rng.randf_range(0.46,0.83),rng.randf_range(0.0,0.21),rng.randf_range(0.21,0.38))
			scene.vegetation_roots.append(root)
			if not far_bank:
				scene.trunk_obstacles.append(Vector3(root.x,diameter*0.5,root.z))
			var radial := Vector3(cos(yaw),0.0,sin(yaw))
			var side_axis := Vector3(-radial.z,0.0,radial.x)
			var offset := radial*h*lean
			if poplar:
				offset *= 0.37
			# Vary the fork height and the plane of the bend independently.
			# Keep the lower bole inside the footpath obstacle at boot height.
			var habit := sin(2.87*yaw+root.x)
			var fork_h := (0.23 if poplar else 0.34 if birch else 0.29)+0.064*habit
			var fork := root+Vector3.UP*(h*fork_h)+offset*0.29+side_axis*diameter*(0.46+0.32*habit)
			var top := root+Vector3.UP*h*((0.69 if poplar else 0.73)+0.035*cos(yaw*3.0))+offset
			# Keep a clear path beneath the branches. The camera can
			# lift above the angler's head while passing a tree. Raise
			# the entire fork, retaining its shape and the boot radius.
			if row==0 and not far_bank:
				var clear := maxf(0.0,2.95-h*fork_h)
				fork.y += clear
				top.y += clear
			wood.root_y = root.y
			leaves.root_y = root.y
			crowns.root_y = root.y
			wood.stand = Vector2(root.x,root.z)
			leaves.stand = wood.stand
			var branch_bark := bark.darkened(0.33 if birch else 0.06)
			wood.stem(root-Vector3.UP*0.12,fork,top,diameter,bark)
			if row==0 or (row==1 and not far_bank):
				# Sink the ends of the buttresses into the local terrain.
				for foot in range(3):
					var axis := radial.rotated(Vector3.UP,2.09*foot+0.16*habit)
					var toe := root+axis*diameter*(1.13+0.22*cos(yaw+foot))
					toe.y = scene.terrain.height_at(Vector2(toe.x,toe.z))-0.045
					var collar := root.lerp(fork,0.13+0.05*sin(yaw+foot))
					wood.branch(collar,toe,diameter*0.53,bark.darkened(0.14))
			if poplar:
				width = maxf(width*0.53,0.23*h)
			elif birch:
				width *= 0.79
			# Let growth habit carry through every level of detail. A
			# poplar has a narrow upright crown, a birch has a loose,
			# asymmetric leader and a hardwood spreads in low arches.
			var height := minf((0.44 if poplar else 0.38 if birch else 0.32)*h,1.52*width)
			var head := Vector3(width,height,width*(0.90+0.14*cos(yaw)))
			crowns.add(top,head*Vector3(0.64,0.70,0.60),tint.darkened(0.26),yaw)
			leaves.crown(top+Vector3.UP*h*0.014,head*1.07,tint,yaw+0.35)
			# The off-axis leader and smaller crown break up the skyline.
			var crown_side := (0.085 if poplar else 0.26)+0.11*habit
			var apex_h := (0.24 if poplar else 0.17 if birch else 0.13)-0.037*habit
			var leader := top+side_axis*width*crown_side+Vector3.UP*h*apex_h
			wood.branch(fork.lerp(top,0.67),leader,diameter*0.31,branch_bark)
			var leader_size := Vector3(0.58,0.68,0.52) if poplar else Vector3(0.71,0.59,0.68)
			leaves.add(leader,head*leader_size,tint.lightened(0.031),yaw+1.7)
			if poplar:
				# Lower clusters fill the axis without stretching one leaf texture.
				var lower := fork.lerp(top,0.58)-side_axis*width*0.12
				leaves.crown(lower,head*Vector3(0.88,0.83,0.87),tint.darkened(0.09),yaw-0.77)
			for i in shoots.size():
				var a := yaw+2.4*i+shoots[i].x
				var direction := Vector3(cos(a),0.0,sin(a))
				var origin := fork.lerp(top,0.17*i+0.045*absf(sin(a)))
				var exposed := direction.dot(radial)
				var reach := width*shoots[i].y*(1.16-0.076*i+0.14*exposed)
				var rise := h*(shoots[i].z-0.023*exposed)
				var tip := origin+direction*reach+Vector3.UP*rise
				if poplar:
					tip = tip.lerp(origin,0.31)+Vector3.UP*h*0.12
				var gauge := diameter*(0.48-0.079*i)
				if row == 0 or (row==1 and not far_bank and i<2):
					# The old leader curves under its own canopy. The younger
					# lateral fork grows into the opening, alternating sides.
					var side := -1.0 if i%2 else 1.0
					var lateral := direction.rotated(Vector3.UP,side*(0.92+0.23*cos(a)))
					var bend := origin.lerp(tip,0.45)+lateral*width*0.075
					bend.y += h*(0.017 if poplar else 0.070 if birch else 0.038)
					# Split the long, exposed lower limbs. A short shoulder rises
					# from the bole and a finer shoot fills the inside of the fork.
					if i<3:
						var shoulder := origin.lerp(bend,0.30)+Vector3.UP*h*(0.039+0.017*habit)-lateral*width*0.029
						wood.branch(origin,shoulder,gauge,branch_bark)
						wood.branch(shoulder.lerp(origin,0.12),bend,gauge*0.71,branch_bark)
						var inner := shoulder.lerp(bend,0.63)
						var spray := inner+(direction*0.11-lateral*0.13)*width+Vector3.UP*h*(0.18 if poplar else 0.11)
						wood.branch(inner,spray,gauge*0.27,branch_bark)
						leaves.add(spray,Vector3(width*0.34,h*0.21,width*0.29),tint.darkened(0.12),a+2.2)
					else:
						wood.branch(origin,bend,gauge,branch_bark)
					wood.branch(bend.lerp(origin,0.035),tip,gauge*(0.45 if i<3 else 0.57),branch_bark)
					var twig := bend+lateral*width*0.16+Vector3.UP*h*(0.093+0.029*sin(a))
					var droop := -0.072 if birch else (0.125 if poplar else 0.039)
					var apex := twig+lateral.rotated(Vector3.UP,0.45*side)*width*0.13+Vector3.UP*(droop*h)
					if i<2:
						wood.branch(bend,twig,gauge*0.46,branch_bark)
						wood.branch(twig,apex,gauge*0.24,branch_bark)
					else:
						wood.branch(bend,apex,gauge*0.41,branch_bark)
					leaves.add(apex,Vector3(width*0.34,h*0.16,width*0.27),tint,a+1.0)
				else:
					wood.branch(origin,tip,gauge,branch_bark)
				var span := width*clusters[i].x
				var shade := tint.lerp(Color("#9fad65"),0.063*i+0.076*maxf(0.0,exposed)).darkened(clusters[i].y)
				var depth := h*clusters[i].z
				var rise_m := minf(depth*(1.19 if poplar else 0.85 if birch else 0.77),1.53*span)
				var tuft := Vector3(span,rise_m,span*(0.83+0.14*sin(a)))
				leaves.add(tip,tuft,shade,a)
				if row==0 and (not far_bank or i%2==0):
					leaves.principal[tip] = true
				if birch:
					var pendant := tip+direction*span*0.28-Vector3.UP*h*(0.087+0.039*cos(a))
					leaves.add(pendant,Vector3(span*0.46,minf(h*(0.21+0.04*sin(a)),span*0.79),span*0.42),shade,a+2.4)
				if row == 0:
					# Upright poplar shoots, fine drooping birch twigs and
					# horizontal fans of leaves on the spreading hardwoods.
					var pitch := 0.115 if poplar else -0.081 if birch else -0.029
					var end := tip+direction*span*0.34+Vector3.UP*h*pitch
					wood.branch(tip.lerp(origin,0.012),end,gauge*0.20,branch_bark)
					leaves.add(end,Vector3(span*0.49,depth*0.66,span*0.44),shade.lightened(0.028),a+0.7)
	# Keep the shrubs independent of the number of side branches.
	rng.seed = SEED+953+(100 if far_bank else 0)
	# Low thickets screen the foot of the opposite hill. Leave the near
	# footpath, both approaches and the angler's initial clearing open.
	for i in range(104 if far_bank else 74):
		var x := rng.randf_range(-80.0,80.0)
		var d := rng.randf_range(1.2,6.4) if far_bank else rng.randf_range(5.0,11.0)
		if (not far_bank and absf(x)<4.2) or (far_bank and x>5.4 and x<11.7):
			continue
		var root := _ground(scene,x,d,far_bank)
		if scene.terrain.path_weight(Vector2(x,root.z))>0.08:
			continue
		scene.vegetation_roots.append(root)
		var h := rng.randf_range(0.48,1.62)
		var hue := Color("#405637").lerp(Color("#829849"),rng.randf())
		var yaw := rng.randf()*TAU
		var centre := root+Vector3.UP*h*0.41
		var thicket := Vector3(1.52,1.08,1.29)*h
		crowns.root_y = root.y
		crowns.add(centre,thicket*0.55,hue.darkened(0.21),yaw)
		leaves.root_y = root.y
		leaves.stand = Vector2(root.x,root.z)
		leaves.crown(centre,thicket*1.16,hue,yaw+0.35)
		var drift := Vector3(cos(yaw)*0.53,0.63,sin(yaw)*0.53)
		leaves.add(root+drift*h,Vector3(1.18,0.98,1.08)*h,hue.lightened(0.064),yaw)

	# A broken band of taller bushes at the start of the town, behind
	# the trees. Use the existing batch, only one silhouette per bush.
	if far_bank:
		for i in range(54):
			var x := lerpf(-90.0,90.0,i/53.0)+rng.randf_range(-1.38,1.38)
			if absf(x)<14.0:
				continue
			var root := _ground(scene,x,rng.randf_range(31.0,45.0),true)
			var h := rng.randf_range(1.2,3.45)*(0.86+0.16*sin(x*0.6))
			var hue := Color("#35503f").lerp(Color("#7f8b4e"),rng.randf())
			var width := rng.randf_range(4.6,7.3)
			leaves.stand = Vector2(root.x,root.z)
			leaves.root_y = root.y
			leaves.crown(root+Vector3.UP*h*0.34,Vector3(width,h*1.52,width*0.77),hue,x*4.72)
			scene.vegetation_roots.append(root)

static func _shore(scene, rng: RandomNumberGenerator, far_bank: bool, grass: Batch, reeds: Batch, stones: Batch) -> void:
	# Scatter in patches. A bed stays on the same relative strand around
	# each bend because every blade uses its own local bank cross section.
	for i in range(150 if far_bank else 285):
		var centre := rng.randf_range(-78.0,78.0)
		var d := rng.randf_range(1.05,6.6)
		var hue := Color("#637234").lerp(Color("#b8b353"),rng.randf())
		for j in range(8):
			var x := centre+rng.randf_range(-1.85,1.85)
			var offset := maxf(0.68,d+rng.randf_range(-0.85,0.85))
			if far_bank and x>5.4 and x<11.7:
				continue
			var root := _ground(scene,x,offset,far_bank)
			if scene.terrain.path_weight(Vector2(x,root.z))>0.11:
				continue
			scene.vegetation_roots.append(root)
			var h := rng.randf_range(0.11,0.37)*(1.6 if far_bank else 1.0)
			var w := rng.randf_range(0.32,0.75)*(1.6 if far_bank else 1.0)
			grass.add(root,Vector3(w,h,w),hue.darkened(rng.randf()*0.18),rng.randf()*TAU)
	for i in range(45 if far_bank else 36):
		var centre := rng.randf_range(-78.0,78.0)
		for j in range(7):
			var x := centre+rng.randf_range(-1.35,1.35)
			if far_bank and x>5.4 and x<11.7:
				continue
			if not far_bank and (absf(x)<1.45 or absf(x+6.1)<1.2 or absf(x-19.0)<1.2):
				continue
			var root := _ground(scene,x,rng.randf_range(0.15,0.77),far_bank)
			scene.vegetation_roots.append(root)
			var h := rng.randf_range(0.58,1.52)
			var hue := Color("#617e44").lerp(Color("#a19c54"),rng.randf())
			reeds.add(root,Vector3(0.56,h,0.56),hue,rng.randf()*TAU)
	for i in range(70 if far_bank else 145):
		var centre := rng.randf_range(-78.0,78.0)
		var shore := rng.randf_range(0.14,0.94)
		var size := rng.randf_range(0.07,0.52)
		for j in range(5):
			var x := centre+rng.randf_range(-0.51,0.51)
			var root := _ground(scene,x,maxf(0.09,shore+rng.randf_range(-0.32,0.32)),far_bank)
			var w := size*rng.randf_range(0.31,1.0)
			var hue := Color("#645b4d").lerp(Color("#b8b2a4"),rng.randf())
			stones.add(root,Vector3(w,w*rng.randf_range(0.36,0.78),w*0.78),hue,rng.randf()*TAU)

# Mown centre and irregular, taller margins of the footpath. The clumps
# use their own stream so adding cover does not move any trees or reeds.
static func _verge(scene, grass: Batch, stones: Batch) -> void:
	# The twelve rock tops break the surface at all quality levels. Their
	# footprints use the same coordinates as the water shader, including
	# around bends. Only the small gravel beyond them is distance-thinned.
	var riffles := PackedVector4Array()
	for spot: Vector3 in [
		Vector3(-46.2,0.58,0.91),Vector3(-32.4,0.48,0.77),Vector3(-19.7,0.72,1.05),
		Vector3(-8.8,0.56,0.66),Vector3(0.67,0.44,0.41),Vector3(7.34,0.67,0.71),
		Vector3(16.35,0.53,0.64),Vector3(25.78,0.48,0.76),Vector3(42.92,0.55,0.68),
		Vector3(-28.9,-0.73,1.32),Vector3(-2.03,-0.66,1.04),Vector3(32.24,-0.77,1.35)]:
		var centre := _ground(scene,spot.x,-absf(spot.y),spot.y<0.0)
		var width := spot.z
		var height := maxf(width*0.58,-centre.y*2.1)
		centre.y *= 0.29
		var rock := Color("#847964").lerp(Color("#bbad99"),0.41+0.35*cos(centre.x*1.32))
		stones.crown(centre,Vector3(width,height,width*0.85),rock,centre.x*2.51)
		riffles.append(Vector4(centre.x,centre.z,width*0.39,1.0))
	scene.water_material.set_shader_parameter("riffles",riffles)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED+7245
	for i in range(176):
		var x := rng.randf_range(-49.0,49.0)
		var side := 1.0 if i%2==0 else -1.0
		var colour := Color("#68813d").lerp(Color("#c1ad60"),rng.randf()*0.72)
		for j in range(5):
			var px := x+rng.randf_range(-0.72,0.72)
			var distance := rng.randf_range(0.46,1.27)
			var d: float = scene.terrain.trail_axis(px)+side*distance
			var root := _ground(scene,px,d,false)
			var path: float = scene.terrain.path_weight(Vector2(px,root.z))
			if path>0.56:
				continue
			var height := rng.randf_range(0.17,0.42)*(1.0-0.91*path)
			var radius := rng.randf_range(0.21,0.54)
			scene.vegetation_roots.append(root)
			grass.add(root,Vector3(radius,height,radius),colour.darkened(rng.randf()*0.18),rng.randf()*TAU)
	# Sparse tufts on the inland side of the walking area. A separate
	# stream keeps landmarks, reeds and the trail clear and repeatable.
	var meadow := RandomNumberGenerator.new()
	meadow.seed = SEED+112
	for i in range(66):
		var centre := lerpf(-51.0,51.0,i/65.0)
		var inland := meadow.randf_range(6.9,13.5)
		var tint := Color("#586e32").lerp(Color("#afaf63"),meadow.randf())
		for j in range(6):
			var x := centre+meadow.randf_range(-1.08,1.08)
			var root := _ground(scene,x,inland+meadow.randf_range(-1.2,1.2),false)
			if scene.terrain.path_weight(Vector2(x,root.z))>0.1:
				continue
			var width := meadow.randf_range(0.41,0.74)
			var h := meadow.randf_range(0.14,0.35)
			scene.vegetation_roots.append(root)
			grass.add(root,Vector3(width,h,width),tint,meadow.randf()*TAU)
	# A few broken slabs marking the foot of the taller cut banks.
	for i in range(44):
		var x := rng.randf_range(-69.0,69.0)
		if x>3.8 and x<11.9:
			continue
		var top := _ground(scene,x,0.57,true)
		if top.y<0.33:
			continue
		for j in range(4):
			var px := x+rng.randf_range(-0.74,0.74)
			var root := _ground(scene,px,rng.randf_range(0.05,0.23),true)
			var w := rng.randf_range(0.18,0.91)
			stones.add(root,Vector3(w,w*0.47,w*0.81),Color("#9d998b").darkened(rng.randf()*0.28),rng.randf()*TAU)
	# Gravel dislodged from the bank gathers into fans. Flatten the pieces
	# on the path and sink them slightly for contact along the slope.
	for i in range(66):
		var x := rng.randf_range(-51.0,51.0)
		var by_water := i%3!=0
		var d: float = rng.randf_range(0.14,0.55) if by_water else scene.terrain.trail_axis(x)+rng.randf_range(-0.65,0.65)
		if i<5:
			x = [-0.91,-0.33,0.48,0.91,1.05][i]
			d = [0.35,0.27,0.18,0.68,3.71][i]
		for j in range(7):
			var px := x+rng.randf_range(-0.33,0.33)
			var root := _ground(scene,px,maxf(0.05,d+rng.randf_range(-0.16,0.16)),false)
			var width := rng.randf_range(0.024,0.112)*(1.0 if by_water else 0.58)
			var h := width*rng.randf_range(0.29,0.66)
			var tint := Color("#797260").lerp(Color("#d0c3a6"),rng.randf())
			stones.add(root-Vector3.UP*0.07*h,Vector3(width,h,width*0.71),tint,rng.randf()*TAU)

# Shared by the built-in and signed versions of the shaded core. Put
# more of the geometry into the exposed sprays, less in their shadows.
static func crown_core() -> ArrayMesh:
	return _clump(6,0.16)

# Make a closed, uneven one-metre hull with shared vertices. Darker
# undersides and angled normals give volume even without shadow maps.
static func _clump(sides: int, variation: float) -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED+sides
	for row in range(2):
		for i in range(sides):
			var a := TAU*i/sides+row*0.32
			var r := 0.44*rng.randf_range(1.0-variation,1.0+variation)
			var p := Vector3(cos(a)*r,0.52*row-0.26+rng.randf_range(-0.10,0.10),sin(a)*r)
			mesh.set_normal(p.normalized())
			mesh.set_color(Color.WHITE.darkened((0.20 if row == 0 else 0.01)+rng.randf()*0.09))
			mesh.add_vertex(p)
	for sign_y: float in [-1.0,1.0]:
		mesh.set_normal(Vector3.UP*sign_y)
		mesh.set_color(Color.WHITE if sign_y>0.0 else Color("#979383"))
		mesh.add_vertex(Vector3(0.06,sign_y*0.5,-0.03))
	for i in range(sides):
		var j := (i+1)%sides
		for k: int in [i,j,i+sides,j,j+sides,i+sides,2*sides,j,i,2*sides+1,i+sides,j+sides]:
			mesh.add_index(k)
	return mesh.commit()

# A single instance shader serves grasses, flower stems and bank reeds.
# The player track uses world coordinates, never the orbiting camera.
const BLADES := """shader_type spatial;
render_mode cull_disabled,world_vertex_coords,specular_disabled;
uniform float wind = 0.35;
uniform vec4 foot_track = vec4(512.0);
void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	float height = clamp(VERTEX.y-base.y,0.0,1.35);
	float phase = dot(base.xz,vec2(0.68,0.39));
	float front = 1.0+0.22*sin(0.65*TIME)+0.27*sin(1.31*TIME-0.064*base.x+0.032*base.z);
	float gust = sin(phase-TIME*2.3) + sin(phase*1.42-TIME*3.82)*0.4;
	// Let a gust travel across a tuft. Single blades lift at slightly
	// different moments, with seed heads moving in the same direction.
	vec2 offset = VERTEX.xz-base.xz;
	float flutter = dot(offset,vec2(1.3,0.67))*gust;
	VERTEX.xz += vec2(0.114,-0.068)*height*(height+0.13)*wind*front*(0.56+gust+flutter);
	COLOR.rgb *= mix(vec3(0.85,0.87,0.81),vec3(1.05,1.04,0.98),smoothstep(0.0,0.20,height));
	vec2 relative = base.xz-foot_track.xy;
	if (dot(relative,relative)<2.25 && height>0.0) {
		// The capsule grows behind moving boots and collapses in place
		// as blades spring back. No per-instance CPU matrix updates.
		vec2 span = foot_track.zw-foot_track.xy;
		vec2 delta = relative+offset*0.62;
		float t = clamp(dot(delta,span)/max(dot(span,span),0.0001),0.0,1.0);
		vec2 away = delta-span*t;
		float d2 = dot(away,away);
		float pressure = (1.0-smoothstep(0.007,0.134,d2))*(1.0-0.54*t);
		float bend = pressure*height;
		VERTEX.xz += (away*inversesqrt(0.0025+d2)*0.65+span*0.28)*bend;
		VERTEX.y -= 0.82*bend;
		COLOR.rgb *= 1.0-0.17*pressure;
	}
}
void fragment() {
	ALBEDO = COLOR.rgb;
	// Transmitted sunlight keeps the underside from reading as ink.
	BACKLIGHT = ALBEDO * vec3(0.35,0.42,0.30);
	ROUGHNESS = 0.96;
	SPECULAR = 0.18;
}
"""

# Two-sided tapered leaves. Use actual blade geometry to avoid transparent
# quads and the corresponding overdraw on mobile.
static func _blades(tall: bool, detail := false) -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var made := 0
	for i in range(7 if tall else 8):
		var angle := i*2.4+0.21*sin(i*1.72)
		var outward := Vector3(cos(angle),0.0,sin(angle))
		var half_width := outward.cross(Vector3.UP)*(0.019 if tall else 0.018)
		var foot := outward*rng.randf_range(0.04,0.33)-Vector3.UP*0.115
		var tip := foot+Vector3.UP*rng.randf_range(0.58,1.02)+outward*rng.randf_range(0.08,0.36)
		var lower := Color("#999159")
		var upper := Color("#ede9ab") if i%4==0 else Color("#b7d297")
		if tall:
			# Older leaves lean out and tip towards the water, younger shoots
			# stand upright in the centre. A little twist keeps edges visible.
			var spread := absf(sin(i*1.29))
			tip += outward*(0.18*spread)-Vector3.UP*(0.14*spread)
			half_width *= 0.82+0.27*spread
			if i==4:
				upper = Color("#f7c575")
		else:
			var age := 0.5+0.5*cos(i*1.73)
			tip.y *= 0.68+0.47*absf(sin(i*2.1))
			tip += outward*age*0.11
			half_width *= 0.64+0.49*age
			lower = Color("#828449").lerp(Color("#95824d"),age)
			upper = Color("#accb91").lerp(Color("#eee2ac"),age)
			if i%5==0:
				upper = Color("#edb379")
		# Root and tip are identical at both distances. Growth follows a
		# smooth arc, with the outer blades bending under their own weight.
		var spans := (3 if tall else 2) if detail else (2 if tall or i==0 else 1)
		var rise := (0.049+0.065*absf(sin(i*2.81))) if tall else (0.031+0.039*absf(sin(i*2.81)))
		var twist := 0.61*cos(i*1.83)
		var sweep := tip-foot
		for ring in range(spans):
			var t := float(ring)/spans
			var centre := foot+sweep*Vector3(pow(t,1.76),t,pow(t,1.76))
			centre.y += rise*4.0*t*(1.0-t)
			var edge := half_width.rotated(Vector3.UP,t*twist)*(1.0-0.59*t-0.18*t*t)
			var normal := outward.rotated(Vector3.UP,t*twist)
			var mid_tint := lower.lerp(upper,smoothstep(0.0,0.85,t))
			for side: float in [-1.0,1.0]:
				mesh.set_normal((normal+Vector3.UP*(0.45+t)+edge*side*12.0).normalized())
				mesh.set_color(Color(mid_tint*(1.0+0.09*side),1.0))
				mesh.add_vertex(centre+edge*side)
			for index: int in [0,1,2] if ring==spans-1 else [0,1,2,1,3,2]:
				mesh.add_index(made+index)
			made += 2
		mesh.set_normal((outward*0.27+Vector3.UP).normalized())
		mesh.set_color(upper)
		mesh.add_vertex(tip)
		made += 1
	if tall:
		# Cattail with a dark velvet ear and two short, rounded shoulders.
		# Share circular rows. No duplicated faces or alpha-tested texture.
		var stem := Vector3(0.078,1.0,-0.041)
		for part in range(2):
			var heights := [-0.05,0.876] if part==0 else [0.87,0.889,1.023,1.037]
			var widths := [0.01,0.009] if part==0 else [0.01,0.025,0.024,0.002]
			var colours := [Color("#86794b"),Color("#d6dd8e")] if part==0 else [Color("#67362c"),Color("#884528"),Color("#a45a34"),Color("#cba269")]
			var sides := (4 if part==0 else 6) if detail else (3 if part==0 else 4)
			if detail and part==0:
				heights.insert(1,0.52)
				widths.insert(1,0.0095)
				colours.insert(1,Color("#b3c771"))
			for ring in range(heights.size()):
				var base := made
				made += sides
				for i in range(sides):
					var a := TAU*i/sides
					var radial := Vector3(cos(a),0.0,sin(a))
					var cap := 0.0 if part==0 or ring in [1,2] else (-0.86 if ring==0 else 1.24)
					mesh.set_color(colours[ring])
					mesh.set_normal((radial+Vector3.UP*cap).normalized())
					mesh.add_vertex(stem*heights[ring]+radial*widths[ring])
					if ring>0:
						var j := (i+1)%sides
						for k: int in [i-sides,j-sides,i,j-sides,j,i]:
							mesh.add_index(base+k)
	return mesh.commit()
