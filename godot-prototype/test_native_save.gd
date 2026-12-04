extends SceneTree
const Store = preload("res://native_save.gd")

func _initialize() -> void:
	assert(Store.load()["status"] == "missing", "Isolated test directory")
	var owned: Array[int] = [0, 2]
	var first: Dictionary = {"money": 12345, "records": {9: {"max_grams": 2500}}, "owned": owned}
	var second: Dictionary = first.duplicate(true)
	second["money"] = 45678
	assert(Store.decode(Store.encode(first)) == first, "Round trip")
	assert(Store.decode(Store.encode(first))["records"].has(9), "Integer keys retained")
	assert(Store.decode(Store.encode(first))["owned"].is_typed(), "Typed arrays retained")
	assert(Store.decode("{broken").is_empty() and Store.decode("").is_empty(), "Malformed envelope")
	var envelope: Dictionary = JSON.parse_string(Store.encode(first))
	envelope["sha256"] = "incorrect"
	assert(Store.decode(JSON.stringify(envelope)).is_empty(), "Checksum mismatch")
	assert(Store.save(first), "Initial save")
	assert(Store.load()["state"] == first, "Initial load")
	assert(Store.save(second), "Second save")
	assert(Store.load()["state"] == second, "Latest state")
	assert(Store.decode(Store.read_raw(Store.BACKUP_PATH)) == first, "Previous version backup")
	assert(not Store.save({}), "Reject empty state")
	var file := FileAccess.open(Store.SAVE_PATH, FileAccess.WRITE)
	assert(file != null)
	file.store_string("{corrupt")
	file.close()
	var restored: Dictionary = Store.load()
	assert(restored["status"] == "backup" and restored["state"] == first, "Recover backup")
	assert(Store.save(second), "Repair primary")
	assert(Store.decode(Store.read_raw(Store.BACKUP_PATH)) == first, "Preserve valid backup")
	envelope = JSON.parse_string(Store.encode(second))
	envelope["version"] = 2
	file = FileAccess.open(Store.SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(envelope))
	file.close()
	assert(Store.load()["status"] == "newer_version", "Version gate")
	assert(not Store.save(first), "No downgrade overwrite")
	print("NATIVE_SAVE_PASS")
	quit()
