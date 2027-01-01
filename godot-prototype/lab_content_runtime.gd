extends RefCounted
# Runtime consumer of versioned, signed visual resources only.
# CI embeds only the content public key into the APK build metadata.
# Never fetch a trust key from the network or user storage.
const BASE_METADATA: String = "res://assets/lab-build.json"
const Pack = preload("res://lab_content_pack.gd")
const Boot = preload("res://lab_content_boot.gd")
const RosTerrain = preload("res://ros_terrain.gd")
const MAX_VISUAL_BYTES: int = 8192
const ICON_SIDE: int = 128
const ICON_BYTES: int = ICON_SIDE * ICON_SIDE * 4
const MAX_ICONS: int = 217
const SHORE_SIDE: int = 64
const SHORE_BYTES: int = SHORE_SIDE * SHORE_SIDE * 3
const MAX_MESH_TRIANGLES: int = 2048
const TRIANGLE_BYTES: int = 36
const AUDIO_RATE: int = 22050
const MAX_AUDIO_BYTES: int = AUDIO_RATE * 2 * 120
const HOME_WIDTH: int = 512
const HOME_HEIGHT: int = 1024
const HOME_BYTES: int = HOME_WIDTH * HOME_HEIGHT * 3
const BANNER_WIDTH: int = 720
const BANNER_HEIGHT: int = 124
const BANNER_KEYS: Array[String] = ["shop","gear","journal","book","water","lock","settings","exit"]
const ATLAS_HEIGHT: int = BANNER_HEIGHT * 8
const ATLAS_BYTES: int = BANNER_WIDTH * ATLAS_HEIGHT * 3
var boot: Boot
var revision: int = 0
var visual: Dictionary = {}

static func pinned_key() -> CryptoKey:
	if not FileAccess.file_exists(BASE_METADATA):
		return null
	var file := FileAccess.open(BASE_METADATA,FileAccess.READ)
	if file == null or file.get_length() > 8192:
		return null
	var info: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not info is Dictionary or not info.get("content_public_key") is String:
		return null
	var pem: String = info["content_public_key"]
	if pem.length() > 2048 or not pem.begins_with("-----BEGIN PUBLIC KEY-----"):
		return null
	var key := CryptoKey.new()
	if key.load_from_string(pem,true) != OK:
		return null
	return key

