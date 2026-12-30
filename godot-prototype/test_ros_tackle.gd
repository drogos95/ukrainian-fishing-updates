extends SceneTree
# No user data, store, or random progression is needed for this test.
const Rig = preload("res://world_fishing_rig.gd")
const Fish = preload("res://hooked_catch.gd")
const FloatModel = preload("res://ros_bobber.gd")
const Net = preload("res://ros_landing_net.gd")
const DT := Rig.Physics.STEP
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var model := Rig.Physics.new()
	model.drag_n = 10.0
	var unloaded := model.retrieve_rate(0.025,5.0,1.0)
	model.tension_n = 9.8
	check(model.clutch_payout_m(DT)==0.0 and not model.clutch_open,"Static drag holds below threshold")
	model.tension_n = 10.2
	check(model.clutch_payout_m(DT)>0.0 and model.clutch_open,"Static breakaway opens the clutch")
	check(model.retrieve_rate(0.025,5.0,1.0)<unloaded,"A loaded handle winds slower")
	model.tension_n = 9.8
	check(model.clutch_payout_m(DT)>0.0 and model.clutch_open,"Lower kinetic friction continues to pay out")
	model.tension_n = 8.2
	check(model.clutch_payout_m(DT)==0.0 and not model.clutch_open,"Clutch closes at low tension")
	for direction: Vector3 in [Vector3.UP,Vector3.DOWN,Vector3.FORWARD]:
		var arc := 0.0
		var prior := Vector3.ZERO
		for i in range(1,201):
			var point := Rig.bent_point(Vector3(i*0.01,0,0),2.0,direction,0.2)
			arc += point.distance_to(prior)
			prior = point
		check(absf(arc-2.0)<0.0001,"Bent blank arc length within 0.1 mm at 10% deflection")
	var body := MeshInstance3D.new()
	var stem := MeshInstance3D.new()
	root.add_child(body)
	root.add_child(stem)
	var bobber := FloatModel.new()
	var first := 0.0
	for i in range(7):
		bobber.select(i,body,stem)
		if i==0:
			first = bobber.sensitivity
		if i==5:
			check(bobber.sensitivity<first,"Heavy sea float is less sensitive than the feather float")
		check((stem.mesh.surface_get_material(0) as StandardMaterial3D).emission_enabled==(i==6),"Only glow float emits light")
		for tick in range(120):
			bobber.step(Vector3(4.0,0,-2.0),Vector3.ZERO,Vector3.RIGHT*0.52,Vector3.ZERO,DT)
		check(bobber.tilt.x < -0.1 and bobber.tilt.length()<0.7,"Bobber tilts in the current")
		bobber.pose(body,stem,Vector3.FORWARD,Vector3.UP+bobber.tilt)
		check(body.global_transform==stem.global_transform and body.global_position==Vector3.FORWARD,"Float body and stem never separate")
	var pike := Fish.new({"id":7,"pull":1.8},1.0,0.0)
	var carp := Fish.new({"id":3,"pull":1.4},1.0,0.0)
	for i in range(80):
		for fish: Fish in [pike,carp]:
			fish.step_velocity(Vector3.FORWARD*4.0,Vector3.UP,Vector3.ZERO,Vector3.ZERO,Vector3.BACK*6.0,0.025,0.00005,0.0025,2.0,DT)
	check(not pike.sprinting and carp.sprinting,"Predator dash ends before the sustained carp run")
	for tick in range(1200):
		carp.step_velocity(Vector3.FORWARD*4.0,Vector3.UP,Vector3.ZERO,Vector3.ZERO,Vector3.BACK*7.0,0.025,0.00005,0.0025,2.0,DT)
	check(carp.dash_count>0 and carp.stamina<0.27 and not carp.sprinting,"Fatigue inhibits repeated dashes")
	var tired := carp.stamina
	for tick in range(150):
		carp.step_velocity(Vector3.FORWARD*4.0,Vector3.UP,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,0.025,0.00005,0.0025,2.0,DT)
	check(carp.stamina>tired,"Slack allows recovery")
	carp.step_net(true,false,DT)
	check(not carp.netting,"Cannot net fish out of reach")
	carp.step_net(true,true,DT)
	check(carp.netting and not carp.landed,"Entering the rim is not yet a landing")
	carp.step_net(false,false,DT)
	check(not carp.netting and not carp.landed,"A fish can escape the opening scoop")
	var net := Net.new()
	root.add_child(net)
	net.initialize()
	var wrist := Vector3(-0.15,1.23,0.0)
	var mouth := Vector3(0.1,-0.05,-2.0)
	var low := INF
	for tick in range(125):
		carp.step_net(tick==0,true,DT)
		net.place(wrist,mouth,0.55,carp.scoop_s/Fish.SCOOP_S)
		low = minf(low,net.head.global_position.y)
		var axis := net.shaft.global_basis.y.normalized()
		check((net.shaft.to_global(Vector3.DOWN*0.5)+axis*0.16).distance_to(wrist)<0.0001,"Handle passes through the supporting wrist")
		var socket := net.head.to_global(Vector3.BACK*Net.LENGTH)
		check(net.shaft.to_global(Vector3.UP*0.5).distance_to(socket)<0.0001,"Handle and net rim remain joined")
	check(carp.landed and low<mouth.y and net.head.global_position.y>mouth.y,"Lift follows the scoop")
	if failures==0:
		print("ROS_TACKLE_AND_LANDING_PASS")
	quit(0 if failures==0 else 1)
