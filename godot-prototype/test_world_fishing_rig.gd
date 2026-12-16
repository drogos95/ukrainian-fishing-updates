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
		rig.reset_cast()
		check(not rig.marker.visible and not rig.line_instance.visible and not rig.cast_started,"Idle hides cast geometry")
	if not failed:
		print("SHARED_FISHING_WORLD_PASS")
	quit(1 if failed else 0)