static func validate_visual(d: Variant) -> Dictionary:
	if not d is Dictionary:
		return {}
	if d.get("schema") == 1:
		if d.size() != 2:
			return {}
	elif d.get("schema") == 2:
		if d.size() != 3 or d.get("shore_texture") != "rgb64":
			return {}
	elif d.get("schema") == 3:
		if d.size() != 4 or d.get("shore_texture") != "rgb64" or d.get("crown_mesh") != "tri-f32":
			return {}
	elif d.get("schema") == 4:
		if d.size() != 5 or d.get("shore_texture") != "rgb64" or d.get("crown_mesh") != "tri-f32":
			return {}
	elif d.get("schema") == 5:
		if d.size() != 6 or d.get("shore_texture") != "rgb64" or d.get("crown_mesh") != "tri-f32":
			return {}
	elif d.get("schema") == 6:
		if d.size() != 7 or d.get("shore_texture") != "rgb64" or d.get("crown_mesh") != "tri-f32":
			return {}
	elif d.get("schema") == 7:
		if d.size() != 8 or d.get("shore_texture") != "rgb64" or d.get("crown_mesh") != "tri-f32":
			return {}
	elif d.get("schema") == 8:
		if d.size() != 9 or d.get("shore_texture") != "rgb64" or d.get("crown_mesh") != "tri-f32":
			return {}
	elif d.get("schema") == 9:
		if d.size() != 10 or d.get("shore_texture") != "rgb64" or d.get("crown_mesh") != "tri-f32":
			return {}
	elif d.get("schema") == 10:
		if d.size() != 11 or d.get("shore_texture") != "rgb64" or d.get("crown_mesh") != "tri-f32":
			return {}
	elif d.get("schema") == 11:
		if d.size() != 12 or d.get("shore_texture") != "rgb64" or d.get("crown_mesh") != "tri-f32":
			return {}
	elif d.get("schema") == 12:
		if d.size() != 13 or d.get("shore_texture") != "rgb64" or d.get("crown_mesh") != "tri-f32":
			return {}
	elif d.get("schema") == 13:
		if d.size() != 14 or d.get("shore_texture") != "rgb64" or d.get("crown_mesh") != "tri-f32":
			return {}
	elif d.get("schema") == 14:
		if d.size() != 15 or d.get("shore_texture") != "rgb64" or d.get("crown_mesh") != "tri-f32":
			return {}
	else:
		return {}
	var speed: Variant = d.get("flow_speed")
	if not (speed is int or speed is float) or not is_finite(float(speed)) or float(speed) < 0.1 or float(speed) > 2.0:
		return {}
	var config: Dictionary = {"flow_speed":float(speed)}
	# JSON numbers are floats in Godot; explicit equality matches both encodings.
	if d.get("schema") == 2 or d.get("schema") == 3 or d.get("schema") == 4 or d.get("schema") == 5 or d.get("schema") == 6 or d.get("schema") == 7 or d.get("schema") == 8 or d.get("schema") == 9 or d.get("schema") == 10 or d.get("schema") == 11 or d.get("schema") == 12 or d.get("schema") == 13 or d.get("schema") == 14:
		config["shore_texture"] = "rgb64"
	if d.get("schema") == 3 or d.get("schema") == 4 or d.get("schema") == 5 or d.get("schema") == 6 or d.get("schema") == 7 or d.get("schema") == 8 or d.get("schema") == 9 or d.get("schema") == 10 or d.get("schema") == 11 or d.get("schema") == 12 or d.get("schema") == 13 or d.get("schema") == 14:
		config["crown_mesh"] = "tri-f32"
	if d.get("schema") == 4 or d.get("schema") == 5 or d.get("schema") == 6 or d.get("schema") == 7 or d.get("schema") == 8 or d.get("schema") == 9 or d.get("schema") == 10 or d.get("schema") == 11 or d.get("schema") == 12 or d.get("schema") == 13 or d.get("schema") == 14:
		var atmosphere: Dictionary = validate_atmosphere(d.get("atmosphere"))
		if atmosphere.is_empty():
			return {}
		config["atmosphere"] = atmosphere
	if d.get("schema") == 5 or d.get("schema") == 6 or d.get("schema") == 7 or d.get("schema") == 8 or d.get("schema") == 9 or d.get("schema") == 10 or d.get("schema") == 11 or d.get("schema") == 12 or d.get("schema") == 13 or d.get("schema") == 14:
		var relief: Variant = d.get("bank_relief")
		if not (relief is int or relief is float) or not is_finite(float(relief)) or float(relief) < 0.0 or float(relief) > 2.0:
			return {}
		config["bank_relief"] = float(relief)
	if d.get("schema") == 6 or d.get("schema") == 7 or d.get("schema") == 8 or d.get("schema") == 9 or d.get("schema") == 10 or d.get("schema") == 11 or d.get("schema") == 12 or d.get("schema") == 13 or d.get("schema") == 14:
		var architecture: Dictionary = validate_architecture(d.get("architecture"))
		if architecture.is_empty():
			return {}
		config["architecture"] = architecture
	if d.get("schema") == 7 or d.get("schema") == 8 or d.get("schema") == 9 or d.get("schema") == 10 or d.get("schema") == 11 or d.get("schema") == 12 or d.get("schema") == 13 or d.get("schema") == 14:
		var weather: Dictionary = validate_weather(d.get("weather"))
		if weather.is_empty():
			return {}
		config["atmosphere"]["weather"] = weather
	if d.get("schema") == 8 or d.get("schema") == 9 or d.get("schema") == 10 or d.get("schema") == 11 or d.get("schema") == 12 or d.get("schema") == 13 or d.get("schema") == 14:
		var audio: Variant = d.get("audio")
		if not audio is Dictionary or audio.size() != 2 or not audio.get("ambient") is bool or not audio.get("music") is bool:
			return {}
		config["audio"] = audio.duplicate()
	if d.get("schema") == 9 or d.get("schema") == 10 or d.get("schema") == 11 or d.get("schema") == 12 or d.get("schema") == 13 or d.get("schema") == 14:
		if not d.get("home_background") is bool:
			return {}
		config["home_background"] = d["home_background"]
	if d.get("schema") == 10 or d.get("schema") == 11 or d.get("schema") == 12 or d.get("schema") == 13 or d.get("schema") == 14:
		if not d.get("home_atlas") is bool:
			return {}
		config["home_atlas"] = d["home_atlas"]
	if d.get("schema") == 11 or d.get("schema") == 12 or d.get("schema") == 13 or d.get("schema") == 14:
		var palette: Dictionary = validate_menu_palette(d.get("menu_palette"))
		if palette.is_empty():
			return {}
		config["menu_palette"] = palette
	if d.get("schema") == 12 or d.get("schema") == 13 or d.get("schema") == 14:
		var icons: Variant = d.get("menu_icons")
		if not icons is Array or icons.size() > MAX_ICONS:
			return {}
		var seen: Dictionary = {}
		for key in icons:
			if not valid_icon_key(key) or seen.has(key):
				return {}
			seen[key] = true
		config["menu_icons"] = icons.duplicate()
	if d.get("schema") == 13 or d.get("schema") == 14:
		var bodies: Variant = d.get("reel_bodies")
		if not bodies is Array or bodies.size() > 6:
			return {}
		var used: Dictionary = {}
		for name in bodies:
			if not valid_reel_body_key(name) or used.has(name):
				return {}
			used[name] = true
		config["reel_bodies"] = bodies.duplicate()
	if d.get("schema") == 14:
		var rods: Variant = d.get("rod_bodies")
		if not rods is Array or rods.size() > 16:
			return {}
		var used_rods: Dictionary = {}
		for name in rods:
			if not valid_rod_body_key(name) or used_rods.has(name):
				return {}
			used_rods[name] = true
		config["rod_bodies"] = rods.duplicate()
	return config

