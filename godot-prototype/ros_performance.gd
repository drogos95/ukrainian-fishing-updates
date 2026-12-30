extends RefCounted
# Session-only telemetry. The scene passes foreground render deltas. This
# never modifies a profile, selects a preset or changes the simulation clock.
const WINDOW_S := 2.0
const POLL_S := 8.0
const COOL_READS := 3
const MAX_FRAMES := 1024
const HEAT := ["норма","легкий","помірний","сильний","критичний","аварійний","вимкнення"]
var fps := 0.0
var p95_ms := 0.0
var memory_bytes := 0
var thermal_status := -1
var minimum_tier := 0
var _times := PackedFloat32Array()
var _elapsed := 0.0
var _frames := 0
var _poll_in := 0.0
var _cool := 0
var _native_heap := false
var _probe: Callable
var _power: Variant
var _debug: Variant

func _init(probe: Callable = Callable()) -> void:
	_times.resize(MAX_FRAMES)
	_probe = probe
	if not _probe.is_valid() and OS.has_feature("android") and Engine.has_singleton("AndroidRuntime"):
		_probe = _android_status

func reset_window() -> void:
	_elapsed = 0.0
	_frames = 0

# Poll PowerManager only on Android 10+. Android reports a system stress
# level, not degrees Celsius. Debug.getNativeHeapAllocatedSize supplies
# native heap bytes even in release templates with static tracking disabled.
func _android_status() -> int:
	if _power==null:
		var version = JavaClassWrapper.wrap("android.os.Build$VERSION")
		if JavaClassWrapper.get_exception()!=null or version==null or int(version.SDK_INT)<29:
			_probe = Callable()
			return -1
		var runtime = Engine.get_singleton("AndroidRuntime")
		var context = runtime.getApplicationContext()
		if JavaClassWrapper.get_exception()!=null or context==null:
			return -1
		_power = context.getSystemService("power")
		if JavaClassWrapper.get_exception()!=null or _power==null:
			_power = null
			return -1
		_debug = JavaClassWrapper.wrap("android.os.Debug")
		if JavaClassWrapper.get_exception()!=null:
			_debug = null
	if _debug!=null:
		var size: Variant = _debug.getNativeHeapAllocatedSize()
		if JavaClassWrapper.get_exception()==null and size is int and size>0:
			memory_bytes = int(size)
			_native_heap = true
	var status: Variant = _power.getCurrentThermalStatus()
	if JavaClassWrapper.get_exception()!=null or not status is int:
		return -1
	return int(status)

func _thermal_read(status: int) -> void:
	if status<0 or status>=HEAT.size():
		# A failed read gives no evidence that the device has cooled.
		thermal_status = -1
		_cool = 0
		return
	thermal_status = status
	var floor_tier := mini(status,3)
	if floor_tier>=minimum_tier:
		minimum_tier = floor_tier
		_cool = 0
	else:
		_cool += 1
		if _cool>=COOL_READS:
			minimum_tier -= 1
			_cool = 0

# Mean FPS is count / elapsed time. The percentile is nearest rank in the
# same window. Sorting a bounded copy once per window keeps the hot path
# allocation-free and never lets a long session grow the history.
func sample(delta: float) -> bool:
	if not is_finite(delta) or delta<=0.0 or delta>0.25:
		reset_window()
		return false
	_times[_frames] = delta*1000.0
	_frames += 1
	_elapsed += delta
	if _elapsed+1.0e-9>=WINDOW_S or _frames>=MAX_FRAMES:
		fps = _frames/_elapsed
		var ordered := _times.slice(0,_frames)
		ordered.sort()
		p95_ms = ordered[ceili(_frames*0.95)-1]
		if not _native_heap:
			memory_bytes = maxi(0,int(Performance.get_monitor(Performance.MEMORY_STATIC)))
		reset_window()
	if not _probe.is_valid():
		return false
	_poll_in -= delta
	if _poll_in>1.0e-9:
		return false
	_poll_in = POLL_S
	var before := minimum_tier
	_thermal_read(int(_probe.call()))
	return before!=minimum_tier

func summary() -> String:
	var pace := "%.1f FPS · P95 %.1f мс" % [fps,p95_ms] if fps>0 else "Збір даних про кадри"
	var memory := "пам’ять н/д"
	if memory_bytes>0:
		memory = "%s %.1f МіБ" % ["нативна пам’ять" if _native_heap else "пам’ять Godot",float(memory_bytes)/1048576.0]
	var heat: String = HEAT[thermal_status] if thermal_status>=0 else "н/д"
	return "%s · %s · нагрів %s" % [pace,memory,heat]
