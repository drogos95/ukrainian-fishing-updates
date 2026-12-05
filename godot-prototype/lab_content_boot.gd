extends RefCounted
# Boot selection journal. No save-game changes and no live replacement of resources.
# The future bootstrap must mount the selected revision and confirm only after health checks.
const Pack = preload("res://lab_content_pack.gd")
const MAX_REV: int = 2100000000
var base_code: int
var trusted_key: CryptoKey
var state: Dictionary = {}
var ready: bool = false

func _init(base: int, key: CryptoKey) -> void:
	base_code = base
	trusted_key = key
	if base <= 0 or base > MAX_REV or key == null:
		return
	var path: String = journal_path()
	if not FileAccess.file_exists(path):
		state = {"schema":1,"base":base,"active":0,"previous":0,"candidate":0,"trial":false,"highest":0}
		ready = true
		return
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null or file.get_length() > 4096:
		return
	var decoded: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if valid_state(decoded,base):
		state = decoded
		ready = true

func journal_path() -> String:
	return Pack.STAGING_ROOT.path_join("boot-b%d.json" % base_code)

static func valid_state(d: Variant, base: int) -> bool:
	if not d is Dictionary or d.get("schema") != 1 or d.get("base") != base or not d.get("trial") is bool:
		return false
	for name in ["active","previous","candidate","highest"]:
		var n: Variant = d.get(name)
		if not (n is int or n is float) or not is_finite(float(n)) or n < 0 or n > MAX_REV or float(n) != floorf(float(n)):
			return false
	if d["active"] > d["highest"] or d["previous"] > d["active"] or d["candidate"] > d["highest"]:
		return false
	if d["candidate"] != 0 and (d["candidate"] <= d["active"] or d["candidate"] != d["highest"]):
		return false
	return not d["trial"] or d["candidate"] != 0

func persist(next: Dictionary) -> bool:
	if not ready or not valid_state(next,base_code):
		return false
	if DirAccess.make_dir_recursive_absolute(Pack.STAGING_ROOT) != OK:
		return false
	var path: String = journal_path()
	var temporary: String = path + ".pending"
	if not Pack.write_bytes(temporary,JSON.stringify(next).to_utf8_buffer()):
		return false
	if DirAccess.rename_absolute(temporary,path) != OK:
		DirAccess.remove_absolute(temporary)
		return false
	state = next
	return true

func available(revision: int) -> bool:
	return revision == 0 or not Pack.inspect_staged(base_code,revision,trusted_key,0).is_empty()

func offer(revision: int) -> bool:
	if not ready or state["candidate"] != 0 or revision <= int(state["highest"]) or not available(revision):
		return false
	var next: Dictionary = state.duplicate()
	next["candidate"] = revision
	next["highest"] = revision
	return persist(next)

# Called once on cold start. Mark trial on disk BEFORE handing out its revision.
# A second start without confirmation means the previous attempt failed.
func begin_boot() -> int:
	if not ready:
		return 0
	var next: Dictionary = state.duplicate()
	var candidate: int = int(next["candidate"])
	if candidate > 0 and not next["trial"] and available(candidate):
		next["trial"] = true
		return candidate if persist(next) else 0
	if candidate > 0:
		next["candidate"] = 0
		next["trial"] = false
	if not available(int(next["active"])):
		next["active"] = int(next["previous"]) if available(int(next["previous"])) else 0
		next["previous"] = 0
	if next != state and not persist(next):
		return 0
	return int(state["active"])

func confirm_boot(revision: int) -> bool:
	if not ready or revision <= 0 or not state["trial"] or int(state["candidate"]) != revision or not available(revision):
		return false
	var next: Dictionary = state.duplicate()
	next["previous"] = next["active"]
	next["active"] = revision
	next["candidate"] = 0
	next["trial"] = false
	return persist(next)

# Reject a signed revision whose actual payload cannot be used.
func reject_boot(revision: int) -> bool:
	if not ready or revision <= 0:
		return false
	var next: Dictionary = state.duplicate()
	if int(next["candidate"]) == revision:
		next["candidate"] = 0
		next["trial"] = false
	elif int(next["active"]) == revision:
		next["active"] = int(next["previous"]) if available(int(next["previous"])) else 0
		next["previous"] = 0
	else:
		return false
	return persist(next)

func highest_seen() -> int:
	return int(state["highest"]) if ready else MAX_REV
