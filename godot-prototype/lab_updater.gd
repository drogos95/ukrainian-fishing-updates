extends Node
signal checked(message: String, available: bool)
const ROOT: String = "https://github.com/drogos95/ukrainian-fishing-updates/releases/download/godot-lab-channel/"
const CERT: String = "93d236d993ac1cbc074b21d4fd48220bf2030615611182692c7506631a98d856"
const PACKAGE: String = "ua.penguingames.fishing.godotlab"
var current_code: int = 0
var current_name: String = "dev"
var latest: Dictionary = {}
var busy: bool = false
var request: HTTPRequest

func initialize() -> void:
	if FileAccess.file_exists("res://assets/lab-build.json"):
		var info: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/lab-build.json"))
		if info is Dictionary:
			current_code = int(info.get("version_code",0))
			current_name = str(info.get("version_name","dev"))
	request = HTTPRequest.new()
	request.timeout = 15.0
	request.body_size_limit = 16384
	request.max_redirects = 5
	add_child(request)
	request.request_completed.connect(on_response)

static func hex_string(value: Variant, length: int) -> bool:
	if not value is String or value.length() != length:
		return false
	for c in value:
		if not "0123456789abcdef".contains(c):
			return false
	return true

static func valid_manifest(d: Variant) -> bool:
	if not d is Dictionary:
		return false
	if d.get("schema") != 1 or d.get("channel") != "godot-lab" or d.get("package") != PACKAGE or d.get("certificate_sha256") != CERT:
		return false
	var n: Variant = d.get("version_code")
	if not (n is float or n is int) or not is_finite(float(n)) or n < 1 or n > 2100000000 or float(n) != floor(float(n)):
		return false
	var code: int = int(n)
	if d.get("version_name") != "0.1.%d-lab" % code or d.get("apk_url") != ROOT + "fishing-godot-lab-%d.apk" % code:
		return false
	var bytes: Variant = d.get("size_bytes")
	if not (bytes is int or bytes is float) or not is_finite(float(bytes)) or bytes < 1024 or bytes > 1073741824 or float(bytes) != floor(float(bytes)):
		return false
	return hex_string(d.get("sha256"),64) and hex_string(d.get("commit"),40)

func check() -> void:
	if busy:
		return
	if current_code <= 0:
		checked.emit("Режим розробника: перевірку вимкнено.",false)
		return
	busy = true
	checked.emit("Перевіряємо оновлення…",not latest.is_empty())
	var err: Error = request.request(ROOT+"lab-update.json",PackedStringArray(["Accept: application/json","Cache-Control: no-cache"]))
	if err != OK:
		busy = false
		checked.emit("Не вдалося підключитися. Спробуй пізніше.",not latest.is_empty())

func on_response(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	busy = false
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		checked.emit("Канал оновлень тимчасово недоступний.",not latest.is_empty())
		return
	var data: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not valid_manifest(data):
		checked.emit("Невірні дані каналу оновлень.",not latest.is_empty())
		return
	if int(data["version_code"]) <= current_code:
		latest.clear()
		checked.emit("Встановлено актуальну версію.",false)
		return
	if not latest.is_empty() and int(data["version_code"]) < int(latest["version_code"]):
		checked.emit("Канал повернув старішу версію.",true)
		return
	latest = data
	checked.emit("Доступна %s · %.1f МБ" % [str(data["version_name"]),float(data["size_bytes"])/1000000.0],true)

func open_download() -> void:
	if not valid_manifest(latest) or int(latest["version_code"]) <= current_code:
		return
	# Browser downloads the versioned APK. Android verifies signing identity
	# during installation over the existing package. This is NOT a local hash check.
	var error: Error = OS.shell_open(str(latest["apk_url"]))
	if error != OK:
		checked.emit("Не вдалося відкрити браузер.",true)

func verify_model() -> bool:
	var sample: Dictionary = {"schema":1,"channel":"godot-lab","package":PACKAGE,"certificate_sha256":CERT,"version_code":92,"version_name":"0.1.92-lab","apk_url":ROOT+"fishing-godot-lab-92.apk","size_bytes":55000000,"sha256":"a".repeat(64),"commit":"b".repeat(40)}
	if not valid_manifest(sample):
		return false
	for pair in [["package","ua.other"],["certificate_sha256","c".repeat(64)],["apk_url","https://example.com/fishing-godot-lab-92.apk"],["version_code",91.5],["sha256","bad"],["channel","stable"],["size_bytes",-1]]:
		var bad: Dictionary = sample.duplicate()
		bad[pair[0]] = pair[1]
		if valid_manifest(bad):
			return false
	return true
