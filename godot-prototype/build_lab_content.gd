extends SceneTree
# CI-only resource publisher. The private key is read from an external file,
# never packed, committed, printed or copied to the output directory.
const Pack = preload("res://lab_content_pack.gd")
const Runtime = preload("res://lab_content_runtime.gd")

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() != 5 or not args[0].is_valid_int() or not args[1].is_valid_int() or not args[2].is_valid_float():
		push_error("Usage: base revision flow_speed private_key_path output_directory")
		quit(1)
		return
	var base: int = int(args[0])
	var revision: int = int(args[1])
	var speed: float = float(args[2])
	var ok: bool = build(base,revision,speed,args[3],args[4])
	if not ok:
		push_error("Content build rejected")
	quit(0 if ok else 1)

func build(base: int, revision: int, speed: float, key_path: String, output: String) -> bool:
	if not Pack.positive_int(base,2100000000) or not Pack.positive_int(revision,2100000000):
		return false
	var visual: Dictionary = {"schema":1,"flow_speed":speed}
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
	if packer.pck_start(pack_path) != OK or packer.add_file(prefix+"ros-visual.json",visual_path) != OK or packer.flush() != OK:
		return false
	DirAccess.remove_absolute(visual_path)
	var file := FileAccess.open(pack_path,FileAccess.READ)
	if file == null:
		return false
	var size: int = file.get_length()
	file.close()
	var descriptor: Dictionary = {"schema":1,"channel":Pack.CHANNEL,"package":Pack.PACKAGE,"base_code":base,"revision":revision,"size_bytes":size,"sha256":FileAccess.get_sha256(pack_path),"kind":"resources-only","engine":"4.5.1","prefix":prefix}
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
	print("SIGNED_PCK_BUILD_PASS")
	return true
