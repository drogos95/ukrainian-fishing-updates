extends SceneTree
# Run in a clean temporary XDG_DATA_HOME. Never load or write a real profile.
const Game = preload("res://main.gd")
const S = Game.CastState
const DT = 1.0/30.0
var game: Game

func _initialize() -> void:
	var sandbox := OS.get_environment("ROS_TEST_SANDBOX")
	if sandbox.is_empty() or not OS.get_user_data_dir().begins_with(sandbox+"/") or not DirAccess.get_files_at("user://").is_empty():
		push_error("Use a dedicated temporary test profile")
		quit(1)
		return
	run.call_deferred()

func tap(at: Vector2) -> void:
	var event := InputEventScreenTouch.new()
	event.position = at*root.get_visible_rect().size
	event.pressed = true
	game._unhandled_input(event)

func start_cast() -> void:
	tap(Vector2(0.5,0.53))
	assert(game.cast_state==S.IN_WATER,"Touch to cast on the Ros")
	game.bite_time_left = 0.2
	game._process(DT)
	assert(game.world_cast and game.world_fishing_rig.winding_up)
	assert(is_equal_approx(game.bite_time_left,0.2))
	for i in range(160):
		game._process(DT)
		if game.cast_state != S.IN_WATER:
			break
	assert(game.cast_state == S.BITE and not game.world_fishing_rig.airborne)
	assert(game.river_scene.water_ripples[0].w>0.0)

func run() -> void:
	game = Game.new()
	root.add_child(game)
	game.set_process(false)
	game.home_open = false
	game.set_river_mode(true)
	game._process(DT)
	assert(game.shared_rig_active)
	var side := game.river_scene.uv_to_water(Vector2(1.12,0.54))
	assert(game.river_scene.is_river_water(side) and not game.river_scene.is_original_water_world(side))
	start_cast()
	var uv := game.cast_uv
	game.hooked_fish = game.catalog.data.fish[0]
	game.hooked_weight = 0.35
	var rig := game.world_fishing_rig
	var ticks := rig.air_line.ticks
	tap(Vector2(0.5,0.18))
	assert(game.cast_state==S.HOOKED and game.drag_row.visible and game.cast_uv==uv)
	assert(rig.air_line.ticks==ticks and rig.hooked!=null)
	game.drag_minus.pressed.emit()
	assert(is_equal_approx(rig.load_model.drag_n,rig.load_model.line_break_n*0.5))
	game.drag_plus.pressed.emit()
	assert(game.drag_percent==60)
	game.reel_button.button_down.emit()
	for i in range(12):
		game._process(DT)
	assert(game.fight_label.text.contains(" Н") and game.fishing_bottom.get_combined_minimum_size().x<=365.0)
	var prior_elapsed := game.fight_elapsed
	var held_ticks := rig.air_line.ticks
	game._process(1.0)
	assert(rig.air_line.ticks == held_ticks and game.fight_elapsed == prior_elapsed and game.lab_xp==0)
	game.reel_button.button_up.emit()
	for i in range(15):
		game._process(DT)
	assert(game.keepnet.is_empty() and game.cast_state==S.HOOKED)
	game.reel_button.button_down.emit()
	for i in range(600):
		game._process(DT)
		if game.cast_state==S.IDLE:
			break
	assert(game.cast_state==S.IDLE and game.catch_dialog.visible and game.keepnet.size()==1)
	assert(game.keepnet[0].grams==350 and game.catch_records[0].count==1 and game.lab_xp>0)
	assert(not game.drag_row.visible and rig.hooked==null and not rig.cast_started)
	var saved := Game.NativeSave.load()
	assert(saved.status=="primary" and saved.state.keepnet[0].grams==350 and saved.state.lab_xp==game.lab_xp)
	var earned := game.lab_xp
	game._process(DT)
	assert(game.lab_xp==earned and game.keepnet.size()==1)
	game.finish_landed_choice()
	game.catch_dialog.hide()
	start_cast()
	game.hooked_fish = game.catalog.data.fish[9]
	game.hooked_weight = 18.0
	game.toggle_cast()
	game.adjust_drag(100)
	game.reel_button.button_down.emit()
	for i in range(180):
		game._process(DT)
		if game.cast_state==S.IDLE:
			break
	assert(game.cast_state==S.IDLE and game.player_stats.get("breaks",0)==1 and game.player_stats.lost==1)
	assert(game.keepnet.size()==1 and game.lab_xp==earned and not game.catch_dialog.visible)
	start_cast()
	game.toggle_cast()
	game.toggle_cast()
	assert(game.player_stats.lost==2 and game.lab_xp==earned and game.keepnet.size()==1)
	# The last legal cast uses the rating before spending the final 1%.
	game.tackle_condition.rod[0] = 1
	tap(Vector2(0.5,0.53))
	game._process(DT)
	assert(game.tackle_condition.rod[0]==0 and rig.load_model.line_break_n>0.0)
	game.toggle_cast()
	game.tackle_condition.rod[0] = 90
	game.set_river_mode(false)
	game._process(DT)
	assert(not game.world_cast and not game.shared_rig_active)
	tap(Vector2(0.5,0.53))
	game.bite_time_left=0.01
	game._process(DT)
	game.toggle_cast()
	assert(game.cast_state==S.HOOKED and not game.drag_row.visible)
	game.toggle_cast()
	print("ROS_FIGHT_GAMEPLAY_PASS")
	quit()
