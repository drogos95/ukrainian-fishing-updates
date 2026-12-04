extends RefCounted
# Authentication foundation only: never accept an unsigned resource pack.
# A future release step must pin a public key inside the signed base APK.
# Pack paths are versioned; no replacement of existing project resources.
const CHANNEL: String = "godot-lab-content"
const PACKAGE: String = "ua.penguingames.fishing.godotlab"
const MAX_BYTES: int = 134217728
const MAX_DESCRIPTOR: int = 8192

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
	if d.get("kind") != "resources-only" or d.get("engine") != "4.5.1":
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
	var magic: PackedByteArray = file.get_buffer(4)
	file.close()
	if size != int(descriptor["size_bytes"]) or magic.get_string_from_ascii() != "GDPC":
		return {}
	if FileAccess.get_sha256(path) != descriptor["sha256"]:
		return {}
	return descriptor

# Only invoke with an already authenticated local pack in the isolated test.
# Runtime publication/installation is deliberately not enabled in this stage.
static func mount_verified_fixture(path: String, raw: PackedByteArray, signature: PackedByteArray, trusted_key: CryptoKey, base_code: int, installed_revision: int) -> bool:
	if authenticate_pack(path,raw,signature,trusted_key,base_code,installed_revision).is_empty():
		return false
	return ProjectSettings.load_resource_pack(path,false)
