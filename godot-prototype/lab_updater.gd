extends Node
signal checked(message: String, available: bool)
signal download_status(message: String)
const ROOT: String = "https://github.com/drogos95/ukrainian-fishing-updates/releases/download/godot-lab-channel/"
const CERT: String = "93d236d993ac1cbc074b21d4fd48220bf2030615611182692c7506631a98d856"
const PACKAGE: String = "ua.penguingames.fishing.godotlab"
var current_code: int = 0
var current_name: String = "dev"
var latest: Dictionary = {}
var busy: bool = false
var request: HTTPRequest
var apk_request: HTTPRequest
var downloading: bool = false
var target: Dictionary = {}
var verified_code: int = 0
const PART: String = "user://lab-update.apk.part"
const APK: String = "user://lab-update.apk"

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
	apk_request = HTTPRequest.new()
	apk_request.timeout = 900.0
	apk_request.max_redirects = 5
	apk_request.use_threads = true
	add_child(apk_request)
	apk_request.request_completed.connect(on_apk_response)
	remove_file(PART)
	remove_file(APK)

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
	if busy or downloading:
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

static func remove_file(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)

func has_verified_apk() -> bool:
	return verified_code > current_code and not latest.is_empty() and verified_code == int(latest["version_code"]) and FileAccess.file_exists(APK)

func download_percent() -> float:
	if not downloading or target.is_empty():
		return 0.0
	return clampf(100.0*float(apk_request.get_downloaded_bytes())/float(target["size_bytes"]),0.0,100.0)

func start_download() -> void:
	if busy or downloading or not valid_manifest(latest) or int(latest["version_code"]) <= current_code:
		return
	target = latest.duplicate(true)
	verified_code = 0
	remove_file(PART)
	remove_file(APK)
	apk_request.download_file = PART
	apk_request.body_size_limit = int(target["size_bytes"])
	downloading = true
	var error: Error = apk_request.request(str(target["apk_url"]),PackedStringArray(["Accept: application/octet-stream","Accept-Encoding: identity"]))
	if error != OK:
		downloading = false
		remove_file(PART)
		download_status.emit("Не вдалося почати завантаження.")
	else:
		download_status.emit("Завантаження оновлення…")

func cancel_download() -> void:
	if not downloading:
		return
	apk_request.cancel_request()
	downloading = false
	remove_file(PART)
	download_status.emit("Завантаження скасовано. Гра не змінена.")

static func verify_file(path: String, expected: Dictionary) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null:
		return false
	var size: int = file.get_length()
	file.close()
	return size == int(expected["size_bytes"]) and FileAccess.get_sha256(path) == str(expected["sha256"])

func on_apk_response(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if not downloading:
		return
	downloading = false
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200 or not verify_file(PART,target):
		remove_file(PART)
		download_status.emit("Файл неповний або не пройшов SHA-256. Спробуй ще раз.")
		return
	if DirAccess.rename_absolute(PART,APK) != OK:
		remove_file(PART)
		download_status.emit("Не вдалося зберегти оновлення.")
		return
	verified_code = int(target["version_code"])
	download_status.emit("Завантажено й перевірено. Натисни «Встановити оновлення».")

func install_verified() -> void:
	if not has_verified_apk() or not verify_file(APK,target):
		verified_code = 0
		remove_file(APK)
		download_status.emit("Файл не відповідає контрольній сумі.")
		return
	if not OS.has_feature("android"):
		download_status.emit("Встановлення доступне на Android.")
		return
	# Use the built-in Android runtime and the template's FileProvider.
	# Never bypass the Android confirmation or its unknown-source permission.
	var runtime = Engine.get_singleton("AndroidRuntime")
	if runtime == null:
		download_status.emit("AndroidRuntime недоступний. Встанови APK вручну.")
		return
	var activity = runtime.getActivity()
	if activity == null:
		download_status.emit("Android не готовий до встановлення. Спробуй ще раз.")
		return
	var intent_class = JavaClassWrapper.wrap("android.content.Intent")
	var uri_class = JavaClassWrapper.wrap("android.net.Uri")
	var sdk = JavaClassWrapper.wrap("android.os.Build$VERSION")
	if int(sdk.SDK_INT) >= 26 and not activity.getPackageManager().canRequestPackageInstalls():
		var settings = intent_class.Intent()
		settings.setAction("android.settings.MANAGE_UNKNOWN_APP_SOURCES")
		settings.setData(uri_class.parse("package:" + PACKAGE))
		activity.startActivity(settings)
		if JavaClassWrapper.get_exception() != null:
			download_status.emit("В Android дозволь встановлення невідомих програм для Риболовля LAB.")
		else:
			download_status.emit("Дозволь встановлення для Риболовля LAB, повернись і натисни кнопку ще раз.")
		return
	var file_class = JavaClassWrapper.wrap("java.io.File")
	var provider = JavaClassWrapper.wrap("androidx.core.content.FileProvider")
	var apk_file = file_class.File(ProjectSettings.globalize_path(APK))
	var uri = provider.getUriForFile(activity, PACKAGE + ".fileprovider", apk_file)
	if uri == null or JavaClassWrapper.get_exception() != null:
		download_status.emit("Не вдалося передати APK системному установнику.")
		return
	var intent = intent_class.Intent()
	intent.setAction("android.intent.action.VIEW")
	intent.setDataAndType(uri, "application/vnd.android.package-archive")
	intent.addFlags(1) # FLAG_GRANT_READ_URI_PERMISSION
	activity.startActivity(intent)
	if JavaClassWrapper.get_exception() != null:
		download_status.emit("Android відхилив запуск установника. Перевір дозвіл або встанови APK вручну.")
		return
	download_status.emit("Запит на встановлення передано Android. Підтвердь у системному вікні.")

func verify_model() -> bool:
	var sample: Dictionary = {"schema":1,"channel":"godot-lab","package":PACKAGE,"certificate_sha256":CERT,"version_code":92,"version_name":"0.1.92-lab","apk_url":ROOT+"fishing-godot-lab-92.apk","size_bytes":55000000,"sha256":"a".repeat(64),"commit":"b".repeat(40)}
	if not valid_manifest(sample):
		return false
	for pair in [["package","ua.other"],["certificate_sha256","c".repeat(64)],["apk_url","https://example.com/fishing-godot-lab-92.apk"],["version_code",91.5],["sha256","bad"],["channel","stable"],["size_bytes",-1]]:
		var bad: Dictionary = sample.duplicate()
		bad[pair[0]] = pair[1]
		if valid_manifest(bad):
			return false
	var path: String = "user://lab-update-test.bin"
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file == null:
		return false
	file.store_string("test")
	file.close()
	var good: Dictionary = {"size_bytes":4,"sha256":"test".sha256_text()}
	var ok: bool = verify_file(path,good)
	good["size_bytes"] = 5
	ok = ok and not verify_file(path,good)
	good["size_bytes"] = 4
	good["sha256"] = "0".repeat(64)
	ok = ok and not verify_file(path,good)
	remove_file(path)
	return ok
