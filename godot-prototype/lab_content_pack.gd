extends RefCounted
# Authentication foundation only: never accept an unsigned resource pack.
# A future release step must pin a public key inside the signed base APK.
# Pack paths are versioned; no replacement of existing project resources.
const CHANNEL: String = "godot-lab-content"
const PACKAGE: String = "ua.penguingames.fishing.godotlab"
const MAX_BYTES: int = 134217728
const MAX_DESCRIPTOR: int = 8192

static func engine_version() -> String:
	var version: Dictionary = Engine.get_version_info()
	return "%d.%d.%d" % [version.major,version.minor,version.patch]

static func positive_int(v: Variant, upper: int) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v) == floor(float(v)) and v >= 1 and v <= upper

static func hex_hash(v: Variant) -> bool:
	if not v is String or v.length() != 64:
		return false
	for c in v:
		if not "0123456789abcdef".contains(c):
			return false
	return true

static func verify_descriptor(raw: PackedByteArray, signature: PackedByteArray, trusted_key: CryptoKey, base_code: int, installed_revision: int) -> Dictionary:
	if raw.is_empty() or raw.size() > MAX_DESCRIPTOR or trusted_key == null or signature.size() != 256:
		return {}
	var context := HashingContext.new()
	if context.start(HashingContext.HASH_SHA256) != OK or context.update(raw) != OK:
		return {}
	if not Crypto.new().verify(HashingContext.HASH_SHA256,context.finish(),signature,trusted_key):
		return {}
	var decoded: Variant = JSON.parse_string(raw.get_string_from_utf8())
	if not decoded is Dictionary:
		return {}
	var d: Dictionary = decoded
	if d.get("schema") != 1 or d.get("channel") != CHANNEL or d.get("package") != PACKAGE:
		return {}
	if not positive_int(d.get("base_code"),2100000000) or int(d["base_code"]) != base_code:
		return {}
	if not positive_int(d.get("revision"),2100000000) or int(d["revision"]) <= installed_revision:
		return {}
	if not positive_int(d.get("size_bytes"),MAX_BYTES) or not hex_hash(d.get("sha256")):
		return {}
	if d.get("kind") != "resources-only" or d.get("engine") != engine_version():
		return {}
	var prefix: String = "res://lab_content/b%d/r%d/" % [base_code,int(d["revision"])]
	if d.get("prefix") != prefix:
		return {}
	return d

static func authenticate_pack(path: String, raw: PackedByteArray, signature: PackedByteArray, trusted_key: CryptoKey, base_code: int, installed_revision: int) -> Dictionary:
	var descriptor: Dictionary = verify_descriptor(raw,signature,trusted_key,base_code,installed_revision)
	if descriptor.is_empty() or not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null:
		return {}
	var size: int = file.get_length()
	var header: PackedByteArray = file.get_buffer(20)
	file.close()
	if size != int(descriptor["size_bytes"]) or header.size() != 20 or header.slice(0,4).get_string_from_ascii() != "GDPC":
		return {}
	# GDPC + format, then three little-endian uint32 engine components.
	var producer: String = "%d.%d.%d" % [header.decode_u32(8),header.decode_u32(12),header.decode_u32(16)]
	if producer != descriptor["engine"]:
		return {}
	if FileAccess.get_sha256(path) != descriptor["sha256"]:
		return {}
	return descriptor

# Local transaction only. No network, activation, or replacement of APK resources.
# The caller must supply a trusted public key pinned by the signed base APK.
const STAGING_ROOT: String = "user://lab-content-cache"

static func revision_directory(base_code: int, revision: int) -> String:
	return "%s/b%d-r%d" % [STAGING_ROOT,base_code,revision]

static func write_bytes(path: String, bytes: PackedByteArray) -> bool:
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer(bytes)
	file.flush()
	var ok: bool = file.get_error() == OK
	file.close()
	return ok

static func clear_pending(directory: String) -> void:
	# Remove only the known temporary transaction files.
	for name in ["content.pck","descriptor.json","descriptor.sig"]:
		var path: String = directory.path_join(name)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	if DirAccess.dir_exists_absolute(directory):
		DirAccess.remove_absolute(directory)

static func inspect_staged(base_code: int, revision: int, trusted_key: CryptoKey, installed_revision: int) -> Dictionary:
	if base_code <= 0 or revision <= installed_revision or revision <= 0:
		return {}
	var directory: String = revision_directory(base_code,revision)
	var raw_path: String = directory.path_join("descriptor.json")
	var sig_path: String = directory.path_join("descriptor.sig")
	var raw_file := FileAccess.open(raw_path,FileAccess.READ)
	var sig_file := FileAccess.open(sig_path,FileAccess.READ)
	if raw_file == null or sig_file == null:
		return {}
	if raw_file.get_length() > MAX_DESCRIPTOR or sig_file.get_length() != 256:
		return {}
	var raw: PackedByteArray = raw_file.get_buffer(raw_file.get_length())
	var signature: PackedByteArray = sig_file.get_buffer(256)
	raw_file.close()
	sig_file.close()
	var d: Dictionary = authenticate_pack(directory.path_join("content.pck"),raw,signature,trusted_key,base_code,installed_revision)
	if d.is_empty() or int(d["revision"]) != revision:
		return {}
	return d

static func stage_verified(path: String, raw: PackedByteArray, signature: PackedByteArray, trusted_key: CryptoKey, base_code: int, installed_revision: int) -> bool:
	var d: Dictionary = authenticate_pack(path,raw,signature,trusted_key,base_code,installed_revision)
	if d.is_empty():
		return false
	var directory: String = revision_directory(base_code,int(d["revision"]))
	var pending: String = directory + ".pending"
	# Immutable revisions: an existing staged pack is never overwritten.
	if DirAccess.dir_exists_absolute(directory):
		return false
	clear_pending(pending)
	if DirAccess.make_dir_recursive_absolute(pending) != OK:
		return false
	var pack_path: String = pending.path_join("content.pck")
	var copied: bool = DirAccess.copy_absolute(path,pack_path) == OK
	if not copied or not write_bytes(pending.path_join("descriptor.json"),raw) or not write_bytes(pending.path_join("descriptor.sig"),signature) or authenticate_pack(pack_path,raw,signature,trusted_key,base_code,installed_revision).is_empty():
		clear_pending(pending)
		return false
	# All three files become visible as one directory, or none do.
	if DirAccess.dir_exists_absolute(directory) or DirAccess.rename_absolute(pending,directory) != OK:
		clear_pending(pending)
		return false
	return true

# Only invoke with an already authenticated local pack in the isolated test.
# Runtime publication/installation is deliberately not enabled in this stage.
static func mount_verified_fixture(path: String, raw: PackedByteArray, signature: PackedByteArray, trusted_key: CryptoKey, base_code: int, installed_revision: int) -> bool:
	if authenticate_pack(path,raw,signature,trusted_key,base_code,installed_revision).is_empty():
		return false
	return ProjectSettings.load_resource_pack(path,false)
