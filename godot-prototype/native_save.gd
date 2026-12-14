extends RefCounted
## Native LAB storage only. Never writes to the legacy bridge or archives.
## Binary Variant payload retains integer dictionary keys and typed arrays.
const SAVE_PATH = "user://native-lab-progress.json"
const BACKUP_PATH = "user://native-lab-progress.backup.json"
const UPDATE_PATH = "user://native-lab-progress.before-update.json"
const FORMAT = "ua-fishing-godot-lab"
const VERSION: int = 1
const MAX_BYTES: int = 16777216

static func digest(bytes: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish().hex_encode()

# No object serialization or object deserialization. Domain validation belongs
# to the gameplay adapter; this layer verifies format, integrity and size.
static func encode(state: Dictionary) -> String:
	if state.is_empty():
		return ""
	var bytes: PackedByteArray = var_to_bytes(state)
	if bytes.is_empty() or bytes.size() > MAX_BYTES:
		return ""
	return JSON.stringify({"format": FORMAT, "version": VERSION, "sha256": digest(bytes), "payload": Marshalls.raw_to_base64(bytes)})

static func decode(raw: String) -> Dictionary:
	if raw.is_empty() or raw.length() > MAX_BYTES * 2:
		return {}
	var parser := JSON.new()
	if parser.parse(raw) != OK or not parser.data is Dictionary:
		return {}
	var envelope: Dictionary = parser.data
	if envelope.get("format") != FORMAT or envelope.get("version") != VERSION:
		return {}
	if not envelope.get("payload") is String or not envelope.get("sha256") is String:
		return {}
	var bytes: PackedByteArray = Marshalls.base64_to_raw(envelope["payload"])
	if bytes.is_empty() or bytes.size() > MAX_BYTES or digest(bytes) != envelope["sha256"]:
		return {}
	var value: Variant = bytes_to_var(bytes)
	if not value is Dictionary or value.is_empty():
		return {}
	return value

static func read_raw(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	if file.get_length() > MAX_BYTES * 2:
		file.close()
		return ""
	var raw: String = file.get_as_text()
	file.close()
	return raw

static func write_verified(path: String, raw: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(raw)
	file.flush()
	var error: Error = file.get_error()
	file.close()
	return error == OK and read_raw(path) == raw and not decode(raw).is_empty()

static func replace_file(source: String, destination: String) -> bool:
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(source), ProjectSettings.globalize_path(destination)) == OK

static func future_version(raw: String) -> bool:
	var parser := JSON.new()
	if parser.parse(raw) != OK or not parser.data is Dictionary:
		return false
	var envelope: Dictionary = parser.data
	var version: Variant = envelope.get("version")
	return envelope.get("format") == FORMAT and (version is int or version is float) and float(version) > VERSION

static func save(state: Dictionary) -> bool:
	var raw: String = encode(state)
	if raw.is_empty():
		return false
	var previous: String = read_raw(SAVE_PATH)
	var backup: String = read_raw(BACKUP_PATH)
	# Do not overwrite a newer version if an older executable was launched.
	if future_version(previous) or future_version(backup):
		return false
	if previous == raw and not decode(previous).is_empty():
		return true
	var tmp: String = SAVE_PATH + ".tmp"
	if not write_verified(tmp, raw):
		return false
	if not decode(previous).is_empty():
		var backup_tmp: String = BACKUP_PATH + ".tmp"
		if not write_verified(backup_tmp, previous) or not replace_file(backup_tmp, BACKUP_PATH):
			return false
	# A damaged primary must never overwrite a known-good backup.
	return replace_file(tmp, SAVE_PATH)

# Independent of the rolling backup. Never promote a corrupt primary or
# replace a snapshot written by a newer APK. Only invoked at update boundaries.
static func checkpoint() -> bool:
	var raw: String = read_raw(SAVE_PATH)
	var existing: String = read_raw(UPDATE_PATH)
	if decode(raw).is_empty() or future_version(existing) or future_version(read_raw(BACKUP_PATH)):
		return false
	if raw == existing:
		return true
	var tmp: String = UPDATE_PATH + ".tmp"
	return write_verified(tmp,raw) and replace_file(tmp,UPDATE_PATH) and read_raw(UPDATE_PATH) == raw

static func load() -> Dictionary:
	var primary: String = read_raw(SAVE_PATH)
	var backup: String = read_raw(BACKUP_PATH)
	if future_version(primary) or future_version(backup):
		return {"status": "newer_version", "state": {}}
	var state: Dictionary = decode(primary)
	if not state.is_empty():
		return {"status": "primary", "state": state}
	# Ordinary autosaves after the update take precedence over this snapshot.
	var snapshot: String = read_raw(UPDATE_PATH)
	if future_version(snapshot):
		return {"status": "newer_version", "state": {}}
	state = decode(backup)
	if not snapshot.is_empty() and (state.is_empty() or FileAccess.get_modified_time(UPDATE_PATH) > FileAccess.get_modified_time(BACKUP_PATH)):
		var recovered: Dictionary = decode(snapshot)
		if not recovered.is_empty():
			return {"status": "checkpoint", "state": recovered}
	if not state.is_empty():
		return {"status": "backup", "state": state}
	return {"status": "damaged" if FileAccess.file_exists(SAVE_PATH) or FileAccess.file_exists(BACKUP_PATH) or FileAccess.file_exists(UPDATE_PATH) else "missing", "state": {}}
