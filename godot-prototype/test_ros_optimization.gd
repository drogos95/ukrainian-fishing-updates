extends SceneTree
# Run with a clean XDG_DATA_HOME and ROS_TEST_SANDBOX pointing to that path.
const Game = preload("res://main.gd")
const Budget = preload("res://adaptive_render_budget.gd")
const DT := 1.0/60.0

func _initialize() -> void:
	var sandbox := OS.get_environment("ROS_TEST_SANDBOX")
	if sandbox.is_empty() or not OS.get_user_data_dir().begins_with(sandbox+"/") or not DirAccess.get_files_at("user://").is_empty():
		quit(1)
		return
	run.call_deferred()

func run() -> void:
	var game := Game.new()
	root.add_child(game)
	game.set_process(false)
	game.native_save_enabled = false
	game.game_settings.ambientVolume = 0
	for rate in [30,45,60]:
		game.fresh_fps_buttons[rate].pressed.emit()
		assert(game.game_settings.frameRate==rate and Engine.max_fps==rate)
		assert(game.valid_game_settings(game.game_settings) and game.import_game_settings({"frameRate":float(rate)}).frameRate==rate)
		assert(game.validate_native_state(game.native_snapshot()))
		var budget := Budget.new()
		for i in range(rate*6):
			budget.sample(1.0/rate,rate)
		assert(budget.tier==0)
		for i in range(rate*4):
			budget.sample(1.55/rate,rate)
		assert(budget.tier>0)
		for i in range(rate*30):
			budget.sample(1.0/rate,rate)
		assert(budget.tier==0)
	print("ROS_CAP_AND_RECOVERY_PASS")
	game.home_open = false
	game.set_river_mode(true)
	game._process(DT)
	var river := game.river_scene
	river.set_process(false)
	river.set_quality(3)
	river.weather.select(0)
	river._process(DT)
	assert(river.river_sun.shadow_enabled and river.sees_water(river.camera))
	var start := river.camera.transform
	river.camera.rotation.x = deg_to_rad(62.0)
	river._process(0.21)
	assert(not river.sees_water(river.camera) and river.reflection.render_target_update_mode==SubViewport.UPDATE_DISABLED)
	river.camera.transform = start
	river._process(DT)
	assert(river.reflection.render_target_update_mode==SubViewport.UPDATE_ONCE)
	game.toggle_dive()
	game.start_free_dive()
	var clock := river.reaches._clock
	var birds := river.wildlife._t
	var observer: WeakRef = weakref(game.ros_dive.observer)
	var surface := river.river_mesh.material_override as ShaderMaterial
	assert(surface!=null and not surface.shader.code.contains("hint_screen_texture"))
	for i in range(120):
		river._process(DT)
	assert(not river.river_sun.shadow_enabled and river.reaches._clock==clock and river.wildlife._t==birds)
	game.leave_dive()
	river._process(0.1)
	assert(river.river_mesh.material_override==null and river.river_sun.shadow_enabled and river.reaches._clock>clock)
	print("ROS_SURFACE_SUSPEND_AND_MIRROR_PASS")
	var perks := game.lab_money_cents
	var stock := game.fish_population.duplicate(true)
	game.open_home_waters()
	var card := game.home_water_carousel
	for i in range(60):
		card.select(i)
		if i%7==0:
			await process_frame
		assert(card.previews._pending.size()<=2 and card.photo_cache.size()<=3)
	game.show_home_water_spots(int(game.catalog.data.locations[0].water))
	for i in range(240):
		if not card.previews.busy():
			break
		await process_frame
	assert(card.photo_cache.has(card.photo_paths[card.selected]))
	for path: String in card.photo_cache:
		assert(card.photo_paths.has(path))
	game.home_water_dialog.hide()
	assert(card.photo_cache.is_empty() and game.lab_money_cents==perks and game.active_location_id==0)
	print("ROS_ASYNC_PHOTOS_PASS")
	game.show_location_preview(1)
	assert(game.ros_dive==null and observer.get_ref()==null and game.ros_shoals==null)
	assert(river.parked and river.view.size==Vector2i(2,2) and river.lod._spare.is_empty())
	for piece in river.lod._parts:
		assert(not piece.node)
	game.show_location_preview(0)
	game._process(DT)
	assert(river.active and not river.parked and river.view.size.y==720)
	assert(game.fish_population==stock and game.shared_rig_active)
	game.toggle_dive()
	assert(game.ros_dive.active and game.ros_dive.camera.is_current())
	game.suspend_android_rendering()
	await process_frame
	print("ROS_UNLOAD_AND_REVISIT_PASS")
	quit()
