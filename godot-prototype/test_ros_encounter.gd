extends SceneTree
# Exercises the complete 3D reach in a disposable profile.
const Game = preload("res://main.gd")
const S = Game.CastState
const DT := 1.0/30.0

func _initialize() -> void:
	var sandbox := OS.get_environment("ROS_TEST_SANDBOX")
	if sandbox.is_empty() or not OS.get_user_data_dir().begins_with(sandbox+"/") or not DirAccess.get_files_at("user://").is_empty():
		push_error("Use a dedicated temporary test profile")
		quit(1)
		return
	run.call_deferred()

func run() -> void:
	var started := Time.get_ticks_msec()
	seed(514263)
	var game := Game.new()
	root.add_child(game)
	game.set_process(false)
	game.native_save_enabled = false
	game.home_open = false
	game.set_river_mode(true)
	game._process(DT)
	var river := game.river_scene
	var schools := game.ros_shoals
	var rig := game.world_fishing_rig
	print("ROS_HEADLESS_LOAD_MS ",Time.get_ticks_msec()-started)
	seed(514263)
	var bank := river.camera.transform
	game.toggle_dive()
	# Reproduce a handoff from a fish swimming against the shallow shelf.
	game.ros_dive.camera.position = Vector3(0,-0.12,river.terrain.near_z(0)-0.45)
	game.ros_dive.camera.rotation = Vector3.ZERO
	game.dive_free.pressed.emit()
	var dive := game.ros_dive
	assert(dive.swim.sounder>=dive.swim.MIN_COLUMN)
	assert(dive.swim.active and game.dive_nav.visible and game.dive_controls.visible)
	var move := InputEventScreenTouch.new()
	move.pressed = true
	move.index = 5
	move.position = Vector2(90,410)
	game._unhandled_input(move)
	var look := InputEventScreenTouch.new()
	look.index = 9
	look.position = Vector2(310,430)
	look.pressed = true
	game._unhandled_input(look)
	var drag := InputEventScreenDrag.new()
	drag.index = 5
	drag.position = Vector2(120,354)
	game._input(drag)
	drag.index = 9
	drag.relative = Vector2(-64,38)
	var before := dive.camera.transform
	game._input(drag)
	game.move_dive_depth(0.35)
	for i in range(32):
		game._process(DT)
	assert(before.origin.distance_to(dive.camera.position)>0.2 and before.basis!=dive.camera.basis)
	assert(river.camera.transform==bank and game.cast_state==S.IDLE)
	move.pressed = false
	look.pressed = false
	game._input(move)
	game._input(look)
	assert(dive.swim.stick==Vector2.ZERO and dive.swim.aim_id<0)
	var count := dive.bed.get_child_count()
	for tier in range(4):
		river.set_quality(tier)
		dive.swim.stick = Vector2(0,-1)
		for i in range(200):
			dive.swim.yaw = sin(i*0.05)*2.8
			dive.swim.advance(0.1,dive.camera,river.terrain)
			assert(dive.camera.position.y<=-0.15 and dive.camera.position.y> -river.depth_at_world(dive.camera.position))
		var tick := Time.get_ticks_usec()
		for step in range(120):
			game._process(DT)
		print("ROS_HEADLESS_TIER ",tier," simulation_us_120 ",Time.get_ticks_usec()-tick," static_bytes ",OS.get_static_memory_usage()," peak_bytes ",OS.get_static_memory_peak_usage())
		assert(count==dive.bed.get_child_count())
		var floor_data := dive.bed
		print("ROS_DIVE_DETAIL ",tier," plants ",floor_data._plants.count," fry ",floor_data._fries.count," wood ",floor_data._trunks.count," bubbles ",floor_data._bubbles.count)
		for group in [floor_data._plants,floor_data._fries,floor_data._bubbles,floor_data._trunks,floor_data._rays]:
			assert(group.count<=group.mm.instance_count)
	game.choose_dive_species(0)
	assert(not dive.swim.active and dive.group.id==2)
	game.toggle_dive()
	game._process(DT)
	assert(not dive.active and river.view.get_camera_3d()==river.camera and bank==river.camera.transform)
	print("ROS_TOUCH_SWIM_CLEARANCE_AND_RESTORE_PASS")
	# The fixture restricts each pool before casting. Species, mass,
	# physical mouth and the shoal record are never overwritten at hook set.
	var water := int(game.catalog.data.locations[0].water)
	for mode in ["float","feeder","spin"]:
		game.spin_mode = mode=="spin"
		game.feeder_mode = mode=="feeder"
		var id := 7 if game.spin_mode else 0
		var pool: Array[Dictionary] = [game.catalog.data.fish[id]]
		game.bait_pool_cache[water][game.selected_bait] = pool
		game.spin_pool_cache[water][game.spin_lure_index] = pool
		game.cast_uv = Vector2(0.53,0.38)
		game.cast_limit_kg = 8.0
		game.set_cast_state(S.IN_WATER)
		game.bite_time_left = 3.6
		var visit := rig.visitor
		for i in range(180):
			game.reeling = game.spin_mode
			game._process(DT)
			if visit.school!=null:
				break
		assert(visit.phase==visit.Phase.APPROACH and visit.fish.id==id and visit.school==schools.reserved)
		game.toggle_dive()
		assert(dive.active)
		if mode=="float":
			var before_stock: Dictionary = game.fish_population.duplicate(true)
			visit.declines = true
			var spit := false
			for i in range(350):
				game._process(DT)
				if visit.phase==visit.Phase.SPIT:
					spit = true
				if visit.refused_once:
					break
			assert(game.cast_state==S.IN_WATER and spit and visit.refused_once and not rig.fish_mesh.visible)
			assert(before_stock==game.fish_population and game.keepnet.is_empty())
			game._process(DT)
			assert(not visit.declines)
			print("ROS_REFUSAL_AND_RETRY_PASS")
		visit.declines = false
		var species: int = visit.fish.id
		var kg := visit.mass
		var record: Dictionary = visit.school.q
		var actor := rig.fish_mesh
		var body := actor.mesh
		var inspect := false
		var taste := false
		for i in range(410):
			game._process(DT)
			inspect = inspect or visit.phase==visit.Phase.INSPECT
			taste = taste or visit.phase==visit.Phase.TASTE
			if game.cast_state!=S.IN_WATER:
				break
		assert(inspect and taste and game.cast_state==S.BITE and visit.phase==visit.Phase.HOLD)
		assert(game.hooked_fish.id==species and game.hooked_weight==kg and is_same(game.bite_record,record))
		assert(actor.global_position.distance_to(game.ros_bait_point)<0.0002)
		var mouth := actor.global_position
		var ticks := rig.air_line.ticks
		var line_before := rig.air_line.deployed_m
		var extension := mouth.distance_to(rig.marker.global_position) if mode=="float" else 0.0
		game.toggle_cast()
		assert(game.cast_state==S.HOOKED and rig.fish_mesh==actor and body==actor.mesh)
		assert(actor.global_position.distance_to(mouth)<0.001)
		assert(rig.air_line.ticks==ticks and rig.air_line.full_route[-1].distance_to(mouth)<0.001)
		assert(absf(rig.air_line.deployed_m-line_before-extension)<0.0001)
		for i in range(12):
			game._process(DT)
			assert(not rig.load_model.broken and actor.global_position.is_equal_approx(rig.marker.global_position))
		print("ROS_SAME_FISH_PASS ",mode," id ",species," kg ",kg," leader ",extension)
		game.set_cast_state(S.IDLE)
		assert(visit.fish.is_empty() and schools.reserved==null and not actor.visible)
		game._process(DT)
	print("ROS_ENCOUNTER_PASS")
	game.suspend_android_rendering()
	await process_frame
	quit()