static func valid_rod_body_key(key: Variant) -> bool:
	if not key is String:
		return false
	for mode in ["float","spin","feeder"]:
		for i in range(4 if mode == "feeder" else 6):
			if key == "rod-%s-%d" % [mode,i]:
				return true
	return false

static func read_rod_body(prefix: String, key: String) -> ArrayMesh:
	if not valid_rod_body_key(key):
		return null
	var file := FileAccess.open(prefix+key+".tri",FileAccess.READ)
	if file == null:
		return null
	var length: int = file.get_length()
	if length <= 0 or length > MAX_MESH_TRIANGLES*TRIANGLE_BYTES or length % TRIANGLE_BYTES != 0:
		file.close()
		return null
	var bytes: PackedByteArray = file.get_buffer(length)
	file.close()
	if bytes.size() != length:
		return null
	return reel_body_from_bytes(bytes)

static func valid_reel_body_key(key: Variant) -> bool:
	return key is String and key in ["reel-0","reel-1","reel-2","reel-3","reel-4","reel-5"]

static func reel_body_from_bytes(bytes: PackedByteArray) -> ArrayMesh:
	var mesh: ArrayMesh = mesh_from_bytes(bytes)
	if mesh == null:
		return null
	var bounds: AABB = mesh.get_aabb()
	if bounds.size.x < 0.05 or bounds.size.y < 0.05 or bounds.size.z < 0.05:
		return null
	return mesh

static func read_reel_body(prefix: String, key: String) -> ArrayMesh:
	if not valid_reel_body_key(key):
		return null
	var file := FileAccess.open(prefix+key+".tri",FileAccess.READ)
	if file == null:
		return null
	var length: int = file.get_length()
	if length <= 0 or length > MAX_MESH_TRIANGLES*TRIANGLE_BYTES or length % TRIANGLE_BYTES != 0:
		file.close()
		return null
	var bytes: PackedByteArray = file.get_buffer(length)
	file.close()
	if bytes.size() != length:
		return null
	return reel_body_from_bytes(bytes)

static func valid_icon_key(key: Variant) -> bool:
	if not key is String or key.is_empty() or key.length() > 32:
		return false
	for ch in key:
		if not "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-".contains(ch):
			return false
	return true

static func read_menu_icon(prefix: String, key: String) -> Image:
	if not valid_icon_key(key):
		return null
	var file := FileAccess.open(prefix+"icon-"+key+".rgba",FileAccess.READ)
	if file == null:
		return null
	if file.get_length() != ICON_BYTES:
		file.close()
		return null
	var pixels: PackedByteArray = file.get_buffer(ICON_BYTES)
	file.close()
	if pixels.size() != ICON_BYTES:
		return null
	return Image.create_from_data(ICON_SIDE,ICON_SIDE,false,Image.FORMAT_RGBA8,pixels)

# Existing controls retain the same ImageTexture resource; changing its image
# updates already-open cards as well as cards constructed later.
static func replace_icon_image(proxy: ImageTexture, replacement: Image, original: Image) -> void:
	var image: Image = replacement if replacement != null else original
	if proxy != null and image != null and not image.is_empty():
		proxy.set_image(image)

# The palette is deliberately narrow: inherited surfaces only. Geometry,
# font metrics, per-control overrides and interaction semantics stay intact.
static func validate_menu_palette(raw: Variant) -> Dictionary:
	if not raw is Dictionary or raw.size() != 4:
		return {}
	var result: Dictionary = {}
	for name in ["panel","button","edge"]:
		var code: Variant = raw.get(name)
		if not code is String or code.length() != 7 or not code.begins_with("#"):
			return {}
		for ch in code.substr(1).to_lower():
			if not "0123456789abcdef".contains(ch):
				return {}
		var color := Color(code)
		# Preserve contrast with the existing cream-colored text.
		if name != "edge" and maxf(color.r,maxf(color.g,color.b)) > 0.35:
			return {}
		result[name] = color
	var opacity: Variant = raw.get("opacity")
	if not (opacity is int or opacity is float) or not is_finite(float(opacity)) or float(opacity) < 0.55 or float(opacity) > 1.0:
		return {}
	result["opacity"] = float(opacity)
	return result

