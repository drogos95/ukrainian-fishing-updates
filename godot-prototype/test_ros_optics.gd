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
	scene._process(DT)
	var shore := scene.shore_material
	var surface := scene.water_material
	var folds: Texture2D = shore.get_shader_parameter("caustic_tex")
	assert(folds.get_size()==Vector2(128,128))
	assert(scene.photo_rect.call(root.get_visible_rect().size)==game.get_photo_rect(root.get_visible_rect().size))
	assert(scene.show_behind_parent and scene.texture_filter==CanvasItem.TEXTURE_FILTER_LINEAR)
	var display: ShaderMaterial = scene.material
	# Scaling stays centred. Only high tiers smooth strong edges using a symmetric pair.
	var code := display.shader.code
	assert(code.count("texture(")==1 and code.contains("texture(TEXTURE,UV)"))
	assert(code.count("textureLod(")==2 and code.contains("UV-step_uv") and code.contains("UV+step_uv"))
	assert(code.contains("smooth_edges && edge>") and not code.contains("hint_screen_texture"))
	var fronds: ShaderMaterial = scene.world.get_node("BranchFoliage").material_override
	var inner: ShaderMaterial = scene.world.get_node("TreeAndShrubCrowns").material_override
	var canopy: Texture2D = fronds.get_shader_parameter("leaves")
	assert(canopy.get_size()==Vector2(768,384) and inner.get_shader_parameter("canopy")==canopy)
	for label in ["TreeTrunks","TreeAndShrubCrowns","BranchFoliage"]:
		var left: MultiMeshInstance3D = scene.world.get_node("Upper"+label)
		var right: MultiMeshInstance3D = scene.world.get_node("Outer"+label)
		assert(left.multimesh.mesh==right.multimesh.mesh and left.multimesh!=right.multimesh)
		assert(left.material_override==right.material_override)
		assert(left.multimesh.instance_count==right.multimesh.instance_count)
	assert(scene.banks_mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	var hit := scene.screen_water_point(Vector2(0.52,0.46))
	assert(hit.is_finite())
	scene.add_water_ripple(hit,0.80)
	surface.set_shader_parameter("clarity",0.63)
	var slopes: Texture2D = surface.get_shader_parameter("slopes_tex")
	for preset in [1,2,3,4,0,1,3]:
		scene.set_quality(preset)
		assert(scene.screen_water_point(Vector2(0.52,0.46)).distance_to(hit)<0.005)
		assert(scene.material==display and scene.texture_filter==CanvasItem.TEXTURE_FILTER_LINEAR)
		assert(shore.get_shader_parameter("relief")==(preset!=1))
		assert(display.get_shader_parameter("smooth_edges")==(scene.render_budget.tier<2))
		assert(is_equal_approx(surface.get_shader_parameter("clarity"),0.63))
		assert(surface.get_shader_parameter("slopes_tex")==slopes)
		assert(surface.get_shader_parameter("impacts")[0].w>0.0)
		assert(surface.get_shader_parameter("glint_color")==scene.river_sun.light_color)
	print("ROS_DISPLAY_AND_DETAIL_PASS")
	for weather in [1,2,4,3,5,0]:
		scene.weather.select(weather)
		scene._process(DT)
		assert(surface.get_shader_parameter("glint_color")==scene.river_sun.light_color)
		assert(shore.get_shader_parameter("sun_beam").is_equal_approx(scene.river_sun.basis.z))
		if weather==0 or weather==3:
			assert(is_equal_approx(scene.skyline.get_shader_parameter("dusk"),1.0 if weather==3 else 0.0))
		if weather in [1,2]:
			assert(scene.banks_mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		if weather==4:
			assert(shore.get_shader_parameter("rain_wet")==1.0 and shore.get_shader_parameter("sun_flux")==0.0)
			assert(surface.get_shader_parameter("direct_sun")<0.05)
	print("ROS_WEATHER_MATERIALS_PASS")
	game.toggle_dive()
	var dive := game.ros_dive
	var bottom: MeshInstance3D = dive.bed.get_node("RosWetBed")
	assert((dive.camera.cull_mask & scene.banks_mesh.layers)==0)
	assert((scene.camera.cull_mask & scene.banks_mesh.layers)!=0)
	assert((dive.camera.cull_mask & bottom.layers)!=0)
	var dry := scene.banks_mesh.mesh.surface_get_arrays(0)
	var wet := bottom.mesh.surface_get_arrays(0)
	var cols: int = scene.banks_mesh.mesh.get_meta("wet_columns")
	var count := (scene.terrain.WATER_STEPS+1)*cols
	var start := scene.terrain.DRY_ROWS.size()*(cols-1)*6
	assert(wet[Mesh.ARRAY_VERTEX]==dry[Mesh.ARRAY_VERTEX].slice(0,count))
	assert(wet[Mesh.ARRAY_TEX_UV]==dry[Mesh.ARRAY_TEX_UV].slice(0,count))
	assert(wet[Mesh.ARRAY_INDEX]==dry[Mesh.ARRAY_INDEX].slice(start,start+scene.terrain.WATER_STEPS*(cols-1)*6))
	assert(bottom.mesh.surface_get_material(0)==shore)
	print("ROS_WET_GRID_PASS ",wet[Mesh.ARRAY_INDEX].size()/3," triangles")
	assert(dive.bed._rock_material.get_shader_parameter("caustic_tex")==folds)
	assert(dive.bed._weed_material.get_shader_parameter("caustic_tex")==folds)
	var bait_mesh := (dive.bait as MeshInstance3D).mesh
	assert(bait_mesh.get_surface_count()==1 and bait_mesh.surface_get_array_index_len(0)<=450*3)
	for species in range(3):
		game.choose_dive_species(species)
		for i in range(8):
			game._process(DT)
			scene._process(DT)
		assert(dive._lit!=null and dive._lit.get_shader_parameter("caustic_tex")==folds)
		assert(dive._lit.get_shader_parameter("sun_flecks").z>0.0)
		assert(shore.get_shader_parameter("fish_shadow").w>0.0)
		assert(absf(shore.get_shader_parameter("fish_axis").length()-1.0)<0.01)
	scene.set_quality(1)
	game._process(DT)
	assert(dive._lit==null and shore.get_shader_parameter("fish_shadow")==Vector4.ZERO)
	assert(dive.bed._rock_material.get_shader_parameter("sun_flecks").z==0.0)
	scene.set_quality(3)
	game._process(DT)
	assert(dive._lit!=null)
	game.leave_dive()
	assert(dive._lit==null and shore.get_shader_parameter("fish_shadow")==Vector4.ZERO)
	print("ROS_FISH_LIGHT_AND_SHADOW_RESET_PASS")
	game.suspend_android_rendering()
	await process_frame
	quit()
