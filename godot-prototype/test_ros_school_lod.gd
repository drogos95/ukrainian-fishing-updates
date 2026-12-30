extends SceneTree
# Deterministic simulation fixture. No save, scene, or profile is loaded.
const Schools = preload("res://ros_schools.gd")
const Fish = preload("res://river_fish.gd")
class Bed extends "res://ros_terrain.gd":
	var current_samples := 0
	func current(point: Vector2) -> Vector2:
		current_samples += 1
		return super(point)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var bed := Bed.new()
	var groups := Schools.new()
	root.add_child(groups)
	var entry := {"id":0,"depth":2.0,"avg":0.25}
	var stock := {"id":0,"x":0.5,"y":0.5,"angle":0.6,"stock":0.9}
	groups.setup(bed,[stock],[entry])
	var left := groups.groups[0]
	var right := groups.groups[2]
	var start := left.p
	for i in range(10):
		groups.step(0.1,Vector3.ZERO,Vector3.INF,false)
	# The middle group makes ten precise steps and the two distant
	# groups two each. Neither distant group becomes frozen or stranded.
	assert(bed.current_samples==14 and left.p!=start)
	for school in groups.groups:
		assert(school.depth>0 and school.depth<bed.depth(school.p))
		assert(is_same(school.q,stock) and school.q.stock==0.9)
	var bait := Vector3(right.p.x-0.5,-right.depth,right.p.y)
	groups.offer([entry],[])
	groups.watch(left,left.p)
	groups.step(0.1,Vector3.ZERO,bait,true)
	assert(right.seeking and groups.interest>0.0 and bed.current_samples==17)
	assert(groups.members[0].visible and groups.members[0].get_meta("group")==left)
	groups.splash(bait)
	groups.reserve(left)
	groups.step(0.1,Vector3.ZERO,bait,true)
	assert(not right.seeking and right.scatter>0.0 and not groups.members[0].visible)
	print("ROS_FAR_SHOAL_WAKE_PASS")
	var actor := Fish.new()
	root.add_child(actor)
	var model: Fish = groups.shoal_meshes[0]
	actor.build(0,1.0)
	var length := actor.length_m
	var width := actor.custom_aabb.size.x
	var rest: float = model.skin_material.get_shader_parameter("jaw_angle")
	actor.set_mouth(1.0)
	assert(actor.mesh==model.mesh and actor.skin_material.shader==model.skin_material.shader)
	assert(actor.skin_material!=model.skin_material and model.skin_material.get_shader_parameter("jaw_angle")==rest)
	assert(actor.skin_material.get_shader_parameter("jaw_angle")>rest)
	actor.build(0,0.125)
	assert(actor.mesh==model.mesh and is_equal_approx(actor.length_m,length*0.5))
	assert(is_equal_approx(actor.custom_aabb.size.x,width*0.5))
	print("ROS_SHARED_FISH_MODEL_PASS")
	quit()
