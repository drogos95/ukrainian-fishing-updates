extends SceneTree
const Rig = preload("res://world_fishing_rig.gd")
const Native = preload("res://native_rig_3d.gd")
var failed: bool = false

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var source := Native.new()
	root.add_child(source)
	if not source.initialize():
		push_error("Native tackle assets unavailable")
		quit(1)
		return
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	root.add_child(viewport)
	var scene := Node3D.new()
	viewport.add_child(scene)
	var camera := Camera3D.new()
	scene.add_child(camera)
	camera.position = Vector3(0,3.4,0)
	var rig := Rig.new()
	scene.add_child(rig)
	rig.setup(source,camera)
	var point := Vector3(2,0,-12)
	var damped: Vector3 = Rig.surface_velocity_step(Vector3(2,0,0),Vector3.ZERO,Vector3.ZERO,0.08,0.006,0.1)
	check(damped.x > 0.0 and damped.x < 2.0,"Water drag dissipates speed")
	var carried: Vector3 = Rig.surface_velocity_step(Vector3.ZERO,Vector3.ZERO,Vector3(0.2,0,0),0.08,0.006,0.1)
	check(carried.x > 0.0 and carried.x < 0.2,"Current carries unloaded tackle")
	for spec in [["float",0],["spin",0],["feeder",0]]:
		var mode: String = spec[0]
		var index: int = spec[1]
		if not rig.sync(mode,index,0,false,Vector3.ZERO,0.0):
			push_error("Shared world tackle failed to equip")
			quit(1)
			return
		check(rig.rod.get_world_3d() == camera.get_world_3d() and rig.reel.get_world_3d() == camera.get_world_3d(), "Imported tackle shares river world")
		check(rig.sync(mode,index,0,true,point,0.0) and rig.airborne,"Cast begins from guide tip")
		check(rig.launch.is_equal_approx(rig.tip_world()) and rig.marker.global_position.is_equal_approx(rig.launch),"Initial cast origin")
		var duration: float = rig.flight_time
		var middle: Vector3 = Rig.flight_position(rig.launch,rig.velocity,duration/2.0)
		check(middle.y > lerpf(rig.launch.y,point.y,0.5),"Gravity arc above chord")
		check(Rig.flight_position(rig.launch,rig.velocity,duration).is_equal_approx(point),"Analytic arrival")
		for i in range(ceili(duration*60.0)+2):
			rig.advance_flight(1.0/60.0)
		check(not rig.airborne and rig.marker.global_position.is_equal_approx(point),"Exact water arrival")
		check(rig.line_mesh.get_surface_count() == 1 and rig.marker.get_world_3d() == camera.get_world_3d(),"World line and marker")
		check(rig.float_body.visible == (mode == "float") and rig.lure.visible == (mode != "float"),"Method-specific marker")
		check(is_zero_approx(rig.load_model.tension_n),"Landed slack starts unloaded")
		var initial_length: float = rig.load_model.line_length_m
		var initial_position: Vector3 = rig.marker.global_position
		for i in range(60):
			rig.advance_load(1.0/60.0,false)
		check(rig.marker.global_position.is_equal_approx(initial_position),"Slack tackle remains at rest in still water")
		for i in range(120):
			rig.advance_load(1.0/120.0,true)
		check(rig.load_model.wound_m > 0.0 and rig.load_model.line_length_m <= initial_length,"Measured take-up")
		check(is_equal_approx(rig.load_model.line_length_m,initial_length-rig.load_model.wound_m+rig.load_model.paid_out_m),"Line length conservation")
		check(rig.load_model.tension_n > 0.0 and rig.tip_shift_m > 0.0,"Winding generates physical load and bend")
		check(rig.marker.global_position.distance_to(rig.tip_world()) < initial_position.distance_to(rig.tip_world()) and is_zero_approx(rig.marker.global_position.y),"Line force retrieves the surface endpoint")
		var fast_position: Vector3 = rig.marker.global_position
		var fast_length: float = rig.load_model.line_length_m
		rig.reset_cast()
		rig.sync(mode,index,0,true,point,0.0)
		for i in range(ceili(rig.flight_time*60.0)+2):
			rig.advance_flight(1.0/60.0)
		for i in range(30):
			rig.advance_load(1.0/30.0,true)
		check(rig.marker.global_position.distance_to(fast_position) < 0.0001 and absf(rig.load_model.line_length_m-fast_length) < 0.0001,"Coupled retrieval independent of frame rate")
		check(rig.rotor_angle > 0.0 and rig.rod_materials.size() > 0,"Reel and blank receive physical outputs")
		check(rig.tip_world().distance_to(rig.assembly.to_global(rig.guides.back())) > 0.0,"Guide follows spatial deformation")
		rig.reset_cast()
		check(is_zero_approx(rig.tip_shift_m) and is_zero_approx(rig.rotor_angle),"Idle resets physical pose")
		check(not rig.marker.visible and not rig.line_instance.visible and not rig.cast_started,"Idle hides cast geometry")
	if not failed:
		print("SHARED_FISHING_WORLD_PASS")
	quit(1 if failed else 0)
