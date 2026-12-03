extends SceneTree
const Legacy = preload("res://legacy_save.gd")

func check(condition: bool, message: String):
	if not condition:
		push_error(message)
		quit(1)
		return false
	return true

func _initialize():
	var items := {"rod": 1, "reel": 0, "line": 0, "hook": 0, "float": 6}
	var owned := {"rod": [0, 1], "reel": [0], "line": [0], "hook": [0], "float": [0, 6]}
	var wear := {"rod": 57, "reel": 100, "line": 90, "hook": 80, "float": 91}
	var fixture := {"money": 45678, "xp": 9000, "loc": 3, "items": items, "owned": owned, "wear": wear,
		"bait": {"Хробак": 10}, "bag": [{"id": 0, "w": 1.25}], "records": {"0": 2.5}, "permits": [],
		"artifacts": {"unknown_future_field": [1, 2, 3]}, "photos": {"0": "data:image/png;base64,AA=="}, "pendingCatch": {"id": 0}}
	var raw := JSON.stringify(fixture).to_utf8_buffer()
	var root := "user://legacy_test_" + str(Time.get_ticks_usec())
	var source := root + "/source.json"
	if not check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(root)) == OK, "test directory"): return
	var file := FileAccess.open(source, FileAccess.WRITE)
	if not check(file != null, "fixture file"): return
	file.store_buffer(raw)
	file.close()
	var p := Legacy.preview(source)
	if not check(p.ok, "valid exported save"): return
	if not check(p.data.artifacts.unknown_future_field.size() == 3, "preserve unknown fields"): return
	if not check(not Legacy.parse("not json".to_utf8_buffer()).ok, "reject malformed JSON"): return
	if not check(not Legacy.parse(JSON.stringify({"money": 20}).to_utf8_buffer()).ok, "reject incomplete JSON"): return
	if not check(not Legacy.archive(source, "incorrect hash", root).ok, "reject changed source"): return
	var saved := Legacy.archive(source, p.sha256, root)
	if not check(saved.ok, "archive valid save"): return
	if not check(Legacy.read_bytes(saved.path) == raw, "byte-for-byte archive"): return
	var again := Legacy.archive(source, p.sha256, root)
	if not check(again.ok and again.path == saved.path, "idempotent import"): return
	if not check(Legacy.read_bytes(source) == raw, "source unmodified"): return
	fixture.money = 123
	var other := JSON.stringify(fixture).to_utf8_buffer()
	file = FileAccess.open(source, FileAccess.WRITE)
	file.store_buffer(other)
	file.close()
	var next := Legacy.preview(source)
	var next_saved := Legacy.archive(source, next.sha256, root)
	if not check(next_saved.ok and next_saved.path != saved.path, "separate backup"): return
	if not check(Legacy.read_bytes(saved.path) == raw, "previous backup intact"): return
	for path in [source, saved.path, next_saved.path]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(root))
	print("LEGACY_SAVE_TESTS_OK")
	quit(0)
