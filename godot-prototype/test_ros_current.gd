extends SceneTree
const Game = preload("res://main.gd")
const DT := 1.0/30.0

func _initialize() -> void:
	var folder := OS.get_environment("ROS_TEST_SANDBOX")
	if folder.is_empty() or not OS.get_user_data_dir().begins_with(folder+"/") or not DirAccess.get_files_at("user://").is_empty():
		push_error("Use a disposable empty profile")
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
	var bed := river.terrain
	var schools := game.ros_shoals
	var water: Array = river.river_mesh.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = water[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = water[Mesh.ARRAY_TEX_UV]
	var cols: int = river.banks_mesh.mesh.get_meta("wet_columns")
	var mid := cols*18
	assert(vertices[mid].x < -240.0 and vertices[mid+cols-1].x > 240.0)
	assert(water[Mesh.ARRAY_INDEX].size()==6*(cols-1)*36)
	for i in range(cols):
		var p := vertices[mid+i]
		assert(river.is_river_water(p) and absf(p.y)<0.001 and uv[mid+i].x>0.4)
		assert(is_equal_approx(uv[mid+i].y,12.5))
		if i>0:
			assert(p.x>vertices[mid+i-1].x and p.x-vertices[mid+i-1].x<=4.01)
	for sign_i in [-1,1]:
		var x: float = sign_i*river.BANK_LIMIT_M
		var strip := Vector2(x,bed.near_z(x)+1.25)
		assert(river.walk_position_allowed(strip) and not river.walk_position_allowed(strip+Vector2(sign_i*0.01,0.0)))
		assert(absf(bed.streamline(142.0*sign_i,0.5)-bed.streamline(x,0.5))>30.0)
		for i in range(48,251):
			x = sign_i*i
			var channel := Vector2(x,bed.streamline(x,0.5))
			var bank := Vector2(x,bed.streamline(x,0.96))
			var flow := bed.current(channel)
			assert(flow.x>0.0 and flow.length()>bed.current(bank).length())
			var next := channel+flow*DT
			assert(absf(next.y-bed.streamline(next.x,0.5))<0.009)
			assert(bed.current(Vector2(x,bed.far_z(x)-1.0))==Vector2.ZERO)
	print("ROS_CONTINUOUS_STREAM_PASS 504 m")
	var audio := game.river_audio
	assert(audio.water.playing and not audio.rain.playing and audio.water.stream.loop)
	assert(Game.volume_percent(0.65)==65.0 and Game.volume_percent(55)==55 and Game.volume_percent(0)==0)
	var day_perch := schools.activity_for(2)
	var day_cat := schools.activity_for(9)
	river.weather.select(3)
	game._process(DT)
	assert(schools.activity_for(9)>day_cat and schools.activity_for(2)<day_perch)
	river.weather.select(4)
	game._process(DT)
	assert(audio.rain.playing and audio.rain.stream.loop)
	assert(schools._temperature==19.7)
	game.chart_button.pressed.emit()
	game._process(DT)
	assert(not audio.water.playing and not audio.rain.playing)
	game.chart_page.hide()
	game._process(DT)
	assert(audio.water.playing)
	game.suspend_android_rendering()
	assert(not audio.water.playing and not audio.rain.playing)
	game._process(DT)
	assert(audio.water.playing)
	game.game_settings.ambientVolume = 0.0
	game._process(DT)
	assert(not audio.water.playing and not audio.rain.playing)
	print("ROS_OGG_LOOPS_MENU_SUSPEND_MUTE_PASS")
	var g = schools.groups[0]
	var point := Vector3(g.p.x,-g.depth,g.p.y)
	var weight := schools.factor(g.id,point)
	schools.splash(point)
	assert(g.alert>0.0 and g.scatter>0 and schools.factor(g.id,point)<weight)
	print("ROS_CLIMATE_CAUTION_PASS")
	quit()