# Reuse the actual Theme object shared by open and future menu pages.
# Clone pristine styleboxes on every application, including reset.
static func apply_menu_palette(target: Theme, original: Theme, config: Dictionary) -> void:
	if target == null or original == null:
		return
	var palette: Dictionary = config.get("menu_palette",{})
	var slots: Dictionary = {"AcceptDialog":["panel"],"PanelContainer":["panel"],"Button":["normal","hover","pressed","disabled","focus"],"OptionButton":["normal","hover","pressed","disabled","focus"],"CheckButton":["normal","hover","pressed","disabled","focus"],"ItemList":["panel","selected","selected_focus"],"PopupMenu":["panel","hover"]}
	for kind in slots:
		for state in slots[kind]:
			var base: StyleBoxFlat = original.get_stylebox(state,kind) as StyleBoxFlat
			if base == null:
				continue
			var style: StyleBoxFlat = base.duplicate()
			if not palette.is_empty():
				var is_panel: bool = state == "panel"
				var shade: Color = palette["panel"] if is_panel else palette["button"]
				if state == "hover":
					shade = shade.lightened(0.08)
				elif state in ["pressed","selected","selected_focus"]:
					shade = shade.lightened(0.12)
				elif state == "disabled":
					shade = shade.darkened(0.18)
				shade.a = 0.0 if state == "focus" else float(palette["opacity"])
				style.bg_color = shade
				var border: Color = palette["edge"]
				border.a = base.border_color.a
				style.border_color = border
			target.set_stylebox(state,kind,style)

static func read_home_atlas(prefix: String) -> ImageTexture:
	var file := FileAccess.open(prefix+"banners.rgb",FileAccess.READ)
	if file == null:
		return null
	if file.get_length() != ATLAS_BYTES:
		file.close()
		return null
	var pixels: PackedByteArray = file.get_buffer(ATLAS_BYTES)
	file.close()
	if pixels.size() != ATLAS_BYTES:
		return null
	var image := Image.create_from_data(BANNER_WIDTH,ATLAS_HEIGHT,false,Image.FORMAT_RGB8,pixels)
	if image == null or image.is_empty():
		return null
	return ImageTexture.create_from_image(image)

static func banner_texture(config: Dictionary, key: String, fallback: Texture2D) -> AtlasTexture:
	var index: int = BANNER_KEYS.find(key)
	if index < 0:
		return null
	var replacement: Variant = config.get("home_atlas")
	var atlas: Texture2D = replacement if replacement is Texture2D else fallback
	if atlas == null or atlas.get_width() < BANNER_WIDTH or atlas.get_height() < ATLAS_HEIGHT:
		return null
	var slice := AtlasTexture.new()
	slice.atlas = atlas
	slice.region = Rect2(0,index*BANNER_HEIGHT,BANNER_WIDTH,BANNER_HEIGHT)
	slice.filter_clip = true
	return slice

# A bounded raw RGB image avoids arbitrary resources and unbounded decoders.
static func read_home_background(prefix: String) -> ImageTexture:
	var file := FileAccess.open(prefix+"home.rgb",FileAccess.READ)
	if file == null:
		return null
	if file.get_length() != HOME_BYTES:
		file.close()
		return null
	var pixels: PackedByteArray = file.get_buffer(HOME_BYTES)
	file.close()
	if pixels.size() != HOME_BYTES:
		return null
	var image := Image.create_from_data(HOME_WIDTH,HOME_HEIGHT,false,Image.FORMAT_RGB8,pixels)
	if image == null or image.is_empty():
		return null
	return ImageTexture.create_from_image(image)

static func select_home_background(config: Dictionary, fallback: Texture2D) -> Texture2D:
	var candidate: Variant = config.get("home_background")
	return candidate if candidate is Texture2D else fallback

# Fixed signed raw PCM: no arbitrary resource loader or codec dependencies.
static func valid_pcm_length(length: int) -> bool:
	return length >= AUDIO_RATE*2 and length <= MAX_AUDIO_BYTES and length % 2 == 0

static func read_loop(prefix: String, name: String) -> AudioStreamWAV:
	var file := FileAccess.open(prefix+name+".pcm",FileAccess.READ)
	if file == null:
		return null
	var length: int = file.get_length()
	if not valid_pcm_length(length):
		file.close()
		return null
	var bytes: PackedByteArray = file.get_buffer(length)
	file.close()
	if bytes.size() != length:
		return null
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = AUDIO_RATE
	stream.stereo = false
	stream.data = bytes
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = length >> 1
	return stream

