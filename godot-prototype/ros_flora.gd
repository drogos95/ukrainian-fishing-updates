extends RefCounted
# Ros, in metres. Keep a common seed for the terrain, walking and previews.
# The instance arrays are temporary. Only the six MultiMeshes stay in the scene.
const SEED: int = 172047

class Batch:
	var poses: Array[Transform3D] = []
	var tints: Array[Color] = []
	var anchors := 0

	func add(position: Vector3, size: Vector3, tint: Color, yaw: float) -> void:
		var axes := Basis(Vector3.UP,yaw)*Basis.from_scale(size)
		poses.append(Transform3D(axes,position))
		tints.append(tint)

	# Keep one leafy silhouette per shrub or tree under all quality
	# presets. Only the outer boughs are eligible for random thinning.
	func crown(position: Vector3, size: Vector3, tint: Color, yaw: float) -> void:
		add(position,size,tint,yaw)
		_exchange(poses.size()-1,anchors)
		anchors += 1

	func _exchange(i: int, j: int) -> void:
		var pose: Transform3D = poses[i]
		var tint: Color = tints[i]
		poses[i] = poses[j]
		tints[i] = tints[j]
		poses[j] = pose
		tints[j] = tint

	func branch(a: Vector3, b: Vector3, diameter: float, tint: Color) -> void:
		var span := b-a
		var y := span.normalized()
		var x := y.cross(Vector3.FORWARD).normalized()
		var axes := Basis(x*diameter,span,x.cross(y)*diameter)
		poses.append(Transform3D(axes,(a+b)*0.5))
		tints.append(tint)

	func publish(scene, label: String, mesh: Mesh) -> void:
		# A shortened MultiMesh must thin the whole bank evenly instead of
		# dropping the last stretch of the river or a complete shore.
		if label=="BankGrasses" or label=="BranchFoliage":
			var order := RandomNumberGenerator.new()
			order.seed = 8531
			for i in range(poses.size()-1,anchors,-1):
				_exchange(i,order.randi_range(anchors,i))
		scene.plant_batch(label,mesh,poses,tints)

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
	_willow(scene,wood,crowns,leaves)
	var branch := CylinderMesh.new()
	branch.radial_segments = 8
	branch.rings = 0
	branch.bottom_radius = 0.5
	branch.top_radius = 0.27
	branch.height = 1.0
	branch.cap_bottom = false
	branch.cap_top = false
	wood.publish(scene,"TreeTrunks",branch)
	# PCKs can replace the metre-wide core while the outer tufts and the
	# branches retain their own silhouettes and stay attached.
	crowns.publish(scene,"TreeAndShrubCrowns",_clump(10,0.16))
	leaves.publish(scene,"BranchFoliage",_sprays())
	grass.publish(scene,"BankGrasses",_blades(false))
	reeds.publish(scene,"ShoreReeds",_blades(true))
	stones.publish(scene,"RiverStones",_clump(6,0.18))
	_detail_tiles(scene)

