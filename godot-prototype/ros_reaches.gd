extends RefCounted
# Lightweight, stationary scenery around the two outer meanders, plus
# a single batch of fallen leaves following cross-section coordinates.
var _grit: ImageTexture
var _leaves: MultiMesh
var _streams := PackedVector2Array()
var _shown := PackedByteArray()
var _clock := 0.0
var _accum := 0.0

func grain() -> ImageTexture:
	if _grit:
		return _grit
	var noise := FastNoiseLite.new()
	noise.seed = 8501
	noise.frequency = 0.064
	noise.fractal_octaves = 4
	var fine := noise.get_seamless_image(192,192,false,false,0.25)
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.frequency = 0.14
	noise.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	var stone := noise.get_seamless_image(192,192,false,false,0.25)
	var data := fine.get_data()
	var cells := stone.get_data()
	var packed := PackedByteArray()
	packed.resize(192*192*2)
	for i in range(192*192):
		packed[2*i] = data[i]
		packed[2*i+1] = cells[i]
	var texture := Image.create_from_data(192,192,false,Image.FORMAT_RG8,packed)
	preload("res://ros_soil.gd").add_litter(texture)
	texture.generate_mipmaps()
	_grit = ImageTexture.create_from_image(texture)
	return _grit

func _batch(scene, label: String, mesh: Mesh, count: int, layer: int) -> MultiMesh:
	var mat: StandardMaterial3D = scene.material_for(Color.WHITE,true)
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	var b := MultiMesh.new()
	b.transform_format = MultiMesh.TRANSFORM_3D
	b.use_colors = true
	b.mesh = mesh
	b.instance_count = count
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = b
	instance.name = label
	instance.layers = layer
	instance.material_override = mat
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.world.add_child(instance)
	return b

func setup(scene) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 40124
	# Reuse the near-bank materials and foliage masks. A few separate
	# silhouettes cost much less than extending the full groves and grass.
	for direction in [-1,1]:
		_grove(scene,rng,direction)
	_inland(scene)
	var leaf := SphereMesh.new()
	leaf.radial_segments = 5
	leaf.rings = 1
	_leaves = _batch(scene,"RosLeafDrift",leaf,160,scene.DRY_DETAIL)
	_shown.resize(_leaves.instance_count)
	_shown.fill(1)
	for i in range(_leaves.instance_count):
		_streams.append(Vector2(rng.randf_range(-75.0,75.0),rng.randf_range(0.61,0.973)))
		_leaves.set_instance_color(i,Color("#71843c").lerp(Color("#cc913d"),rng.randf()))
	tick(scene,0.10)

# Mixed shrubs and treetops behind the walkable bank. A single batch
# behind the player drops out of both normal fishing views, all reflection
# passes and the dive. Share the four-face spray used on the outer bends.
func _inland(scene) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 47056
	var foliage: MultiMeshInstance3D = scene.world.get_node("BranchFoliage")
	var brush := _batch(scene,"InlandCanopy",foliage.multimesh.mesh,108,scene.DRY_DETAIL)
	var node: MultiMeshInstance3D = scene.world.get_node("InlandCanopy")
	node.material_override = foliage.material_override
	node.extra_cull_margin = 1.8
	for i in range(brush.instance_count):
		var row := i%3
		var x := -66.0+floorf(i/3.0)*3.79+rng.randf_range(-1.17,1.17)
		var d: float = [22.0,29.0,39.0][row]
		var z: float = scene.terrain.near_z(x)+d+2.4*sin(x*0.27+row)+rng.randf_range(-2.0,2.0)
		var h := rng.randf_range(1.18,3.65) if row==0 else rng.randf_range(3.7,9.7)
		var w := rng.randf_range(3.3,5.8)+0.32*h
		var p := Vector3(x,scene.terrain.height_at(Vector2(x,z))+h*0.32,z)
		var tone := Color("#243d31").lerp(Color("#7f944a"),rng.randf())
		var scale := Vector3(w,h,w*0.8)
		brush.set_instance_transform(i,Transform3D(Basis(Vector3.UP,rng.randf()*TAU)*Basis.from_scale(scale),p))
		brush.set_instance_color(i,tone.lerp(Color("#506c7b"),0.085*row))