# Only called after a revision has been confirmed; a rejected revision never
# reaches either audio player. Muted/hidden playback stops rather than looping.
static func sync_loop(player: AudioStreamPlayer, stream: AudioStream, audible: bool, volume: float) -> void:
	if player.stream != stream:
		player.stop()
		player.stream = stream
	var gain: float = clampf(volume,0.0,100.0)/100.0
	player.volume_db = linear_to_db(maxf(gain,0.0001))
	if stream != null and audible and gain > 0.0:
		if not player.playing:
			player.play()
	elif player.playing:
		player.stop()

static func default_weather() -> Dictionary:
	return {"fog_enabled":false,"fog_density":0.01,"fog_color":Color(0.5,0.6,0.7),"sun_pitch":-32.0,"sun_yaw":-36.0}

static func validate_weather(raw: Variant) -> Dictionary:
	if not raw is Dictionary or raw.size() != 5 or not raw.get("fog_enabled") is bool:
		return {}
	var color: Variant = raw.get("fog_color")
	if not color is String or color.length() != 7 or not color.begins_with("#"):
		return {}
	for ch in color.substr(1).to_lower():
		if not "0123456789abcdef".contains(ch):
			return {}
	var result: Dictionary = {"fog_enabled":raw["fog_enabled"],"fog_color":Color(color)}
	var limits: Dictionary = {"fog_density":Vector2(0.0001,0.08),"sun_pitch":Vector2(-89.0,-2.0),"sun_yaw":Vector2(-180.0,180.0)}
	for name in limits:
		var n: Variant = raw.get(name)
		var bounds: Vector2 = limits[name]
		if not (n is int or n is float) or not is_finite(float(n)) or float(n) < bounds.x or float(n) > bounds.y:
			return {}
		result[name] = float(n)
	return result

# Recipes contain bounded primitive geometry only, no resource paths or code.
# Empty lists retain the built-in model for that landmark.
static func validate_architecture(raw: Variant) -> Dictionary:
	if not raw is Dictionary or raw.size() != 2:
		return {}
	var result: Dictionary = {}
	for name in ["church","bell"]:
		var list: Variant = raw.get(name)
		if not list is Array or list.size() > 24:
			return {}
		var parts: Array = []
		for part in list:
			if not part is Dictionary or part.size() != 4 or not part.get("shape") in ["box","cylinder","sphere"]:
				return {}
			var pos: Variant = part.get("position")
			var size: Variant = part.get("size")
			if not pos is Array or not size is Array or pos.size() != 3 or size.size() != 3:
				return {}
			for axis in range(3):
				if not (pos[axis] is int or pos[axis] is float) or not (size[axis] is int or size[axis] is float):
					return {}
				if not is_finite(float(pos[axis])) or not is_finite(float(size[axis])) or float(size[axis]) < 0.02 or float(size[axis]) > 4.0:
					return {}
				var edge: float = float(size[axis])*0.5
				if axis == 1:
					if float(pos[axis])-edge < -0.05 or float(pos[axis])+edge > 4.5:
						return {}
				elif absf(float(pos[axis]))+edge > 2.5:
					return {}
			var code: Variant = part.get("color")
			if not code is String or code.length() != 7 or not code.begins_with("#"):
				return {}
			for ch in code.substr(1).to_lower():
				if not "0123456789abcdef".contains(ch):
					return {}
			parts.append({"shape":part["shape"],"position":Vector3(float(pos[0]),float(pos[1]),float(pos[2])),"size":Vector3(float(size[0]),float(size[1]),float(size[2])),"color":Color(code)})
		result[name] = parts
	return result

static func default_atmosphere() -> Dictionary:
	return {"sky_top":Color("#829eb3"),"sky_horizon":Color("#d9d9be"),"ambient":Color("#dce6e4"),"sun_color":Color("#fff0cd"),"water_deep":Color(0.19,0.34,0.36,1.0),"water_sky":Color(0.56,0.68,0.72,1.0),"ambient_energy":0.7,"sun_energy":1.1}

static func validate_atmosphere(raw: Variant) -> Dictionary:
	if not raw is Dictionary or raw.size() != 8:
		return {}
	var result: Dictionary = {}
	for name in ["sky_top","sky_horizon","ambient","sun_color","water_deep","water_sky"]:
		var code: Variant = raw.get(name)
		if not code is String or code.length() != 7 or not code.begins_with("#"):
			return {}
		for ch in code.substr(1).to_lower():
			if not "0123456789abcdef".contains(ch):
				return {}
		result[name] = Color(code)
	for name in ["ambient_energy","sun_energy"]:
		var energy: Variant = raw.get(name)
		if not (energy is int or energy is float) or not is_finite(float(energy)) or float(energy) < 0.05 or float(energy) > 2.0:
			return {}
		result[name] = float(energy)
	return result

