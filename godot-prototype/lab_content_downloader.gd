extends Node
# Download transport only. The production caller must pin its trusted key.
# Never mount a network response or change the existing APK updater.
const Pack = preload("res://lab_content_pack.gd")
const ROOT: String = "https://github.com/drogos95/ukrainian-fishing-updates/releases/download/godot-lab-channel/"
const PART: String = "user://lab-content-download.pck.part"
signal status_changed(message: String)
signal staged(revision: int)
signal failed(revision: int, reason: String)
enum Phase { IDLE, DESCRIPTOR, SIGNATURE, OFFER, PACK }
var phase: Phase = Phase.IDLE
var metadata_request: HTTPRequest
var pack_request: HTTPRequest
var trusted_key: CryptoKey
var base_code: int = 0
var installed_revision: int = 0
var raw: PackedByteArray
var signature: PackedByteArray
var descriptor: Dictionary = {}

func _ready() -> void:
	metadata_request = HTTPRequest.new()
	metadata_request.timeout = 20.0
	metadata_request.max_redirects = 5
	add_child(metadata_request)
	metadata_request.request_completed.connect(on_metadata)
	pack_request = HTTPRequest.new()
	pack_request.timeout = 900.0
	pack_request.max_redirects = 5
	pack_request.use_threads = true
	add_child(pack_request)
	pack_request.request_completed.connect(on_pack)

static func format_size(bytes: int) -> String:
	if bytes < 1000:
		return "%d Б" % maxi(0,bytes)
	if bytes < 1000000:
		return "%.2f КБ" % (float(bytes)/1000.0)
	return "%.2f МБ" % (float(bytes)/1000000.0)

static func descriptor_url(base: int) -> String:
	return ROOT + "content-b%d.json" % base

static func signature_url(base: int) -> String:
	return ROOT + "content-b%d.sig" % base

static func verified_pack_url(bytes: PackedByteArray, sig: PackedByteArray, key: CryptoKey, base: int, previous: int) -> String:
	var d: Dictionary = Pack.verify_descriptor(bytes,sig,key,base,previous)
	if d.is_empty():
		return ""
	# Never follow an arbitrary URL supplied by a descriptor.
	return ROOT + "content-b%d-r%d.pck" % [base,int(d["revision"])]

static func remove_part() -> void:
	if FileAccess.file_exists(PART):
		DirAccess.remove_absolute(PART)

func start(key: CryptoKey, base: int, previous: int) -> bool:
	if phase != Phase.IDLE or metadata_request == null or key == null or base <= 0 or previous < 0:
		return false
	trusted_key = key
	base_code = base
	installed_revision = previous
	raw = PackedByteArray()
	signature = PackedByteArray()
	descriptor.clear()
	remove_part()
	phase = Phase.DESCRIPTOR
	metadata_request.body_size_limit = Pack.MAX_DESCRIPTOR
	if metadata_request.request(descriptor_url(base),PackedStringArray(["Cache-Control: no-cache"])) != OK:
		fail("Не вдалося перевірити пакет.")
		return false
	status_changed.emit("Перевірка пакета ресурсів…")
	return true

func fail(message: String) -> void:
	failed.emit(int(descriptor.get("revision",0)),message)
	phase = Phase.IDLE
	remove_part()
	descriptor.clear()
	status_changed.emit(message)

func cancel() -> void:
	if phase == Phase.IDLE:
		return
	metadata_request.cancel_request()
	pack_request.cancel_request()
	fail("Завантаження скасовано. Гра не змінена.")

func on_metadata(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if phase != Phase.DESCRIPTOR and phase != Phase.SIGNATURE:
		return
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		fail("Пакет ресурсів недоступний.")
		return
	if phase == Phase.DESCRIPTOR:
		if body.is_empty() or body.size() > Pack.MAX_DESCRIPTOR:
			fail("Некоректний опис пакета.")
			return
		raw = body
		phase = Phase.SIGNATURE
		metadata_request.body_size_limit = 256
		if metadata_request.request(signature_url(base_code),PackedStringArray(["Cache-Control: no-cache","Accept-Encoding: identity"])) != OK:
			fail("Не вдалося отримати підпис.")
		return
	signature = body
	var url: String = verified_pack_url(raw,signature,trusted_key,base_code,installed_revision)
	if url.is_empty():
		fail("Підпис або версія пакета не пройшли перевірку.")
		return
	descriptor = Pack.verify_descriptor(raw,signature,trusted_key,base_code,installed_revision)
	phase = Phase.OFFER
	status_changed.emit("Ресурси r%d · %s" % [int(descriptor["revision"]),format_size(int(descriptor["size_bytes"]))])

func accept_offer() -> bool:
	if phase != Phase.OFFER or pack_request == null:
		return false
	var url: String = verified_pack_url(raw,signature,trusted_key,base_code,installed_revision)
	if url.is_empty():
		fail("Підпис пакета більше не дійсний.")
		return false
	phase = Phase.PACK
	pack_request.download_file = PART
	pack_request.body_size_limit = int(descriptor["size_bytes"])
	if pack_request.request(url,PackedStringArray(["Accept: application/octet-stream","Accept-Encoding: identity"])) != OK:
		fail("Не вдалося почати завантаження пакета.")
		return false
	status_changed.emit("Завантаження пакета ресурсів…")
	return true

func download_percent() -> float:
	if phase != Phase.PACK or descriptor.is_empty():
		return 0.0
	return clampf(float(pack_request.get_downloaded_bytes()) * 100.0 / float(descriptor["size_bytes"]),0.0,100.0)

static func finish_download(path: String, result: int, response_code: int, bytes: PackedByteArray, sig: PackedByteArray, key: CryptoKey, base: int, previous: int) -> bool:
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		return false
	var d: Dictionary = Pack.verify_descriptor(bytes,sig,key,base,previous)
	if d.is_empty():
		return false
	var revision: int = int(d["revision"])
	var directory: String = Pack.revision_directory(base,revision)
	if DirAccess.dir_exists_absolute(directory):
		# A stop between atomic staging and scheduling must be retryable.
		if Pack.authenticate_pack(path,bytes,sig,key,base,previous).is_empty():
			return false
		var existing: Dictionary = Pack.inspect_staged(base,revision,key,previous)
		if not existing.is_empty():
			return existing == d
		# Only an invalid orphan above the high-water mark can be discarded.
		Pack.clear_pending(directory)
	return Pack.stage_verified(path,bytes,sig,key,base,previous)

func on_pack(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if phase != Phase.PACK:
		return
	var revision: int = int(descriptor["revision"])
	if not finish_download(PART,result,response_code,raw,signature,trusted_key,base_code,installed_revision):
		fail("Пакет неповний або не пройшов перевірку.")
		return
	phase = Phase.IDLE
	remove_part()
	descriptor.clear()
	status_changed.emit("Пакет завантажено та перевірено.")
	staged.emit(revision)