# Give the two meanders separate bounds. When looking across the
# river neither grove has to render. No per-frame CPU visibility loop.
func _grove(scene, rng: RandomNumberGenerator, direction: int) -> void:
	var batches := {}
	var prefix := "Upper" if direction<0 else "Outer"
	# Stretch the spacing, preserving the endpoints of both bend silhouettes.
	const TREES := 84
	const SPACING := 124.74/float((TREES>>1)-1)
	const UNDERSTOREY := 64
	for source in scene.vegetation_batches:
		if source.name not in [&"TreeTrunks",&"TreeAndShrubCrowns",&"BranchFoliage"]:
			continue
		var label := prefix+String(source.name)
		var count := TREES if source.name==&"TreeTrunks" else TREES*3+UNDERSTOREY
		var batch := _batch(scene,label,source.multimesh.mesh,count,scene.MIRROR_LAYER)
		batches[source.name] = batch
		var node: MultiMeshInstance3D = scene.world.get_node(label)
		node.material_override = source.material_override
		node.extra_cull_margin = 2.5
	var trunks: MultiMesh = batches[&"TreeTrunks"]
	var distant: MultiMesh = batches[&"TreeAndShrubCrowns"]
	var tips: MultiMesh = batches[&"BranchFoliage"]
	for i in range(TREES):
		var far_bank := i%2==0
		# Follow both curves without planting the outer trees on a grid.
		var x := (74.0+float(i>>1)*SPACING+rng.randf_range(-1.35,1.35))*direction
		var inset := rng.randf_range(3.7,24.0)
		var z: float = scene.terrain.far_z(x)-inset if far_bank else scene.terrain.near_z(x)+inset
		var h := rng.randf_range(4.5,10.8)+0.14*inset
		var p := Vector3(x,scene.terrain.height_at(Vector2(x,z)),z)
		trunks.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3(h*0.042,h*0.8,h*0.042)),p+Vector3.UP*h*0.37))
		trunks.set_instance_color(i,Color("#463f32"))
		var tone := Color("#203e33").lerp(Color("#667c3b"),rng.randf()).lerp(Color("#587173"),0.24*smoothstep(76,146,absf(x)))
		for j in range(3):
			var a := 2.0*j+i*1.71
			var offset := Vector3(cos(a)*0.17,0.76-0.128*j,sin(a)*0.17)*h
			var shape := Vector3(0.43,0.55,0.41)*h
			shape.y *= 0.85+0.26*absf(cos(i*0.71))
			var basis := Basis(Vector3.UP,a)*Basis.from_scale(shape)
			var index := i*3+j
			distant.set_instance_transform(index,Transform3D(basis,p+offset))
			distant.set_instance_color(index,tone.darkened(0.13*j))
			tips.set_instance_transform(index,Transform3D(basis.scaled(Vector3.ONE*1.42),p+offset))
			tips.set_instance_color(index,tone.lightened(0.03))
	for i in range(UNDERSTOREY):
		var x := (72.0+float(i>>1)*3.65+rng.randf_range(-1.0,1.0))*direction
		var inset := rng.randf_range(1.4,5.4)
		var z: float = scene.terrain.far_z(x)-inset if i%2==0 else scene.terrain.near_z(x)+inset
		var h := rng.randf_range(0.84,3.5)
		var p := Vector3(x,scene.terrain.height_at(Vector2(x,z))+h*0.38,z)
		var tone := Color("#2f4d32").lerp(Color("#778446"),rng.randf())
		var basis := Basis(Vector3.UP,i*2.4)*Basis.from_scale(Vector3(h*1.93,h,h*1.14))
		var idx := TREES*3+i
		distant.set_instance_transform(idx,Transform3D(basis,p))
		distant.set_instance_color(idx,tone.darkened(0.15))
		tips.set_instance_transform(idx,Transform3D(basis.scaled(Vector3.ONE*1.36),p))
		tips.set_instance_color(idx,tone)

func tick(scene,dt: float) -> void:
	_accum += clampf(dt,0.0,0.25)
	var economy: bool = scene.render_budget.tier>=2
	if _accum < (0.09 if economy else 0.045):
		return
	_clock += _accum
	var count := 64 if economy else _streams.size()
	if _leaves.visible_instance_count!=count:
		_leaves.visible_instance_count = count
	for i in range(count):
		var s := _streams[i]
		if absf(s.x-scene.camera.position.x)>25.0:
			# Off-camera drift can use mean speed. Skip terrain queries,
			# trigonometry and further uploads until a leaf re-enters.
			s.x = wrapf(s.x+(0.058+0.82*s.y*(1.0-s.y))*_accum,-75.0,75.0)
			_streams[i] = s
			if _shown[i]:
				_leaves.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(0,-20,0)))
				_shown[i] = 0
			continue
		_shown[i] = 1
		var z: float = scene.terrain.streamline(s.x,s.y)
		var current: Vector2 = scene.terrain.current(Vector2(s.x,z))
		s.x = wrapf(s.x+current.x*_accum,-75.0,75.0)
		_streams[i] = s
		z = scene.terrain.streamline(s.x,s.y)
		var axes := Basis(Vector3.UP,0.44*_clock+1.84*i+0.6*sin(i+_clock))*Basis.from_scale(Vector3(0.094,0.004,0.048))
		_leaves.set_instance_transform(i,Transform3D(axes,Vector3(s.x,0.009+0.003*sin(4.0*_clock+i),z)))
	_accum = 0.0
