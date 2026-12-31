extends SceneTree
# Run in a fresh disposable profile, just like test_ros_optimization.
const Game = preload("res://main.gd")
const DT := 1.0/30.0

func _initialize() -> void:
	var sandbox := OS.get_environment("ROS_TEST_SANDBOX")
	if sandbox.is_empty() or not OS.get_user_data_dir().begins_with(sandbox+"/") or not DirAccess.get_files_at("user://").is_empty():
		quit(1)
		return
	run.call_deferred()

func run() -> void:
	seed(312310)
	var game := Game.new()
	root.add_child(game)
	game.set_process(false)
	game.native_save_enabled = false
	game.game_settings.ambientVolume = 0
	game.home_open = false
	game.set_river_mode(true)
	game._process(DT)
	var scene := game.river_scene
	scene.set_process(false)
	scene.set_quality(3)
	scene.weather.select(0)
	var budget := preload("res://adaptive_render_budget.gd").new()
	for goal in [30,45,60]:
		budget.select(4,true,0)
		assert(budget.render_size(0.5625)==Vector2i(486,864))
		for i in range(10*goal):
			budget.sample(1.0/goal,goal)
		assert(budget.render_size(0.5625)==Vector2i(540,960))
		budget.reset_samples()
		for i in range(goal+2):
			budget.sample(2.0/goal,goal)
		assert(budget.tier==0 and budget.boost==0)
		for i in range(goal+2):
			budget.sample(2.0/goal,goal)
		assert(budget.tier==1)
		assert(budget.apply_thermal(3))
		assert(budget.tier==3 and budget.render_size(0.5625).y==540)
		budget.select(4,true,0,2400)
		for i in range(36*goal):
			budget.sample(1.0/goal,goal)
		assert(budget.render_size(0.5625)==Vector2i(675,1200))
		for i in range(goal*2):
			budget.sample(1.21/goal,goal)
		assert(budget.boost==3 and budget.retry_windows>0)
		for i in range(goal*20):
			budget.sample(1.0/goal,goal)
		assert(budget.boost==3)
		assert(budget.apply_thermal(1) and budget.boost==0)
	for limit in [852,1080,1200]:
		budget.select(4,true,0,limit)
		for i in 2400:
			budget.sample(1.0/60)
		assert(budget.render_size(0.5625).y==maxi(960,limit))
	print("ROS_ULTRA_CRISP_LIMITS_PASS")
	budget.select(4,true,2)
	assert(budget.tier==2 and budget.boost==0)
	print("ULTRA_BOOST_FPS_THERMAL_PASS")
	var hit := scene.screen_water_point(Vector2(0.52,0.46))
	var rocks: PackedVector4Array = scene.water_material.get_shader_parameter("riffles")
	assert(rocks.size()==12)
	for rock in rocks:
		assert(rock.z>0.0 and rock.w==1.0 and scene.terrain.depth(Vector2(rock.x,rock.y))>0.0)
	for k in [4,1,0,3,2,4]:
		scene.set_quality(k)
		assert(scene.screen_water_point(Vector2(0.52,0.46)).distance_to(hit)<0.005)
		assert(scene.water_material.get_shader_parameter("riffles")==rocks)
	assert(scene.adaptive_render_enabled and scene.view.size.y==864 and scene.reflection.size.y==448)
	print("ROS_RIFFLES_ULTRA_AIM_PASS")
	var life := scene.wildlife.shore_life
	var idle := scene.world.get_child_count()
	var landing := scene.camera.position
	scene.camera.position = Vector3(-1.05,1.65,scene.terrain.near_z(-1.05)+0.93)
	life.tick(scene,0.2,0)
	assert(life.frog.visible and life._leap==0.0)
	life.tick(scene,life.HOP*0.5,0)
	assert(life.frog.position.y>0.1)
	life.tick(scene,life.HOP*0.6,0)
	assert(not life.frog.visible and life.spray.visible)
	assert(scene.terrain.depth(Vector2(life.spray.position.x,life.spray.position.z))>0.0)
	life.tick(scene,0.6,0)
	assert(not life.spray.visible and scene.world.get_child_count()==idle)
	scene.camera.position = landing
	scene.set_quality(3)
	print("ROS_FROG_SPLASH_POOL_PASS")
	var rig := game.world_fishing_rig
	game.toggle_angler_view()
	game._process(DT)
	var actor := rig.fisher
	assert(actor.hand_model.mesh.get_blend_shape_count()==3)
	actor.cast_body_pose(1.0,1.0)
	actor.cast_body_pose(0.0,1.0)
	actor.update_digits()
	assert(actor.hand_model.get_blend_shape_value(2)>0.95)
	actor.follow_release(0.4,true)
	assert(actor.line_release==0.0 and actor.hand_model.get_blend_shape_value(2)==0.0)
	actor.reset_action_pose()
	game.toggle_angler_view()
	print("ROS_GRIP_RELEASE_PASS")
	game.toggle_dive()
	for i in range(10):
		game._process(DT)
	var dive := game.ros_dive
	assert(dive.active and dive._masked and game.ros_shoals.members[0].layers==1)
	game.start_free_dive()
	dive.camera.position = Vector3(1.4,0.0,scene.terrain.near_z(1.4)-6.9)
	dive.camera.position.y = 0.22-scene.depth_at_world(dive.camera.position)
	dive.swim.wanted_depth = -dive.camera.position.y
	dive.swim.stick = Vector2(0.57,0.0)
	dive.next_puff = 0.0
	for i in range(6):
		game._process(DT)
	assert(not dive._masked and dive._cloudiness>0.01)
	for body in game.ros_shoals.members:
		assert(body.layers==1)
	game.leave_dive()
	assert(dive._cloudiness==0.0)
	print("ROS_SUBJECT_CORRIDOR_AND_SILT_PASS")
	game.suspend_android_rendering()
	await process_frame
	quit()
