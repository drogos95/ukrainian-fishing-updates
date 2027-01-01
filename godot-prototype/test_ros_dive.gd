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
	var stock: Dictionary = game.fish_population.duplicate(true)
	assert(game.dive_button.visible and not schools.cover.is_empty())
	print("ROS_DIVE_READY ",schools.groups.size()," groups / ",schools.catalogue.size()," species")
	for third in [false,true]:
		assert(river.set_third_person(third))
		var start := river.camera.transform
		game.dive_button.pressed.emit()
		var dive := game.ros_dive
		assert(dive.active and river.submerged and river.view.get_camera_3d()==dive.camera)
		for k in [0,1,2]:
			game.dive_species.get_child(k).pressed.emit()
			assert(dive.group!=null and dive.group.id==Game.RosDive.SPECIES[k])
			for i in range(30):
				game._process(DT)
				var pos := dive.camera.position
				assert(pos.is_finite() and pos.y<0.0 and -pos.y<river.depth_at_world(pos))
				assert(river.camera.transform==start)
			assert(schools.members[0].visible and schools.members[0].get_meta("group")==dive.group)
			assert(dive.camera.is_position_in_frustum(schools.members[0].position))
			assert(dive.bed.visible and game.dive_species.visible and not game.controls_panel.visible)
			print("ROS_WATCH_PASS ",dive.group.id," camera ",dive.camera.position," length ",schools.shoal_meshes[dive.group.id].length_m)
		var touch := InputEventScreenTouch.new()
		touch.position = Vector2(180,400)
		touch.pressed = true
		game._unhandled_input(touch)
		assert(game.cast_state==S.IDLE)
		game.dive_species.get_child(3).pressed.emit()
		game._process(DT)
		assert(not dive.active and not river.submerged and schools.watched==null)
		assert(river.view.get_camera_3d()==(river.follow_camera if third else river.camera))
		assert(game.controls_panel.visible and game.fishing_bottom.visible)
	assert(game.fish_population==stock)
	print("ROS_DIVE_RESTORE_PASS")
	game.toggle_dive()
	game.set_walk_mode(true)
	assert(game.walk_mode and not game.ros_dive.active)
	game.set_walk_mode(false)
	river.set_third_person(false)
	game.toggle_dive()
	game.set_river_mode(false)
	assert(not game.ros_dive.active)
	game.set_river_mode(true)
	game._process(DT)
	game.toggle_dive()
	game.chart_button.pressed.emit()
	game._process(DT)
	assert(not game.ros_dive.active and not river.active)
	game.chart_page.hide()
	game._process(DT)
	assert(river.active)
	game.cast_uv = Vector2(0.62,0.46)
	game.cast_limit_kg = game.effective_tackle_strength()
	game.set_cast_state(S.IN_WATER)
	game.bite_time_left = 20.0
	for i in range(160):
		game._process(DT)
		if game.ros_bait_point.is_finite():
			break
	assert(game.world_cast and game.ros_bait_point.is_finite())
	game.dive_button.pressed.emit()
	game._process(DT)
	assert(game.ros_dive.active and game.ros_dive.bait.visible and game.ros_dive.leader.visible)
	assert(game.ros_dive.target.distance_to(game.ros_bait_point)<0.075)
	var leader := game.ros_dive.leader
	assert(leader.to_global(Vector3.DOWN*0.5).is_equal_approx(game.ros_dive.bait.global_position))
	assert(leader.to_global(Vector3.UP*0.5).is_equal_approx(rig.marker.global_position))
	var lens := game.ros_dive.camera
	var far_end := maxf(-lens.to_local(game.ros_dive.bait.global_position).z,-lens.to_local(rig.marker.global_position).z)
	var pixel_m := 2.0*far_end*tan(deg_to_rad(lens.fov*0.5))/river.view.size.y
	assert(leader.global_basis.x.length()*cos(PI/6.0)>pixel_m,"Leader covers a pixel even at the far end")
	assert(game.fishing_bottom.visible and game.dive_button.visible)
	# This fixture tests hook set. test_ros_encounter covers a refusal.
	rig.visitor.declines = false
	game.bite_time_left = 0.01
	for i in range(10):
		game._process(DT)
		if game.cast_state==S.BITE:
			break
	assert(game.cast_state==S.BITE)
	game.hooked_fish = game.catalog.data.fish[0]
	game.hooked_weight = 0.8
	game.toggle_cast()
	for i in range(12):
		game._process(DT)
	assert(game.cast_state==S.HOOKED and game.ros_dive.active and not game.ros_dive.bait.visible)
	assert(game.ros_dive.target.distance_to(rig.marker.global_position)<0.55)
	game.set_cast_state(S.IDLE)
	assert(not game.ros_dive.active and river.view.get_camera_3d()==river.camera)
	print("ROS_DIVE_FLOAT_HOOK_PASS")
	game._process(DT)
	game.toggle_dive()
	game.choose_dive_species(1)
	var carp = game.ros_dive.group
	carp.phase = PI*0.5-schools.clock*0.53
	carp.scatter = 0
	carp.depth = river.terrain.depth(carp.p)-0.11
	for i in range(10):
		game._process(DT)
	assert(carp.grazing and game.ros_dive.puffs[0].visible)
	game.choose_dive_species(0)
	var perch = game.ros_dive.group
	perch.scatter = 0
	schools.offer([{"id":2}],[])
	schools.moving_spoon = true
	var lure := Vector3(perch.p.x+1.5,-0.27,perch.p.y)
	schools.step(0.1,river.camera.position,lure,false)
	assert(perch.chasing)
	schools.moving_spoon = false
	game.choose_dive_species(2)
	var pike = game.ros_dive.group
	pike.scatter = 0
	pike.p = pike.home
	pike.retarget = 0.0
	pike.v = Vector2.ZERO
	pike.phase = -schools.clock*0.37
	schools.step(0.11,river.camera.position,Vector3.INF,true)
	assert(pike.ambush and not schools.members[1].visible)
	print("ROS_CARP_SILT_PERCH_CHASE_PIKE_AMBUSH_PASS")
	game.suspend_android_rendering()
	assert(not river.active and not river.submerged)
	print("ROS_DIVE_SUSPEND_PASS")
	quit()
