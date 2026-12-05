extends RefCounted
# Runtime consumer of versioned, signed visual resources only.
# Provision a separate content public key in the signed APK before enabling.
# Empty by design until the publisher is configured; never fetch a trust key.
const PINNED_PUBLIC_KEY: String = ""
const Pack = preload("res://lab_content_pack.gd")
const Boot = preload("res://lab_content_boot.gd")
const MAX_VISUAL_BYTES: int = 2048
var boot: Boot
var revision: int = 0
var visual: Dictionary = {}

static func pinned_key() -> CryptoKey:
	if PINNED_PUBLIC_KEY.is_empty():
		return null
	var key := CryptoKey.new()
	if key.load_from_string(PINNED_PUBLIC_KEY,true) != OK:
		return null
	return key

static func validate_visual(d: Variant) -> Dictionary:
	if not d is Dictionary or d.size() != 2 or d.get("schema") != 1:
		return {}
	var speed: Variant = d.get("flow_speed")
	if not (speed is int or speed is float) or not is_finite(float(speed)) or float(speed) < 0.1 or float(speed) > 2.0:
		return {}
	return {"flow_speed":float(speed)}

static func read_visual(prefix: String) -> Dictionary:
	var file := FileAccess.open(prefix+"ros-visual.json",FileAccess.READ)
	if file == null:
		return {}
	if file.get_length() > MAX_VISUAL_BYTES:
		file.close()
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	return validate_visual(parsed)

func prepare(base: int, key: CryptoKey) -> Dictionary:
	revision = 0
	visual.clear()
	boot = null
	if key == null or base <= 0:
		return {}
	boot = Boot.new(base,key)
	if not boot.ready:
		return {}
	# At most candidate, active and previous. Never mount over APK resources.
	for attempt in range(3):
		var selected: int = boot.begin_boot()
		if selected == 0:
			return {}
		var descriptor: Dictionary = Pack.inspect_staged(base,selected,key,0)
		if not descriptor.is_empty():
			var path: String = Pack.revision_directory(base,selected).path_join("content.pck")
			if ProjectSettings.load_resource_pack(path,false):
				var config: Dictionary = read_visual(str(descriptor["prefix"]))
				if not config.is_empty():
					revision = selected
					visual = config
					return visual.duplicate()
		if not boot.reject_boot(selected):
			return {}
	return {}

# Called by the main scene only after the selected content was applied and
# startup finished. Confirming the already active revision is a no-op.
func confirm_ready() -> bool:
	if boot == null or revision <= 0 or visual.is_empty():
		return false
	if int(boot.state["active"]) == revision and not boot.state["trial"]:
		return true
	return boot.confirm_boot(revision)