static func atmosphere_targets_ready(env: Environment, sun: DirectionalLight3D) -> bool:
	return env != null and sun != null and env.sky != null and env.sky.sky_material is ProceduralSkyMaterial

static func snapshot_atmosphere(material: ShaderMaterial, env: Environment, sun: DirectionalLight3D) -> Dictionary:
	var sky: ProceduralSkyMaterial = env.sky.sky_material
	return {"sky_top":sky.sky_top_color,"sky_horizon":sky.sky_horizon_color,"ambient":env.ambient_light_color,"sun_color":sun.light_color,"water_deep":material.get_shader_parameter("deep_color"),"water_sky":material.get_shader_parameter("sky_tint"),"ambient_energy":env.ambient_light_energy,"sun_energy":sun.light_energy,"weather":{"fog_enabled":env.fog_enabled,"fog_density":env.fog_density,"fog_color":env.fog_light_color,"sun_pitch":sun.rotation_degrees.x,"sun_yaw":sun.rotation_degrees.y}}

static func apply_atmosphere(config: Dictionary, material: ShaderMaterial, env: Environment, sun: DirectionalLight3D) -> void:
	var sky: ProceduralSkyMaterial = env.sky.sky_material
	sky.sky_top_color = config["sky_top"]
	sky.sky_horizon_color = config["sky_horizon"]
	env.ambient_light_color = config["ambient"]
	env.ambient_light_energy = config["ambient_energy"]
	sun.light_color = config["sun_color"]
	sun.light_energy = config["sun_energy"]
	material.set_shader_parameter("deep_color",config["water_deep"])
	material.set_shader_parameter("sky_tint",config["water_sky"])
	var weather: Dictionary = config.get("weather",default_weather())
	env.fog_light_color = weather["fog_color"]
	env.fog_density = weather["fog_density"]
	env.fog_enabled = weather["fog_enabled"]
	sun.rotation_degrees = Vector3(float(weather["sun_pitch"]),float(weather["sun_yaw"]),0.0)

# Deliberately accept only bounded triangle coordinates, not executable
# Godot resources, serialized objects or arbitrary imported scenes.
static func mesh_from_bytes(data: PackedByteArray) -> ArrayMesh:
	if data.is_empty() or data.size() % TRIANGLE_BYTES != 0 or data.size() > MAX_MESH_TRIANGLES * TRIANGLE_BYTES:
		return null
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	for offset in range(0,data.size(),TRIANGLE_BYTES):
		var tri := PackedVector3Array()
		for j in range(3):
			var pos: int = offset+j*12
			var p := Vector3(data.decode_float(pos),data.decode_float(pos+4),data.decode_float(pos+8))
			if not p.is_finite() or absf(p.x) > 0.75 or absf(p.y) > 0.75 or absf(p.z) > 0.75:
				return null
			tri.append(p)
		var n: Vector3 = (tri[2]-tri[0]).cross(tri[1]-tri[0])
		if n.length_squared() < 0.0000000001:
			return null
		n = n.normalized()
		for p in tri:
			vertices.append(p)
			normals.append(n)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh if mesh.get_surface_count() == 1 else null

