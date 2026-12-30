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
	var batches := {}
	for source in scene.vegetation_batches:
		if source.name not in [&"TreeTrunks",&"TreeAndShrubCrowns",&"BranchFoliage"]:
			continue
		var label := "Outer"+String(source.name)
		var count := 256 if source.name==&"TreeTrunks" else 768
		batches[source.name] = _batch(scene,label,source.multimesh.mesh,count,scene.MIRROR_LAYER)
		scene.world.get_node(label).material_override = source.material_override
	var trunks: MultiMesh = batches[&"TreeTrunks"]
	var distant: MultiMesh = batches[&"TreeAndShrubCrowns"]
	var tips: MultiMesh = batches[&"BranchFoliage"]
	for i in range(trunks.instance_count):
		var far_bank := i%2==0
		var x := rng.randf_range(78.0,181.0)*(-1 if i%4<2 else 1)
		var inset := rng.randf_range(5.2,31.0)
		var z: float = scene.terrain.far_z(x)-inset if far_bank else scene.terrain.near_z(x)+inset
		var h := rng.randf_range(4.5,10.0)+0.14*inset
		var p := Vector3(x,scene.terrain.height_at(Vector2(x,z)),z)
		trunks.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3(h*0.054,h*0.8,h*0.054)),p+Vector3.UP*h*0.37))
		trunks.set_instance_color(i,Color("#5d503c"))
		var tone := Color("#304734").lerp(Color("#839753"),rng.randf()).lerp(Color("#899894"),0.4*smoothstep(76,146,absf(x)))
		for j in range(3):
			var a := 2.0*j+i*1.71
			var offset := Vector3(cos(a)*0.14,0.77-0.095*j,sin(a)*0.14)*h
			var basis := Basis(Vector3.UP,a)*Basis.from_scale(Vector3(0.42,0.51,0.37)*h)
			var index := i*3+j
			distant.set_instance_transform(index,Transform3D(basis,p+offset))
			distant.set_instance_color(index,tone.darkened(0.11*j))
			tips.set_instance_transform(index,Transform3D(basis.scaled(Vector3.ONE*1.4),p+offset))
			tips.set_instance_color(index,tone.lightened(0.05))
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
