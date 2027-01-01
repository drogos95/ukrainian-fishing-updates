extends SceneTree
# Replay the trunk obstruction seen on the first path to the right of
# the Ros landing. Keep the original eye pose independent of the boom.
const River := preload("res://river_scene.gd")
const DT := 1.0/30.0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var river := River.new()
	root.add_child(river)
	var spot: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/locations.json"))[0]
	var poly := PackedVector2Array()
	for p in spot.poly:
		poly.append(Vector2(p[0],p[1]))
	assert(river.initialize(poly,Vector2(spot.width,spot.height)))
	assert(river.begin_walk())
	river.look_walk(Vector2(0,river.camera.rotation.x))
	for i in 228:
		assert(river.move_walk(Vector2.RIGHT,DT))
	assert(river.move_walk(Vector2.RIGHT,DT*0.25))
	assert(river.set_third_person(true))
	var previous := river.follow_camera.position
	var peak := 0.0
	var closest := INF
	for i in 180:
		assert(river.move_walk(Vector2(0,-1),DT))
		var eye := river.camera.position
		var lens := river.follow_camera.position
		peak = maxf(peak,lens.distance_to(previous))
		previous = lens
		assert(lens.y>river.ground_height_at(Vector2(lens.x,lens.z))+0.7)
		assert(lens.distance_to(eye)>0.5)
		# Both halves of the leaning trunk must remain clear of the lens
		# and of the sightline to the angler across the whole approach.
		for stem in river._follow_stems:
			if stem.base.distance_squared_to(eye)>49.0:
				continue
			for end in [stem.base,stem.tip]:
				var pair := Geometry3D.get_closest_points_between_segments(lens,eye,stem.fork,end)
				var radius := stem.clearance-0.26
				closest = minf(closest,pair[0].distance_to(pair[1])-radius)
		if i in [75,85,87]:
			var uv := river.follow_camera.unproject_position(eye)/Vector2(river.view.size)
			assert(Rect2(0.12,0.12,0.76,0.76).has_point(uv))
	assert(absf(river.camera.position.x-12.1733)<0.01)
	assert(absf(river.camera.position.z-9.6)<0.01)
	assert(closest<INF and closest>0.16 and peak<0.23)
	assert(river.follow_camera.position.distance_to(river.camera.position)>4.4)
	var stop := river.camera.transform
	assert(river.set_third_person(false))
	assert(river.camera.transform.is_equal_approx(stop))
	print("ROS_FOLLOW_PASS peak_step_m=",peak," clear_m=",closest)
	quit()
