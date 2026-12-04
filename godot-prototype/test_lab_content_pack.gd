extends SceneTree
const Pack = preload("res://lab_content_pack.gd")
const BASE: int = 100
const REV: int = 3

func _initialize() -> void:
	var crypto := Crypto.new()
	var key: CryptoKey = crypto.generate_rsa(2048)
	var foreign_key: CryptoKey = crypto.generate_rsa(2048)
	var public_key := CryptoKey.new()
	assert(public_key.load_from_string(key.save_to_string(true),true) == OK)
	var fixture: String = "user://lab-content-fixture.json"
	var file := FileAccess.open(fixture,FileAccess.WRITE)
	assert(file != null)
	file.store_string('{"title":"Рось","revision":3}')
	file.close()
	var pack_path: String = "user://lab-content-test.pck"
	var packer := PCKPacker.new()
	assert(packer.pck_start(pack_path) == OK)
	var prefix: String = "res://lab_content/b100/r3/"
	assert(packer.add_file(prefix+"ros.json",fixture) == OK)
	assert(packer.flush() == OK)
	var packed := FileAccess.open(pack_path,FileAccess.READ)
	assert(packed != null)
	var size: int = packed.get_length()
	packed.close()
	var descriptor: Dictionary = {"schema":1,"channel":Pack.CHANNEL,"package":Pack.PACKAGE,"base_code":BASE,"revision":REV,"size_bytes":size,"sha256":FileAccess.get_sha256(pack_path),"kind":"resources-only","engine":"4.5.1","prefix":prefix}
	var raw: PackedByteArray = JSON.stringify(descriptor).to_utf8_buffer()
	var sig: PackedByteArray = crypto.sign(HashingContext.HASH_SHA256,JSON.stringify(descriptor).sha256_buffer(),key)
	assert(not Pack.authenticate_pack(pack_path,raw,sig,public_key,BASE,2).is_empty())
	assert(Pack.authenticate_pack(pack_path,raw,sig,public_key,BASE,REV).is_empty())
	assert(Pack.authenticate_pack(pack_path,raw,sig,public_key,BASE+1,2).is_empty())
	var foreign_signature: PackedByteArray = crypto.sign(HashingContext.HASH_SHA256,JSON.stringify(descriptor).sha256_buffer(),foreign_key)
	assert(Pack.authenticate_pack(pack_path,raw,foreign_signature,public_key,BASE,2).is_empty())
	var altered: Dictionary = descriptor.duplicate()
	altered["revision"] = 4
	assert(Pack.authenticate_pack(pack_path,JSON.stringify(altered).to_utf8_buffer(),sig,public_key,BASE,2).is_empty())
	assert(Pack.authenticate_pack(fixture,raw,sig,public_key,BASE,2).is_empty())
	assert(Pack.authenticate_pack(pack_path,raw,PackedByteArray(),public_key,BASE,2).is_empty())
	var corrupted: PackedByteArray = FileAccess.get_file_as_bytes(pack_path)
	corrupted[corrupted.size()-1] = corrupted[corrupted.size()-1] ^ 1
	var bad_file := FileAccess.open("user://lab-content-corrupt.pck",FileAccess.WRITE)
	assert(bad_file != null)
	bad_file.store_buffer(corrupted)
	bad_file.close()
	assert(Pack.authenticate_pack("user://lab-content-corrupt.pck",raw,sig,public_key,BASE,2).is_empty())
	assert(Pack.mount_verified_fixture(pack_path,raw,sig,public_key,BASE,2))
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(prefix+"ros.json"))
	assert(parsed is Dictionary and parsed.get("title") == "Рось" and parsed.get("revision") == REV)
	print("SIGNED_PCK_FOUNDATION_PASS")
	quit(0)
