extends SceneTree

const River = preload("res://river_scene.gd")
const Wildlife = preload("res://ros_wildlife.gd")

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
	assert(river.verify_geometry())
	var life := river.wildlife
	assert(life._birds.get_parent()==river.world and life._bugs.get_parent()==river.world)
	# Dummy renderer cannot read a MultiMesh transform back. Verify the
	# same world-space transforms sent to the GPU across multiple loops.
	for i in range(Wildlife.BIRDS):
		for tick in range(900):
			var t := tick*0.05
			var pose := Wildlife.flight(river.terrain,t,i)
			var point := pose.origin
			assert(pose.is_finite() and point.y>0.75)
			assert(point.z<river.terrain.near_z(point.x) and point.z>river.terrain.far_z(point.x))
			var travel := Wildlife.flight(river.terrain,t+0.01,i).origin-point
			assert(travel.normalized().dot(-pose.basis.z)>0.98)
	river.update_view(true)
	var nodes := river.world.get_child_count()
	river._process(0.2)
	assert(life._birds.visible and life._bugs.visible and nodes==river.world.get_child_count())
	river.weather.select(3)
	river._process(0.2)
	assert(not life._birds.visible and life._bugs.visible)
	assert(life._bugs.material_override.get_shader_parameter("dusk")==1.0)
	river.weather.select(4)
	river._process(0.2)
	assert(not life._birds.visible and not life._bugs.visible)
	river.set_quality(1)
	river.weather.select(0)
	river._process(0.2)
	assert(life._birds.visible and not life._bugs.visible)
	assert(life._birds.multimesh.visible_instance_count==3)
	river.set_quality(3)
	river._process(0.2)
	assert(life._birds.visible and life._bugs.visible)
	assert(life._birds.multimesh.visible_instance_count==Wildlife.BIRDS)
	var last_time := life._t
	river.update_view(false)
	river._process(0.2)
	assert(last_time==life._t)
	print("ROS_WILDLIFE_PASS")
	quit()
