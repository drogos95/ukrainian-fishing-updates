extends SceneTree
# Replay portrait controls with the actual layout queue enabled.
const Game := preload("res://main.gd")
const DT := 1.0/30.0

func _initialize() -> void:
	var path := OS.get_environment("ROS_TEST_SANDBOX")
	if path.is_empty() or not OS.get_user_data_dir().begins_with(path+"/") or not DirAccess.get_files_at("user://").is_empty():
		quit(1)
		return
	run.call_deferred()

func run() -> void:
	var game := Game.new()
	root.add_child(game)
	game.native_save_enabled = false
	game.game_settings.ambientVolume = 0.0
	game.set_process(false)
	game.open_home_navigation(1)
	game._process(DT)
	assert(game.hud_river_toggle.visible and not game.settings_river_toggle.disabled)
	game.set_river_mode(true)
	game.fps_label.visible = true
	game.game_settings.controlHints = true
	for compact in [false,true,false,true]:
		game.hud_compact = compact
		game.refresh_original_fishing_hud()
		game._process(DT)
		await process_frame
		await process_frame
		var top := game.controls_panel.get_global_rect()
		assert(game.fps_label.get_global_rect().position.y>=top.end.y)
		assert(top.size.x<=369.0)
		if not compact:
			var button := game.hud_menu_button
			assert(not button.clip_text and button.size.x>=button.get_combined_minimum_size().x)
	game.game_settings.controlHints = false
	game.set_walk_mode(true)
	assert(game.walk_mode and game.walk_hint_left==0.0)
	game.set_walk_mode(false)
	game.game_settings.controlHints = true
	game.set_walk_mode(true)
	assert(game.walk_hint_left>0.0)
	game.walk_direction = Vector2.RIGHT
	for frame in 12:
		game._process(DT)
	assert(game.walk_hint_left==0.0)
	game.set_walk_mode(false)
	game.set_walk_mode(true)
	assert(game.walk_hint_left==0.0)
	game.set_walk_mode(false)
	game.toggle_dive()
	game._process(DT)
	await process_frame
	assert(game.dive_species.visible and game.fps_label.position.y>=game.dive_species.get_global_rect().end.y)
	game.game_settings.controlHints = false
	game.start_free_dive()
	game._process(DT)
	assert(game.dive_controls.visible and not game.dive_hint.visible)
	game.leave_dive()
	print("ROS_PORTRAIT_HUD_PASS")
	game.suspend_android_rendering()
	await process_frame
	quit()