static func read_visual(prefix: String, decode_audio: bool = not OS.has_feature("android")) -> Dictionary:
	var file := FileAccess.open(prefix+"ros-visual.json",FileAccess.READ)
	if file == null:
		return {}
	if file.get_length() > MAX_VISUAL_BYTES:
		file.close()
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	var config: Dictionary = validate_visual(parsed)
	if config.has("shore_texture"):
		var texture_file := FileAccess.open(prefix+"shore.rgb",FileAccess.READ)
		if texture_file == null:
			return {}
		if texture_file.get_length() != SHORE_BYTES:
			texture_file.close()
			return {}
		var data: PackedByteArray = texture_file.get_buffer(SHORE_BYTES)
		texture_file.close()
		if data.size() != SHORE_BYTES:
			return {}
		var image := Image.create_from_data(SHORE_SIDE,SHORE_SIDE,false,Image.FORMAT_RGB8,data)
		if image == null or image.is_empty():
			return {}
		config["shore_texture"] = ImageTexture.create_from_image(image)
		if config["shore_texture"] == null:
			return {}
	if config.has("crown_mesh"):
		var mesh_file := FileAccess.open(prefix+"crown.tri",FileAccess.READ)
		if mesh_file == null:
			return {}
		var length: int = mesh_file.get_length()
		if length <= 0 or length > MAX_MESH_TRIANGLES*TRIANGLE_BYTES or length % TRIANGLE_BYTES != 0:
			mesh_file.close()
			return {}
		var bytes: PackedByteArray = mesh_file.get_buffer(length)
		mesh_file.close()
		if bytes.size() != length:
			return {}
		var crown: ArrayMesh = mesh_from_bytes(bytes)
		if crown == null:
			return {}
		config["crown_mesh"] = crown
	if config.has("audio"):
		var flags: Dictionary = config["audio"]
		var streams: Dictionary = {}
		for name in ["ambient","music"]:
			if flags[name]:
				if not decode_audio:
					# The PCK hash covers the bytes. Check structure without allocating
					# audio buffers or invoking the Android WAV resource path.
					var pcm := FileAccess.open(prefix+name+".pcm",FileAccess.READ)
					if pcm == null or not valid_pcm_length(pcm.get_length()):
						return {}
					pcm.close()
					continue
				var stream: AudioStreamWAV = read_loop(prefix,name)
				if stream == null:
					return {}
				streams[name] = stream
		config["audio"] = streams
	if config.has("home_background"):
		if config["home_background"]:
			var background: ImageTexture = read_home_background(prefix)
			if background == null:
				return {}
			config["home_background"] = background
		else:
			config.erase("home_background")
	if config.has("home_atlas"):
		if config["home_atlas"]:
			var atlas: ImageTexture = read_home_atlas(prefix)
			if atlas == null:
				return {}
			config["home_atlas"] = atlas
		else:
			config.erase("home_atlas")
	if config.has("menu_icons"):
		var keys: Array = config["menu_icons"]
		var images: Dictionary = {}
		for key in keys:
			var icon: Image = read_menu_icon(prefix,str(key))
			if icon == null or icon.is_empty():
				return {}
			images[key] = icon
		config["menu_icons"] = images
	if config.has("reel_bodies"):
		var bodies: Dictionary = {}
		for key in config["reel_bodies"]:
			var body: ArrayMesh = read_reel_body(prefix,str(key))
			if body == null:
				return {}
			bodies[key] = body
		config["reel_bodies"] = bodies
	if config.has("rod_bodies"):
		var rod_meshes: Dictionary = {}
		for key in config["rod_bodies"]:
			var body: ArrayMesh = read_rod_body(prefix,str(key))
			if body == null:
				return {}
			rod_meshes[key] = body
		config["rod_bodies"] = rod_meshes
	return config

static func apply_visual(config: Dictionary, material: ShaderMaterial, shore: ShaderMaterial = null, crown_batch: MultiMesh = null, base_crown: Mesh = null, env: Environment = null, sun: DirectionalLight3D = null, terrain: Node = null) -> bool:
	if config.is_empty() or material == null or (config.has("shore_texture") and shore == null):
		return false
	if config.has("crown_mesh") and (crown_batch == null or base_crown == null or not config["crown_mesh"] is Mesh):
		return false
	if crown_batch != null and base_crown == null:
		return false
	var atmosphere_ready: bool = atmosphere_targets_ready(env,sun)
	if (config.has("atmosphere") or env != null or sun != null) and not atmosphere_ready:
		return false
	if (config.has("bank_relief") or config.has("architecture")) and terrain == null:
		return false
	var next_bank: ArrayMesh
	if terrain != null:
		if not terrain.has_method("create_bank_mesh") or not is_instance_valid(terrain.banks_mesh):
			return false
		next_bank = terrain.create_bank_mesh(float(config.get("bank_relief",RosTerrain.DEFAULT_BANK_RELIEF)))
		if next_bank == null or not terrain.has_method("apply_landmark_recipe"):
			return false
		if not terrain.apply_landmark_recipe(config.get("architecture",{})):
			return false
	material.set_shader_parameter("flow_speed",float(config["flow_speed"]))
	if shore != null:
		shore.set_shader_parameter("shore_detail",config.get("shore_texture"))
		shore.set_shader_parameter("use_shore_detail",config.has("shore_texture"))
	if crown_batch != null:
		crown_batch.mesh = config.get("crown_mesh",base_crown)
	if atmosphere_ready:
		apply_atmosphere(config.get("atmosphere",default_atmosphere()),material,env,sun)
	if terrain != null:
		terrain.banks_mesh.mesh = next_bank
	return true

