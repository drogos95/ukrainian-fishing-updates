extends SceneTree
const Metrics = preload("res://ros_performance.gd")
var status := 0
var calls := 0
var failed := false

func probe() -> int:
	calls += 1
	return status

func check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error(message)

func poll(meter: Metrics, level: int) -> bool:
	status = level
	var before := calls
	var changed := false
	for i in range(8*60):
		changed = meter.sample(1.0/60.0) or changed
	check(calls==before+1,"Thermal system queried once per eight active seconds")
	return changed

func _initialize() -> void:
	var meter := Metrics.new(probe)
	check(meter.summary().contains("н/д") and meter.minimum_tier==0,"Unavailable sensor is explicit")
	for delta: float in [0.0,-1.0,NAN,INF,2.5]:
		meter.sample(delta)
	check(calls==0 and meter.fps==0.0,"Invalid and paused frames are skipped")
	for i in range(90):
		meter.sample(0.01)
	for i in range(10):
		meter.sample(0.11)
	check(is_equal_approx(meter.fps,50.0) and is_equal_approx(meter.p95_ms,110.0),"Mixed frame mean rate and nearest-rank p95")
	check(meter.memory_bytes>=0 and meter.summary().contains("50.0 FPS") and calls==1,"Initial report")
	meter.sample(0.18)
	meter.reset_window()
	for i in range(120):
		meter.sample(1.0/60.0)
	check(is_equal_approx(meter.fps,60.0) and absf(meter.p95_ms-16.66667)<0.001,"Resumed frame window")
	check(poll(meter,1) and meter.minimum_tier==1,"Light throttling")
	check(poll(meter,2) and meter.minimum_tier==2,"Moderate throttling")
	check(poll(meter,6) and meter.minimum_tier==3 and meter.thermal_status==6,"Maximum pressure caps automatic quality")
	check(not poll(meter,0) and not poll(meter,2),"Brief cooling cannot restore detail")
	check(not poll(meter,-1) and meter.thermal_status==-1 and meter.minimum_tier==3,"Sensor failure interrupts cooldown")
	for target in [2,1,0]:
		check(not poll(meter,0) and not poll(meter,0),"Hold for two reads")
		check(poll(meter,0) and meter.minimum_tier==target,"Release one tier on the third consecutive cooler reading")
	check(not poll(meter,77) and meter.summary().contains("нагрів н/д"),"Reject unknown sensor values")
	if not failed:
		print("ROS_PERFORMANCE_PASS ",meter.summary())
	quit(1 if failed else 0)
