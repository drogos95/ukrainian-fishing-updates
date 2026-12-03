extends RefCounted
## Active prototype progress is replaced only after a verified archive and disk save.
const Legacy = preload("res://legacy_save.gd")
const Bridge = preload("res://save_bridge.gd")
var active = Bridge.new()

func restore() -> bool:
	var candidate = Bridge.new()
	if not candidate.load_progress():
		return false
	active = candidate
	return true

func snapshot() -> Dictionary:
	return active.progress.duplicate(true)

func activate(path: String, expected_hash: String) -> Dictionary:
	var archived := Legacy.archive(path, expected_hash)
	if not archived.ok:
		return archived
	var raw := Legacy.read_bytes(archived.path)
	if raw.is_empty() or Legacy.digest(raw) != expected_hash:
		return Legacy.fail("Не вдалося перевірити архів прогресу.")
	var candidate = Bridge.new()
	if not candidate.import_json(raw.get_string_from_utf8()):
		return Legacy.fail("Архів збережено, але дані поки несумісні з активним станом.")
	if not candidate.save_progress():
		return Legacy.fail("Архів збережено, але активний прогрес не записано.")
	active = candidate
	return {"ok": true, "data": snapshot(), "path": archived.path, "sha256": expected_hash}
