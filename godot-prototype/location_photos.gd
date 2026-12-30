extends RefCounted
# One selected water and up to two neighbours. Track requests by *path*,
# since the same card number can point to a new place during a fast swipe.
const MAX_PENDING := 2
var textures := {}
var _pending := {}
var _wanted := {}
var _failed := {}

func focus(paths: PackedStringArray, selected: int) -> void:
	_wanted.clear()
	_failed.clear()
	if not paths.is_empty():
		for offset in [0,1,-1]:
			_wanted[paths[posmod(selected+offset,paths.size())]] = true
	for path in textures.keys():
		if not _wanted.has(path):
			textures.erase(path)
	poll()

func busy() -> bool:
	return not _pending.is_empty()

func failed(path: String) -> bool:
	return _failed.has(path)

func _finish(path: String, image: Texture2D) -> void:
	if _wanted.has(path):
		if image:
			textures[path] = image
		else:
			_failed[path] = true

func poll() -> bool:
	var changed := false
	for path: String in _pending.keys():
		var status := ResourceLoader.load_threaded_get_status(path)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_pending.erase(path)
		# Always retire finished requests, even for hidden cards. Never
		# wait on an unfinished load from the render thread.
		var texture := ResourceLoader.load_threaded_get(path) as Texture2D if status==ResourceLoader.THREAD_LOAD_LOADED else null
		_finish(path,texture)
		changed = true
	for path: String in _wanted:
		if _pending.size()>=MAX_PENDING:
			break
		if textures.has(path) or _pending.has(path) or failed(path):
			continue
		if not ResourceLoader.exists(path):
			_failed[path] = true
		elif OS.has_feature("web") or ResourceLoader.has_cached(path):
			_finish(path,load(path) as Texture2D)
		elif ResourceLoader.load_threaded_request(path,"Texture2D")==OK:
			_pending[path] = true
		else:
			_failed[path] = true
		changed = true
	return changed
