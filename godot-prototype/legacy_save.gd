extends RefCounted
## Lossless archive of the HTML game's exported JSON. No legacy data is modified.
const ROOT = "user://legacy_saves"
const MAX_BYTES = 128 * 1024 * 1024
const GEAR_COUNTS = {"rod": 6, "reel": 6, "line": 6, "hook": 6, "float": 7}

static func fail(reason: String) -> Dictionary:
	return {"ok": false, "error": reason}

static func number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

static func index_in(value: Variant, count: int) -> bool:
	return number(value) and float(value) == floor(float(value)) and value >= 0 and value < count

static func parse(raw: PackedByteArray) -> Dictionary:
	if raw.is_empty() or raw.size() > MAX_BYTES:
		return fail("Порожній або завеликий файл.")
	var parser := JSON.new()
	if parser.parse(raw.get_string_from_utf8().trim_prefix("\ufeff")) != OK:
		return fail("Некоректний JSON.")
	if not parser.data is Dictionary:
		return fail("Це не файл прогресу риболовлі.")
	var d: Dictionary = parser.data
	if not number(d.get("money")) or d.money < 0 or not index_in(d.get("loc"), 20):
		return fail("Некоректні гроші або локація.")
	for key in ["items", "wear", "owned", "bait", "records"]:
		if not d.get(key) is Dictionary:
			return fail("Відсутнє поле: " + key)
	for key in ["bag", "permits"]:
		if not d.get(key) is Array:
			return fail("Відсутнє поле: " + key)
	for key in GEAR_COUNTS:
		var count: int = GEAR_COUNTS[key]
		if not index_in(d.items.get(key), count) or not number(d.wear.get(key)) or not d.owned.get(key) is Array:
			return fail("Несумісне спорядження: " + key)
		for item in d.owned[key]:
			if not index_in(item, count):
				return fail("Несумісне спорядження: " + key)
	for fish in d.bag:
		if not fish is Dictionary:
			return fail("Некоректний улов.")
		if not index_in(fish.get("id"), 2147483647) or not number(fish.get("w")) or fish.w <= 0:
			return fail("Некоректний улов.")
	if d.has("xp") and d.xp != null and (not number(d.xp) or d.xp < 0):
		return fail("Некоректний досвід.")
	return {"ok": true, "data": d, "sha256": digest(raw)}

static func digest(raw: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(raw)
	return ctx.finish().hex_encode()

static func read_bytes(path: String) -> PackedByteArray:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		return PackedByteArray()
	return file.get_buffer(file.get_length())

static func preview(path: String) -> Dictionary:
	return parse(read_bytes(path))

static func archive(path: String, expected_hash: String, root: String = ROOT) -> Dictionary:
	var raw := read_bytes(path)
	var result := parse(raw)
	if not result.ok:
		return result
	if result.sha256 != expected_hash:
		return fail("Файл змінився після перевірки. Обери його повторно.")
	var absolute := ProjectSettings.globalize_path(root)
	if DirAccess.make_dir_recursive_absolute(absolute) != OK:
		return fail("Не вдалося створити сховище.")
	# Content-addressed snapshots; repeated imports are idempotent. Never overwrite.
	var target := root.path_join(result.sha256 + ".json")
	if FileAccess.file_exists(target):
		if read_bytes(target) != raw:
			return fail("Існуюча копія пошкоджена. Її не замінено.")
		result["path"] = target
		return result
	var temp := target + "." + str(Time.get_ticks_usec()) + ".tmp"
	var out := FileAccess.open(temp, FileAccess.WRITE)
	if out == null:
		return fail("Не вдалося записати резервну копію.")
	out.store_buffer(raw)
	out.flush()
	var error := out.get_error()
	out.close()
	if error != OK or read_bytes(temp) != raw:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
		return fail("Помилка перевірки резервної копії.")
	if FileAccess.file_exists(target):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
		return fail("Копія вже існує. Повтори імпорт.")
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(target)) != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
		return fail("Не вдалося завершити запис.")
	result["path"] = target
	return result

static func summary(data: Dictionary) -> String:
	var xp_text := str(data.xp) if data.get("xp") != null else "потребує конвертації"
	return "Гроші: %s | XP: %s | Риб у садку: %d | Локація ID: %d" % [str(data.money), xp_text, data.bag.size(), int(data.loc)]