# Apply only validated visual resources, not arbitrary scripts or scene files.
# The boot journal records a trial before mounting. Keep mounted files until exit.
# On any rejection restore the exact old material value and keep the last good revision.
func activate_hot(material: ShaderMaterial, shore: ShaderMaterial = null, crown_batch: MultiMesh = null, base_crown: Mesh = null, env: Environment = null, sun: DirectionalLight3D = null, terrain: Node = null) -> bool:
	if boot == null or not boot.ready or material == null:
		return false
	var candidate: int = int(boot.state["candidate"])
	if candidate <= revision or bool(boot.state["trial"]):
		return false
	var old_speed: Variant = material.get_shader_parameter("flow_speed")
	if not (old_speed is float or old_speed is int) or not is_finite(float(old_speed)):
		return false
	if boot.begin_boot() != candidate:
		return false
	var d: Dictionary = Pack.inspect_staged(boot.base_code,candidate,boot.trusted_key,0)
	var config: Dictionary = {}
	if not d.is_empty():
		var path: String = Pack.revision_directory(boot.base_code,candidate).path_join("content.pck")
		if ProjectSettings.load_resource_pack(path,false):
			config = read_visual(str(d["prefix"]))
	if config.is_empty():
		boot.reject_boot(candidate)
		return false
	var old_texture: Variant = shore.get_shader_parameter("shore_detail") if shore != null else null
	var old_enabled: Variant = shore.get_shader_parameter("use_shore_detail") if shore != null else false
	var old_mesh: Mesh = crown_batch.mesh if crown_batch != null else null
	var old_atmosphere: Dictionary = snapshot_atmosphere(material,env,sun) if atmosphere_targets_ready(env,sun) else {}
	var old_bank: Mesh = terrain.banks_mesh.mesh if terrain != null and is_instance_valid(terrain.banks_mesh) else null
	var old_architecture: Dictionary = terrain.landmark_recipe.duplicate(true) if terrain != null else {}
	if not apply_visual(config,material,shore,crown_batch,base_crown,env,sun,terrain):
		boot.reject_boot(candidate)
		return false
	var applied: Variant = material.get_shader_parameter("flow_speed")
	if not (applied is float or applied is int) or not is_equal_approx(float(applied),float(config["flow_speed"])) or not boot.confirm_boot(candidate):
		material.set_shader_parameter("flow_speed",old_speed)
		if shore != null:
			shore.set_shader_parameter("shore_detail",old_texture)
			shore.set_shader_parameter("use_shore_detail",old_enabled)
		if crown_batch != null:
			crown_batch.mesh = old_mesh
		if not old_atmosphere.is_empty():
			apply_atmosphere(old_atmosphere,material,env,sun)
		if terrain != null and old_bank != null:
			terrain.banks_mesh.mesh = old_bank
			terrain.apply_landmark_recipe(old_architecture)
		boot.reject_boot(candidate)
		return false
	revision = candidate
	visual = config
	return true

func prepare(base: int, key: CryptoKey) -> Dictionary:
	revision = 0
	visual.clear()
	boot = null
	if key == null or base <= 0:
		return {}
	boot = Boot.new(base,key)
	if not boot.ready:
		return {}
	# At most candidate, active and previous. Never mount over APK resources.
	for attempt in range(3):
		var selected: int = boot.begin_boot()
		if selected == 0:
			return {}
		var descriptor: Dictionary = Pack.inspect_staged(base,selected,key,0)
		if not descriptor.is_empty():
			var path: String = Pack.revision_directory(base,selected).path_join("content.pck")
			if ProjectSettings.load_resource_pack(path,false):
				var config: Dictionary = read_visual(str(descriptor["prefix"]))
				if not config.is_empty():
					revision = selected
					visual = config
					return visual.duplicate()
		if not boot.reject_boot(selected):
			return {}
	return {}

# Called by the main scene only after the selected content was applied and
# startup finished. Confirming the already active revision is a no-op.
func confirm_ready(guard_scene: bool = false) -> bool:
	if boot == null or revision <= 0 or visual.is_empty():
		return false
	if int(boot.state["active"]) == revision and not boot.state["trial"]:
		return true
	return boot.confirm_boot(revision,guard_scene)

const TRIAL_FRAMES: int = 60
var first_frame: int = -1

# Call before enabling the river viewport, and on focus loss or scene exit.
# Count drawn frames rather than CPU ticks. Never start an unjournalled trial.
func observe_scene(visible: bool, frames_drawn: int) -> bool:
	if boot == null or revision <= 0 or boot.scene_phase() == Boot.Scene.VERIFIED:
		return true
	if boot.scene_phase() == Boot.Scene.WAITING:
		if not visible:
			return true
		if not boot.transition_scene(revision,Boot.Scene.DRAWING):
			return false
		first_frame = frames_drawn
	elif not visible:
		return boot.transition_scene(revision,Boot.Scene.WAITING)
	elif first_frame >= 0 and frames_drawn-first_frame >= TRIAL_FRAMES:
		return boot.transition_scene(revision,Boot.Scene.VERIFIED)
	return true
