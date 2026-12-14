extends RefCounted
# Boot selection journal. No save-game changes and no live replacement of resources.
# Schema 1 journals without a scene marker remain confirmed.
enum Scene { VERIFIED, WAITING, DRAWING }
const HEALTH_LOG: String = "user://lab-content-cache/health.log"
var recovery_message: String = ""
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

func record(revision: int, event: String) -> void:
	# Bounded, independent of the save and boot transactions. No per-frame writes.
	if DirAccess.make_dir_recursive_absolute(Pack.STAGING_ROOT) != OK:
		return
	var lines := PackedStringArray()
	var file := FileAccess.open(HEALTH_LOG,FileAccess.READ)
	if file != null:
		if file.get_length() <= 16384:
			lines = file.get_as_text().split("\n",false)
		file.close()
	lines.append("%sZ b%d r%d Godot %s %s" % [Time.get_datetime_string_from_system(true),base_code,revision,Pack.engine_version(),event.left(160)])
	Pack.write_bytes(HEALTH_LOG,("\n".join(lines.slice(maxi(0,lines.size()-32)))+"\n").to_utf8_buffer())

static func valid_state(d: Variant, base: int) -> bool:
	if not d is Dictionary or d.get("schema") != 1 or d.get("base") != base or not d.get("trial") is bool:
		return false
	for name in ["active","previous","candidate","highest"]:
		var n: Variant = d.get(name)
		if not (n is int or n is float) or not is_finite(float(n)) or n < 0 or n > MAX_REV or float(n) != floorf(float(n)):
			return false
	var scene: Variant = d.get("scene",Scene.VERIFIED)
	if not (scene is int or scene is float) or not is_finite(float(scene)) or scene < 0 or scene > Scene.DRAWING or float(scene) != floorf(float(scene)):
		return false
	if scene != Scene.VERIFIED and (d["active"] == 0 or d["previous"] == d["active"]):
		return false
	if scene == Scene.DRAWING and d["trial"]:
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

func scene_phase() -> int:
	return int(state.get("scene",Scene.VERIFIED))

func transition_scene(revision: int, target: int) -> bool:
	if not ready or revision <= 0 or int(state["active"]) != revision or state["trial"]:
		return false
	var entering: bool = scene_phase() == Scene.WAITING and target == Scene.DRAWING
	var leaving: bool = scene_phase() == Scene.DRAWING and target in [Scene.VERIFIED,Scene.WAITING]
	if not entering and not leaving:
		return false
	var next: Dictionary = state.duplicate()
	next["scene"] = target
	if not persist(next):
		record(revision,"scene journal write failed")
		return false
	record(revision,["3D verified","3D suspended","first 3D draw started"][target])
	return true

func fallback(next: Dictionary, reason: String) -> void:
	var failed: int = int(next["active"])
	next["active"] = int(next["previous"]) if available(int(next["previous"])) else 0
	next["previous"] = 0
	next["scene"] = Scene.VERIFIED
	recovery_message = "Відкат r%d. " % failed
	record(failed,reason+" -> r%d" % int(next["active"]))

# Called once on cold start. Mark trial on disk BEFORE handing out its revision.
# A second start without confirmation means the previous attempt failed.
func begin_boot() -> int:
	if not ready:
		return 0
	var next: Dictionary = state.duplicate()
	if scene_phase() == Scene.DRAWING:
		fallback(next,"interrupted first 3D draw")
	var candidate: int = int(next["candidate"])
	if candidate > 0 and not next["trial"] and available(candidate):
		next["trial"] = true
		if not persist(next):
			record(candidate,"trial journal write failed")
			return 0
		record(candidate,"cold trial started")
		return candidate
	if candidate > 0:
		record(candidate,"interrupted startup" if next["trial"] else "candidate integrity failed")
		recovery_message = "Скасовано r%d. " % candidate
		next["candidate"] = 0
		next["trial"] = false
	if not available(int(next["active"])):
		fallback(next,"active integrity failed")
	if next != state and not persist(next):
		return 0
	return int(state["active"])

func confirm_boot(revision: int, guard_scene: bool = false) -> bool:
	if not ready or revision <= 0 or not state["trial"] or int(state["candidate"]) != revision or not available(revision):
		return false
	var next: Dictionary = state.duplicate()
	# Multiple menu-only upgrades must retain the last 3D-tested revision.
	if scene_phase() == Scene.VERIFIED:
		next["previous"] = next["active"]
	next["scene"] = Scene.WAITING if guard_scene else Scene.VERIFIED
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
		record(revision,"candidate payload rejected")
		recovery_message = "Відхилено r%d. " % revision
		next["candidate"] = 0
		next["trial"] = false
	elif int(next["active"]) == revision:
		fallback(next,"active payload rejected")
	else:
		return false
	return persist(next)

func highest_seen() -> int:
	return int(state["highest"]) if ready else MAX_REV