# Roughness texture shared by bark and the dense, shaded heart of each
# tree. Leaf clusters in front of it contribute actual gaps and silhouettes.
const BARK := """shader_type spatial;
uniform sampler2D ridges : filter_linear_mipmap, repeat_enable;
void fragment() {
	vec2 p = UV*vec2(4.0,0.79);
	float furrow = texture(ridges,p).r;
	float flake = texture(ridges,p*vec2(2.0,3.6)).r;
	vec3 wood = COLOR.rgb*(0.47+0.69*furrow+0.39*flake);
	float moss = smoothstep(0.46,0.75,flake)*smoothstep(0.35,0.98,UV.y);
	ALBEDO = mix(wood,wood*vec3(0.72,1.16,0.54),moss*0.46);
	ROUGHNESS = 0.97;
	SPECULAR = 0.11;
}
"""
const CROWN := """shader_type spatial;
uniform sampler2D ridges : filter_linear_mipmap, repeat_enable;
varying vec3 pos;
void vertex() {
	pos = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	vec2 p = pos.xy+vec2(0.86,-0.66)*pos.z;
	float clump = texture(ridges,p*0.69).r;
	float fleck = texture(ridges,p*2.85).r;
	ALBEDO = COLOR.rgb*(0.38+0.69*clump+0.52*fleck);
	ROUGHNESS = 0.98;
	SPECULAR = 0.12;
}
"""
const BOUGHS := """shader_type spatial;
render_mode cull_disabled,world_vertex_coords;
uniform sampler2D leaves : filter_linear_mipmap, repeat_disable;
uniform float wind = 0.35;
void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	float a = dot(centre.xz,vec2(0.68,0.39));
	float wave = sin(a-TIME*2.3)+sin(a*1.42-TIME*3.82)*0.4;
	float rustle = sin(TIME*5.7+dot(VERTEX,vec3(2.7,1.3,-0.8)));
	// Branches flex at their ends. Close to the trunk the tufts stay put.
	VERTEX.xz += vec2(0.089,-0.052)*wind*(wave+0.22*rustle)*min(1.0,length(VERTEX-centre));
}
void fragment() {
	vec2 sprig = texture(leaves,UV).rg;
	if (sprig.r < 0.43) { discard; }
	ALBEDO = COLOR.rgb * vec3(0.96,1.0,0.95)*(0.46+sprig.g*1.22);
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
				batch.material_override = _mat(BARK,"ridges",ridges)
			&"TreeAndShrubCrowns":
				batch.material_override = _mat(CROWN,"ridges",ridges)
			&"BranchFoliage":
				batch.material_override = _mat(BOUGHS,"leaves",_leaves())
				batch.extra_cull_margin = 0.2

# A twig with clusters of lanceolate leaves. Red stores coverage rather
# than alpha, so minified branches keep their density in the mip chain.
static func _leaves() -> ImageTexture:
	var mask := Image.create(128,128,false,Image.FORMAT_RG8)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED+124
	for i in range(44):
		var angle := 2.4*i
		var radial := Vector2(cos(angle),sin(angle))
		var centre := Vector2(64,64)+radial*sqrt(i/44.0)*rng.randf_range(45.0,52.0)
		var occlusion := rng.randf_range(0.36,0.68)
		for k in range(12):
			var dir := radial.rotated(rng.randf_range(-1.91,1.91))
			var across := dir.orthogonal()
			var offset := centre+dir*rng.randf_range(0.2,10.0)
			var size := rng.randf_range(3.7,7.2)
			var shade := occlusion+rng.randf_range(-0.19,0.19)
			for y in range(ceili(-size),ceili(size)+1):
				var width := size*0.43*(1.0-pow(absf(y)/size,1.65))
				for x in range(ceili(-width),floori(width)+1):
					var p := Vector2i(offset+dir*y+across*x)
					if p.x>0 and p.y>0 and p.x<127 and p.y<127:
						mask.set_pixelv(p,Color(1.0,shade+(0.12 if x==0 else 0.0),0.0))
	mask.generate_mipmaps()
	return ImageTexture.create_from_image(mask)

# Three offset, crossing sprays and a tilted cap. Every card has its own
# gradient of outward normals, keeping the bough round in directional light.
static func _sprays() -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(4):
		var a := i*PI/3
		var x := Vector3(cos(a),0.0,sin(a))
		var y := (Vector3.UP+x*0.13).normalized() if i!=3 else Vector3(0,0.33,0.91)
		var origin := x.cross(y)*(0.035 if i!=3 else -0.09)
		for corner: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
			var p := (x*(corner.x-0.5)+y*(0.5-corner.y))*1.18
			mesh.set_normal((p+Vector3.UP*0.34).normalized())
			mesh.set_color(Color.WHITE.darkened(0.24*corner.y))
			mesh.set_uv(corner)
			mesh.add_vertex(origin+p)
		for k: int in [0,1,2,0,2,3]:
			mesh.add_index(4*i+k)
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

# A low willow in the gap between the hill landmarks. The hanging tufts
# narrow towards the water and leave sight lines around the trunk.
static func _willow(scene, wood: Batch, crowns: Batch, leaves: Batch) -> void:
	var root := _ground(scene,-0.54,1.17,true)
	scene.vegetation_roots.append(root)
	var fork := root+Vector3(-0.17,1.1,0.09)
	var bark := Color("#544431")
	wood.branch(root-Vector3.UP*0.08,fork,0.26,bark)
	crowns.add(fork+Vector3(0.08,1.07,0.0),Vector3(2.35,1.84,2.45),Color("#647e39"),0.8)
	for i in range(9):
		var a := i*TAU/9.0
		var direction := Vector3(cos(a),0.0,sin(a))
		var tip := fork+direction*(1.01+0.18*sin(5.0*a))+Vector3.UP*(0.93+0.29*cos(3.0*a))
		wood.branch(fork,tip,0.105,bark)
		var tint := Color("#5c742f").lerp(Color("#9aa946"),0.5+0.5*sin(a*4.0))
		leaves.add(tip,Vector3(1.07,1.55,1.18),tint,a)
		var hanging := tip+direction*0.32-Vector3.UP*0.64
		leaves.crown(hanging,Vector3(0.68,1.81+0.44*cos(3.0*a),0.73),tint,a)

static func _grove(scene, rng: RandomNumberGenerator, far_bank: bool, wood: Batch, crowns: Batch, leaves: Batch) -> void:
	# Break up the skyline behind the nearer willows with taller trees.
	for row in range(4 if far_bank else 3):
		var x: float = -80.0+rng.randf_range(0.0,3.0)
		while x <= 80.0:
			var inland := 5.2+row*(5.0+row)+rng.randf_range(0.0,3.8+row)
			var root := _ground(scene,x,inland,far_bank)
			x += rng.randf_range(3.6,7.2)
			if not far_bank and absf(root.x)<5.0 and inland<12.0:
				continue
			var h := rng.randf_range(4.1,7.8)+1.45*row
			# Keep the view to the hill open from both starting cameras.
			# Include the radius of a leaning tree in this exclusion fan.
			if far_bank and root.x>0.22*root.z-0.5*h and root.x< -0.13*root.z+0.5*h:
				continue
			if row == 0 and sin(root.x*0.27)>0.78:
				continue
			scene.vegetation_roots.append(root)
			var diameter := h*rng.randf_range(0.039,0.067)
			if not far_bank:
				scene.trunk_obstacles.append(Vector3(root.x,diameter*0.5,root.z))
			var bark := Color("#483c32").lerp(Color("#8a775e"),rng.randf())
			var tint := Color("#344c33").lerp(Color("#718840"),rng.randf())
			var yaw := rng.randf()*TAU
			var offset := Vector3(cos(yaw),0.0,sin(yaw))*h*rng.randf_range(0.03,0.12)
			var fork := root+Vector3.UP*h*0.31+offset*0.16
			var top := root+Vector3.UP*h*0.75+offset
			wood.branch(root-Vector3.UP*0.12,fork,diameter,bark)
			wood.branch(fork-Vector3.UP*0.04,top,diameter*0.59,bark)
			var width := rng.randf_range(0.34,0.63)*h
			var head := Vector3(width,0.51*h,width*0.87)
			crowns.add(top,head*0.89,tint.darkened(0.22),yaw)
			leaves.crown(top+Vector3.UP*h*0.025,head*1.12,tint,yaw+0.35)
			for i in range(5):
				var a := yaw+2.4*i+rng.randf_range(-0.32,0.32)
				var direction := Vector3(cos(a),0.0,sin(a))
				var origin := fork.lerp(top,0.14*i)
				var tip := origin+direction*width*rng.randf_range(0.29,0.48)+Vector3.UP*h*rng.randf_range(0.14,0.29)
				var gauge := diameter*(0.32-0.035*i)
				if row == 0:
					var bend := origin.lerp(tip,0.51)+Vector3.UP*h*0.024
					wood.branch(origin,bend,gauge,bark)
					wood.branch(bend,tip,gauge*0.73,bark)
					var twig := bend+direction.rotated(Vector3.UP,1.07)*width*0.19+Vector3.UP*h*0.095
					wood.branch(bend,twig,gauge*0.38,bark)
					leaves.add(twig,Vector3(width*0.39,h*0.19,width*0.46),tint,a+1.0)
				else:
					wood.branch(origin,tip,gauge,bark)
				var span := width*rng.randf_range(0.57,0.95)
				var shade := tint.lerp(Color("#a5b561"),0.05*i).darkened(rng.randf_range(0.0,0.19))
				leaves.add(tip,Vector3(span,h*rng.randf_range(0.25,0.47),span*0.82),shade,a)
				if row == 0:
					# Smaller trailing leaf bunches on exposed riverside boughs.
					var end := tip+direction*span*0.32-Vector3.UP*h*0.095
					leaves.add(end,Vector3(span*0.53,h*0.32,span*0.42),shade.lightened(0.045),a+0.7)
	# Low thickets screen the foot of the opposite hill. Leave the near
	# footpath, both approaches and the angler's initial clearing open.
	for i in range(104 if far_bank else 74):
		var x := rng.randf_range(-80.0,80.0)
		var d := rng.randf_range(1.2,6.4) if far_bank else rng.randf_range(5.0,11.0)
		if not far_bank and absf(x)<4.2:
			continue
		var root := _ground(scene,x,d,far_bank)
		if scene.terrain.path_weight(Vector2(x,root.z))>0.08:
			continue
		scene.vegetation_roots.append(root)
		var h := rng.randf_range(0.48,1.62)
		var hue := Color("#496133").lerp(Color("#98a74f"),rng.randf())
		var yaw := rng.randf()*TAU
		var centre := root+Vector3.UP*h*0.41
		var thicket := Vector3(1.52,1.08,1.29)*h
		crowns.add(centre,thicket*0.87,hue.darkened(0.21),yaw)
		leaves.crown(centre,thicket*1.16,hue,yaw+0.35)
		var drift := Vector3(cos(yaw)*0.53,0.63,sin(yaw)*0.53)
		leaves.add(root+drift*h,Vector3(1.18,0.98,1.08)*h,hue.lightened(0.064),yaw)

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

# Two-sided tapered leaves. Use actual blade geometry to avoid transparent
# quads and the corresponding overdraw on mobile.
static func _blades(tall: bool) -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	for i in range(9 if tall else 11):
		var angle := i*2.4
		var outward := Vector3(cos(angle),0.0,sin(angle))
		var half_width := outward.cross(Vector3.UP)*(0.026 if tall else 0.028)
		var foot := outward*rng.randf_range(0.04,0.33)-Vector3.UP*0.09
		var tip := foot+Vector3.UP*rng.randf_range(0.58,1.02)+outward*rng.randf_range(0.08,0.36)
		var lower := Color("#6a6132")
		var upper := Color("#d0d87c") if i%4==0 else Color("#fffcc1")
		var mid := foot.lerp(tip,0.56)-outward*0.11+Vector3.UP*(0.028*i if i<6 else 0.0)
		# Wind shader is two-sided. Share the four corners of a tapered
		# blade, including its bend, instead of submitting back faces.
		mesh.set_normal((outward+Vector3.UP*0.72).normalized())
		mesh.set_color(lower)
		mesh.add_vertex(foot-half_width)
		mesh.add_vertex(foot+half_width)
		if tall or i<3:
			mesh.set_color(Color.WHITE)
			mesh.add_vertex(mid+half_width)
			mesh.add_vertex(mid+half_width)
			mesh.add_vertex(mid-half_width)
			mesh.set_color(lower)
			mesh.add_vertex(foot-half_width)
			mesh.set_color(Color.WHITE)
			mesh.add_vertex(mid-half_width)
			mesh.add_vertex(mid+half_width)
		mesh.set_color(upper)
		mesh.add_vertex(tip)
	if tall:
		# A stem with a brown cattail above the fan.
		for band in range(2):
			var bottom := -0.05 if band == 0 else 0.93
			var top := 0.93 if band == 0 else 1.09
			var radius := 0.014 if band == 0 else 0.039
			mesh.set_color(Color("#e3da91") if band == 0 else Color("#9d4826"))
			for i in range(4):
				var a := TAU*i/4.0
				var r := Vector3(cos(a),0.0,sin(a))
				var s := r.cross(Vector3.UP)
				mesh.set_normal((r+s).normalized())
				for p: Vector3 in [r*radius+Vector3.UP*bottom,s*radius+Vector3.UP*bottom,r*radius+Vector3.UP*top,s*radius+Vector3.UP*bottom,s*radius+Vector3.UP*top,r*radius+Vector3.UP*top]:
					mesh.add_vertex(p)
	mesh.index()
	return mesh.commit()
