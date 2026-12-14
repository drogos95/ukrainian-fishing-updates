extends SceneTree
# CI-only resource publisher. The private key is read from an external file,
# never packed, committed, printed or copied to the output directory.
const Pack = preload("res://lab_content_pack.gd")
const Runtime = preload("res://lab_content_runtime.gd")

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if (args.size() < 5 or args.size() > 10) or not args[0].is_valid_int() or not args[1].is_valid_int() or not args[2].is_valid_float():
		push_error("Usage: base revision flow_speed private_key_path output_directory")
		quit(1)
		return
	var base: int = int(args[0])
	var revision: int = int(args[1])
	var speed: float = float(args[2])
	if args.size() >= 6 and not args[5] in ["shore","vegetation","atmosphere","terrain","architecture","weather","audio","interface","banners","palette","icons","rig","rods"]:
		quit(1)
		return
	var modes: Array[String] = ["shore","vegetation","atmosphere","terrain","architecture","weather","audio","interface","banners","palette","icons","rig","rods"]
	var mode: int = modes.find(args[5]) if args.size() >= 6 else -1
	if args.size() >= 7 and (mode < 7 or (args[6] != "-" and not args[6].is_absolute_path())):
		quit(1)
		return
	if args.size() >= 8 and (mode < 8 or (args[7] != "-" and not args[7].is_absolute_path())):
		quit(1)
		return
	if args.size() >= 9 and (mode < 10 or (args[8] != "-" and not args[8].is_absolute_path())):
		quit(1)
		return
	if args.size() == 10 and (mode < 11 or not args[9].is_absolute_path()):
		quit(1)
		return
	var background_path: String = args[6] if args.size() >= 7 and args[6] != "-" else ""
	var atlas_path: String = args[7] if args.size() >= 8 and args[7] != "-" else ""
	var icons_dir: String = args[8] if args.size() >= 9 and args[8] != "-" else ""
	var bodies_dir: String = args[9] if args.size() == 10 else ""
	var ok: bool = build(base,revision,speed,args[3],args[4],mode >= 0,mode >= 1,mode >= 2,mode >= 3,mode >= 4,mode >= 5,mode >= 6,mode >= 7,background_path,mode >= 8,atlas_path,mode >= 9,mode >= 10,icons_dir,mode >= 11,bodies_dir,mode >= 12)
	if not ok:
		push_error("Content build rejected")
	quit(0 if ok else 1)

