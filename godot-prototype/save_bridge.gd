extends RefCounted
# Retain the complete legacy object, including unknown future fields.
const SAVE_PATH = "user://legacy-progress.json"
const BACKUP_PATH = "user://legacy-progress.backup.json"
var progress: Dictionary = {}
var source_raw := ""
var source_snapshot := ""
func validate(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	for key in ["money","loc","items","wear","owned","bait","bag","records","permits"]:
		if not data.has(key):
			return false
	if not (data.money is float or data.money is int) or not is_finite(float(data.money)) or data.money < 0:
		return false
	if not (data.loc is float or data.loc is int) or data.loc != floor(data.loc) or data.loc < 0 or data.loc >= 20:
		return false
	for key in ["items","wear","owned","bait","records"]:
		if not data[key] is Dictionary:
			return false
	if not data.bag is Array or not data.permits is Array:
		return false
	for fish in data.bag:
		if not fish is Dictionary or not fish.has("id") or not fish.has("w"):
			return false
		if not (fish.id is float or fish.id is int) or fish.id != floor(fish.id) or fish.id < 0 or fish.id >= 103:
			return false
		if not (fish.w is float or fish.w is int) or not is_finite(float(fish.w)) or fish.w <= 0:
			return false
	return true
func import_json(raw: String) -> bool:
	var parser := JSON.new()
	if parser.parse(raw.trim_prefix("\ufeff")) != OK or not validate(parser.data):
		return false
	progress = parser.data.duplicate(true)
	source_raw = raw.trim_prefix("\ufeff")
	source_snapshot = JSON.stringify(progress, "", true, true)
	return true
func export_json() -> String:
	if not validate(progress):
		return ""
	var canonical := JSON.stringify(progress, "", true, true)
	# Unmodified legacy saves retain original number tokens, ordering and fields.
	return source_raw if canonical == source_snapshot else canonical
func save_progress() -> bool:
	var raw := export_json()
	if raw.is_empty():
		return false
	var tmp := SAVE_PATH + ".tmp"
	var f := FileAccess.open(tmp,FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(raw)
	f.flush()
	f.close()
	if FileAccess.get_file_as_string(tmp) != raw:
		return false
	if FileAccess.file_exists(SAVE_PATH):
		var old := FileAccess.get_file_as_string(SAVE_PATH)
		var parser := JSON.new()
		if parser.parse(old) != OK or not validate(parser.data):
			# Never replace a valid backup with a corrupt primary.
			return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),ProjectSettings.globalize_path(SAVE_PATH)) == OK
		var backup_tmp := BACKUP_PATH + ".tmp"
		var backup := FileAccess.open(backup_tmp,FileAccess.WRITE)
		if backup == null:
			return false
		backup.store_string(old)
		backup.flush()
		backup.close()
		if FileAccess.get_file_as_string(backup_tmp) != old:
			return false
		if DirAccess.rename_absolute(ProjectSettings.globalize_path(backup_tmp),ProjectSettings.globalize_path(BACKUP_PATH)) != OK:
			return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),ProjectSettings.globalize_path(SAVE_PATH)) == OK
func load_progress() -> bool:
	for path in [SAVE_PATH,BACKUP_PATH]:
		if FileAccess.file_exists(path) and import_json(FileAccess.get_file_as_string(path)):
			return true
	return false
