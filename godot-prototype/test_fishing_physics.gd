extends SceneTree
const Physics = preload("res://fishing_physics.gd")
var failures: int = 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	check(is_equal_approx(Physics.rod_displacement_m(10.0,2.0,2.0,100.0), 10.0*8.0/300.0), "Cantilever reference")
	check(is_equal_approx(Physics.line_stiffness_npm(1.0e9,0.001,10.0),78.5398163397), "Axial stiffness reference")
	check(is_equal_approx(Physics.buoyancy_n(1000.0,0.001),9.80665), "Archimedes reference")
	check(Physics.fluid_drag_n(Vector3(2,0,0),1000.0,1.0,0.01).is_equal_approx(Vector3(-20,0,0)), "Quadratic drag reference")
	var slack := Physics.new()
	check(slack.advance(0.1,4.9) and is_zero_approx(slack.tension_n), "Slack cannot push")
	var loaded := Physics.new()
	loaded.drag_n = 100.0
	check(loaded.advance(0.1,5.05) and loaded.tension_n > 0.0, "Extension generates tension")
	var guides: PackedFloat32Array = loaded.guide_offsets_m(PackedFloat32Array([0.0,0.5,1.0]))
	check(is_zero_approx(guides[0]) and guides[1] > 0.0 and guides[1] < guides[2] and is_equal_approx(guides[2],loaded.tip_deflection_m), "Rod guide animation uses physical displacement")
	var clutch := Physics.new()
	clutch.drag_n = 1.0
	check(clutch.advance(0.2,5.4) and clutch.paid_out_m > 0.0 and clutch.tension_n < clutch.load_for_span_n(5.5), "Clutch pays line out")
	var snapped := Physics.new()
	snapped.drag_n = 100.0
	snapped.line_break_n = 1.0
	check(snapped.advance(0.1,5.5) and snapped.broken and is_zero_approx(snapped.tension_n), "Break threshold releases load")
	check(snapped.advance(0.1,5.0) and snapped.broken, "Broken line stays broken")
	var slow := Physics.new()
	var fast := Physics.new()
	slow.reel_speed_mps = 0.03
	fast.reel_speed_mps = 0.03
	for i in range(30):
		slow.advance(1.0/30.0,5.03)
	for i in range(120):
		fast.advance(1.0/120.0,5.03)
	check(slow.ticks == 120 and fast.ticks == 120 and is_equal_approx(slow.tension_n,fast.tension_n) and is_equal_approx(slow.line_length_m,fast.line_length_m), "Fixed step independent of render FPS")
	check(is_equal_approx(slow.wound_m,fast.wound_m) and is_equal_approx(slow.wound_m,0.03),"Measured winding is FPS independent")
	var axial := Physics.new()
	axial.transverse_factor = 0.0
	axial.drag_n = 100.0
	check(axial.advance(0.1,5.05) and axial.tension_n > 0.0 and is_zero_approx(axial.tip_deflection_m),"Axial load does not bend rod")
	var previous: int = slow.ticks
	check(slow.advance(1.5,5.0) and slow.ticks == previous, "Resume does not fast-forward physics")
	check(not slow.advance(-0.1,5.0), "Invalid time rejected")
	slow.line_diameter_m = 0.0
	check(not slow.advance(0.1,5.0), "Invalid tackle rejected")
	if failures == 0:
		print("FISHING_PHYSICS_FOUNDATION_PASS")
	quit(0 if failures == 0 else 1)