func build(base: int, revision: int, speed: float, key_path: String, output: String, with_shore: bool = false, with_crown: bool = false, with_atmosphere: bool = false, with_terrain: bool = false, with_architecture: bool = false, with_weather: bool = false, with_audio: bool = false, with_interface: bool = false, background_path: String = "", with_banners: bool = false, atlas_path: String = "", with_palette: bool = false, with_icons: bool = false, icons_dir: String = "", with_rig: bool = false, bodies_dir: String = "", with_rods: bool = false) -> bool:
	if not Pack.positive_int(base,2100000000) or not Pack.positive_int(revision,2100000000):
		return false
	var visual: Dictionary = {"schema":1,"flow_speed":speed}
	if with_shore:
		visual = {"schema":2,"flow_speed":speed,"shore_texture":"rgb64"}
	if with_crown:
		visual = {"schema":3,"flow_speed":speed,"shore_texture":"rgb64","crown_mesh":"tri-f32"}
	if with_atmosphere:
		visual["schema"] = 4
		visual["atmosphere"] = {"sky_top":"#7899bb","sky_horizon":"#d9d5c2","ambient":"#d1e1ef","sun_color":"#ffe5b9","water_deep":"#31555a","water_sky":"#8ba8b7","ambient_energy":0.8,"sun_energy":1.05}
	if with_terrain:
		visual["schema"] = 5
		visual["bank_relief"] = 1.75
	if with_architecture:
		visual["schema"] = 6
		# Keep the existing church/tower until a reviewed replacement is supplied.
		visual["architecture"] = {"church":[],"bell":[]}
	if with_weather:
		visual["schema"] = 7
		visual["weather"] = {"fog_enabled":true,"fog_density":0.004,"fog_color":"#b4c4cf","sun_pitch":-26.0,"sun_yaw":-36.0}
	if with_audio:
		visual["schema"] = 8
		# Quiet procedural river ambience only. Preserve silence in the menu
		# until the original/approved music has been prepared separately.
		visual["audio"] = {"ambient":true,"music":false}
	if with_interface:
		visual["schema"] = 9
		# No replacement by default: the approved original photo stays in use.
		visual["home_background"] = not background_path.is_empty()
	if with_banners:
		visual["schema"] = 10
		visual["home_atlas"] = not atlas_path.is_empty()
	if with_palette:
		visual["schema"] = 11
		visual["menu_palette"] = {"panel":"#142119","button":"#1c2920","edge":"#b49a56","opacity":0.88}
	var icon_keys: Array[String] = []
	if with_icons:
		visual["schema"] = 12
		if not icons_dir.is_empty():
			var directory := DirAccess.open(icons_dir)
			if directory == null:
				return false
			for filename in directory.get_files():
				if not filename.ends_with(".rgba"):
					return false
				var icon_key: String = filename.trim_suffix(".rgba")
				if not Runtime.valid_icon_key(icon_key):
					return false
				icon_keys.append(icon_key)
			icon_keys.sort()
		visual["menu_icons"] = icon_keys
	var body_keys: Array[String] = []
	var rod_keys: Array[String] = []
	if with_rig:
		visual["schema"] = 13
		if not bodies_dir.is_empty():
			var directory := DirAccess.open(bodies_dir)
			if directory == null:
				return false
			for filename in directory.get_files():
				if not filename.ends_with(".tri"):
					return false
				var body_key: String = filename.trim_suffix(".tri")
				if Runtime.valid_reel_body_key(body_key):
					body_keys.append(body_key)
				elif with_rods and Runtime.valid_rod_body_key(body_key):
					rod_keys.append(body_key)
				else:
					return false
			body_keys.sort()
		visual["reel_bodies"] = body_keys
	if with_rods:
		visual["schema"] = 14
		rod_keys.sort()
		visual["rod_bodies"] = rod_keys
	if Runtime.validate_visual(visual).is_empty() or not output.is_absolute_path() or not key_path.is_absolute_path():
		return false
	var key := CryptoKey.new()
	if key.load(key_path,false) != OK or key.is_public_only():
		return false
	var public_key := CryptoKey.new()
	var public_pem: String = key.save_to_string(true)
	if public_key.load_from_string(public_pem,true) != OK:
		return false
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		return false
	var name: String = "content-b%d" % base
	var pack_path: String = output.path_join("%s-r%d.pck" % [name,revision])
	var descriptor_path: String = output.path_join(name+".json")
	var signature_path: String = output.path_join(name+".sig")
	var public_path: String = output.path_join("content-public.pem")
	for path in [pack_path,descriptor_path,signature_path,public_path]:
		if FileAccess.file_exists(path):
			return false
	var visual_path: String = "user://content-builder-visual.json"
	if not Pack.write_bytes(visual_path,JSON.stringify(visual).to_utf8_buffer()):
		return false
	var prefix: String = "res://lab_content/b%d/r%d/" % [base,revision]
	var packer := PCKPacker.new()
	if packer.pck_start(pack_path) != OK or packer.add_file(prefix+"ros-visual.json",visual_path) != OK:
		return false
	var shore_path: String = "user://content-builder-shore.rgb"
	if with_shore:
		var pixels := PackedByteArray()
		pixels.resize(Runtime.SHORE_BYTES)
		for y in range(Runtime.SHORE_SIDE):
			for x in range(Runtime.SHORE_SIDE):
				var u: float = TAU * float(x) / Runtime.SHORE_SIDE
				var v: float = TAU * float(y) / Runtime.SHORE_SIDE
				var broad: float = 0.5 + 0.25*sin(2.0*u+3.0*v+0.8*cos(3.0*u-v)) + 0.20*cos(5.0*u-4.0*v)
				var grain: float = 0.5 + 0.20*sin(13.0*u+17.0*v) + 0.16*cos(19.0*u-11.0*v)
				var pebble: float = smoothstep(0.64,0.91,0.5+0.26*cos(14.0*u+9.0*v)*cos(9.0*u-17.0*v)+0.22*sin(21.0*u-13.0*v))
				var sand: Color = Color(0.65,0.55,0.39).lerp(Color(0.47,0.40,0.30),smoothstep(0.16,0.78,broad))
				var soil: Color = sand * (0.84+0.32*grain)
				var rgb: Color = soil.lerp(Color(0.58,0.56,0.50),pebble*0.80)
				var i: int = (y*Runtime.SHORE_SIDE+x)*3
				pixels[i] = clampi(roundi(rgb.r*255.0),0,255)
				pixels[i+1] = clampi(roundi(rgb.g*255.0),0,255)
				pixels[i+2] = clampi(roundi(rgb.b*255.0),0,255)
		if not Pack.write_bytes(shore_path,pixels) or packer.add_file(prefix+"shore.rgb",shore_path) != OK:
			return false
	var crown_path: String = "user://content-builder-crown.tri"
	if with_crown:
		# Use a small irregular sphere. A future publisher can replace this
		# triangle payload while the existing instance transforms remain fixed.
		var source := SphereMesh.new()
		source.radius = 0.5
		source.height = 1.0
		source.radial_segments = 14
		source.rings = 8
		var arrays: Array = source.get_mesh_arrays()
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var coords := PackedFloat32Array()
		for i in range(0,indices.size(),3):
			var tri := PackedVector3Array()
			for j in range(3):
				var p: Vector3 = vertices[indices[i+j]]
				p *= 1.0 + 0.16*sin(p.x*9.0+p.z*7.0)*cos(p.y*10.0) + 0.09*cos(p.z*13.0-p.y*8.0)*sin(p.x*12.0) + 0.055*sin(p.y*23.0+p.z*15.0) + 0.035*cos(p.x*21.0-p.y*17.0)
				tri.append(p)
			if (tri[2]-tri[0]).cross(tri[1]-tri[0]).length_squared() < 0.0000000001:
				continue
			for p in tri:
				coords.append(p.x)
				coords.append(p.y)
				coords.append(p.z)
		if Runtime.mesh_from_bytes(coords.to_byte_array()) == null or not Pack.write_bytes(crown_path,coords.to_byte_array()) or packer.add_file(prefix+"crown.tri",crown_path) != OK:
			return false
	var ambient_path: String = "user://content-builder-ambient.pcm"
	if with_audio:
		var frames: int = Runtime.AUDIO_RATE*4
		var pcm := PackedByteArray()
		pcm.resize(frames*2)
		# Filter deterministic noise and fade both edges for a seamless quiet loop.
		var rng := RandomNumberGenerator.new()
		rng.seed = 172048
		var filtered: float = 0.0
		for i in range(frames):
			filtered = 0.94*filtered+0.06*rng.randf_range(-1.0,1.0)
			var fade: float = minf(1.0,minf(float(i),float(frames-1-i))/512.0)
			var ripple: float = 0.65+0.35*sin(TAU*float(i)/float(frames)*3.0)
			pcm.encode_s16(i*2,roundi(filtered*fade*ripple*4200.0))
		if not Pack.write_bytes(ambient_path,pcm) or packer.add_file(prefix+"ambient.pcm",ambient_path) != OK:
			return false
	if with_interface and not background_path.is_empty():
		var background_file := FileAccess.open(background_path,FileAccess.READ)
		if background_file == null:
			return false
		var background_size: int = background_file.get_length()
		background_file.close()
		if background_size != Runtime.HOME_BYTES or packer.add_file(prefix+"home.rgb",background_path) != OK:
			return false
	if with_banners and not atlas_path.is_empty():
		var atlas_file := FileAccess.open(atlas_path,FileAccess.READ)
		if atlas_file == null:
			return false
		var atlas_size: int = atlas_file.get_length()
		atlas_file.close()
		if atlas_size != Runtime.ATLAS_BYTES or packer.add_file(prefix+"banners.rgb",atlas_path) != OK:
			return false
	for icon_key in icon_keys:
		var icon_path: String = icons_dir.path_join(icon_key+".rgba")
		var icon_file := FileAccess.open(icon_path,FileAccess.READ)
		if icon_file == null:
			return false
		var icon_size: int = icon_file.get_length()
		icon_file.close()
		if icon_size != Runtime.ICON_BYTES or packer.add_file(prefix+"icon-"+icon_key+".rgba",icon_path) != OK:
			return false
	var mesh_keys: Array[String] = body_keys.duplicate()
	mesh_keys.append_array(rod_keys)
	for body_key in mesh_keys:
		var body_path: String = bodies_dir.path_join(body_key+".tri")
		var body_file := FileAccess.open(body_path,FileAccess.READ)
		if body_file == null:
			return false
		var body_size: int = body_file.get_length()
		if body_size <= 0 or body_size > Runtime.MAX_MESH_TRIANGLES*Runtime.TRIANGLE_BYTES:
			body_file.close()
			return false
		var body_bytes: PackedByteArray = body_file.get_buffer(body_size)
		body_file.close()
		if Runtime.reel_body_from_bytes(body_bytes) == null or packer.add_file(prefix+body_key+".tri",body_path) != OK:
			return false
	if packer.flush() != OK:
		return false
	if with_audio:
		DirAccess.remove_absolute(ambient_path)
	if with_crown:
		DirAccess.remove_absolute(crown_path)
	DirAccess.remove_absolute(visual_path)
	if with_shore:
		DirAccess.remove_absolute(shore_path)
	var file := FileAccess.open(pack_path,FileAccess.READ)
	if file == null:
		return false
	var size: int = file.get_length()
	file.close()
	var descriptor: Dictionary = {"schema":1,"channel":Pack.CHANNEL,"package":Pack.PACKAGE,"base_code":base,"revision":revision,"size_bytes":size,"sha256":FileAccess.get_sha256(pack_path),"kind":"resources-only","engine":Pack.engine_version(),"prefix":prefix}
	var raw: PackedByteArray = JSON.stringify(descriptor).to_utf8_buffer()
	var hash := HashingContext.new()
	if hash.start(HashingContext.HASH_SHA256) != OK or hash.update(raw) != OK:
		return false
	var signature: PackedByteArray = Crypto.new().sign(HashingContext.HASH_SHA256,hash.finish(),key)
	if Pack.authenticate_pack(pack_path,raw,signature,public_key,base,0).is_empty():
		return false
	if not Pack.write_bytes(descriptor_path,raw) or not Pack.write_bytes(signature_path,signature) or not Pack.write_bytes(public_path,public_pem.to_utf8_buffer()):
		return false
	# Test the exact generated archive using the same runtime reader.
	if not ProjectSettings.load_resource_pack(pack_path,false):
		return false
	var mounted: Dictionary = Runtime.read_visual(prefix)
	if mounted.is_empty() or not is_equal_approx(float(mounted["flow_speed"]),speed):
		return false
	if with_shore and not mounted.has("shore_texture"):
		return false
	if with_crown and not mounted.get("crown_mesh") is Mesh:
		return false
	if with_atmosphere and not mounted.has("atmosphere"):
		return false
	if with_terrain and not is_equal_approx(float(mounted.get("bank_relief",-1.0)),1.75):
		return false
	if with_architecture and not mounted.has("architecture"):
		return false
	if with_weather and not mounted.get("atmosphere",{}).has("weather"):
		return false
	if with_audio and not mounted.get("audio",{}).get("ambient") is AudioStreamWAV:
		return false
	if with_interface and not background_path.is_empty() and not mounted.get("home_background") is Texture2D:
		return false
	if with_banners and not atlas_path.is_empty() and not mounted.get("home_atlas") is Texture2D:
		return false
	if with_palette and not mounted.has("menu_palette"):
		return false
	if with_icons and mounted.get("menu_icons",{}).size() != icon_keys.size():
		return false
	if with_rig and mounted.get("reel_bodies",{}).size() != body_keys.size():
		return false
	if with_rods and mounted.get("rod_bodies",{}).size() != rod_keys.size():
		return false
	print("SIGNED_PCK_BUILD_PASS")
	return true
