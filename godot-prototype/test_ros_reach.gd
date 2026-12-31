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
	game.home_open = false
	game.set_river_mode(true)
	game._process(DT)
	var river := game.river_scene
	var rig := game.world_fishing_rig
	var schools := game.ros_shoals
	assert(schools.groups.size()>=3)
	assert(river.begin_walk())
	game.refresh_original_fishing_hud()
	assert(game.hud_strip.visible and not game.hud_actions.is_visible_in_tree())
	game.hud_strip.get_child(3).pressed.emit()
	assert(not game.hud_strip.visible and game.hud_fold.visible)
	game.hud_fold.pressed.emit()
	assert(game.hud_strip.visible)
	await process_frame
	game.chart_button.pressed.emit()
	await process_frame
	assert(game.permit_clock_paused() and game.ros_chart.map!=null)
	var event := InputEventScreenTouch.new()
	event.pressed = true
	event.position = game.ros_chart.chart_size()*0.5
	game.ros_chart._gui_input(event)
	assert(game.ros_chart.probe.is_finite() and river.terrain.depth(game.ros_chart.probe)>1.0)
	game.chart_page.hide()
	var before: Dictionary = game.native_snapshot().duplicate(true)
	var day_energy: float = river.river_sun.light_energy
	for mode in [1,2,3,4,5,6,0]:
		game.weather_choices[mode].pressed.emit()
		river._process(DT)
		assert(river.weather._mode==mode)
		assert(is_equal_approx(river.blades.get_shader_parameter("wind"),river.water_material.get_shader_parameter("wind")))
		if mode==4:
			assert(river.weather._drops.visible and river.water_material.get_shader_parameter("rain")==1.0)
			river.update_view(false)
			assert(not river.weather._drops.visible and not river.is_processing())
			river.update_view(true)
		if mode==5:
			assert(river.river_environment.fog_enabled)
		if mode==6:
			for tick in range(960):
				river._process(0.25)
			assert(is_zero_approx(fposmod(river.weather._age,40.0)-DT) or absf(fposmod(river.weather._age,40.0)-DT)<0.001)
	assert(is_equal_approx(river.river_sun.light_energy,day_energy))
	for k in range(5):
		game.ros_quality_buttons[k%2].pressed.emit()
		assert(river.quality_index==(k+1)%5 and river.view.size.y==[540,648,720,864,720][k])
		assert(river.reflect_scenery==(k!=0))
		assert(game.ros_quality_buttons[0].text==game.ros_quality_buttons[1].text)
	assert(before==game.native_snapshot())
	print("ROS_CHART_WEATHER_QUALITY_PASS")
	var g = schools.groups[1]
	var bait := Vector3(g.p.x+2.0,-0.36,g.p.y)
	var only_this := [{"id":g.id}]
	schools.offer(only_this,[])
	var first: float = schools.factor(g.id,bait)
	for tick in range(40):
		schools.step(0.1,river.camera.position,bait,false)
	assert(g.seeking and schools.factor(g.id,bait)>first)
	assert(not schools.scatter(g.id,bait).is_empty() and g.scatter>0.0)
	for tick in range(50):
		schools.step(0.1,river.camera.position,Vector3.INF,true)
		for school in schools.groups:
			assert(school.depth>0.0 and school.depth<=river.terrain.depth(school.p))
	assert(game.validate_sonar_population(game.sonar_owned,game.sonar_active,game.fish_population))
	print("ROS_SHOAL_RESPONSE_PASS")
	for x in [-44,-24,0,24,44]:
		river.return_to_landing()
		var z := river.terrain.near_z(x)
		var pos := Vector2(x,z+2.8)
		assert(river.walk_position_allowed(pos))
		river.camera.position = Vector3(x,river.ground_height_at(pos)+river.WALK_EYE_M,pos.y)
		for third in [false,true]:
			assert(river.set_third_person(third))
			river.look_walk(Vector2.ZERO)
			game._process(DT)
			var aim := Vector2(0.5,0.54)
			var expected := river.screen_water_point(aim)
			assert(expected.is_finite())
			event.position = game.get_photo_rect(root.get_visible_rect().size).position+aim*game.get_photo_rect(root.get_visible_rect().size).size
			game._unhandled_input(event)
			assert(game.cast_state==S.IN_WATER and game.cast_endpoint.distance_to(expected)<0.01)
			game._process(DT)
			assert(rig.target.distance_to(expected)<0.01 and game.world_cast)
			for tick in range(150):
				game._process(DT)
				if not rig.winding_up and not rig.airborne:
					break
			assert(rig.marker.global_position.distance_to(expected)<0.05)
			assert(is_equal_approx(rig.water_column(expected),river.depth_at_world(expected)))
			assert(game.active_fishing_depth()<=rig.water_column(rig.marker.global_position)+0.001)
			game.toggle_cast()
			assert(game.cast_state==S.IDLE and not game.cast_endpoint.is_finite())
		river.set_third_person(false)
	river.return_to_landing()
	assert(absf(river.camera.position.x)<0.001)
	print("ROS_BANK_CASTS_PASS 10")
	game.suspend_android_rendering()
	await process_frame
	quit()
