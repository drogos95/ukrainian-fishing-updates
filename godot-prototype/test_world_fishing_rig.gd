extends SceneTree
const Rig = preload("res://world_fishing_rig.gd")
const Native = preload("res://native_rig_3d.gd")
const FishingLineCurve = preload("res://fishing_line_curve.gd")
const AirLine = preload("res://airborne_fishing_line.gd")
const FisherSkeleton = preload("res://fisher_skeleton.gd")
var failed: bool = false

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)

# Report the worst guided span after the actual cast, wait and retrieval.
# These are measurements, not a clamp on legitimate slack.
func report_guide_shape(rig: Rig, phase: String, mode: String) -> void:
	var worst_sag: float = 0.0
	var worst_fold: float = 0.0
	var worst_arc_ratio: float = 0.0
	var budget: float = 0.0
	for i in range(rig.air_line.guide_indices.size()):
		var shape: Dictionary = rig.air_line.span_geometry(i)
		budget += float(shape["rest_m"])
		if i+1<rig.air_line.guide_indices.size():
			worst_sag = maxf(worst_sag,float(shape["sag_m"]))
			worst_fold = maxf(worst_fold,float(shape["backwards_m"]))
			worst_arc_ratio = maxf(worst_arc_ratio,float(shape["arc_m"])/maxf(0.00001,float(shape["chord_m"])))
		check(is_finite(float(shape["arc_m"])) and is_finite(float(shape["sag_m"])),"Finite physical curve at "+phase)
	check(absf(budget-rig.air_line.total_rest_m())<0.0001,"Conserved line budget at "+phase)
	print("GUIDE_SHAPE ",mode," ",phase," sag_m=",worst_sag," backwards_m=",worst_fold," arc_ratio=",worst_arc_ratio," total_rest_m=",budget)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var source := Native.new()
	root.add_child(source)
	if not source.initialize():
		push_error("Native tackle assets unavailable")
		quit(1)
		return
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	root.add_child(viewport)
	var scene := Node3D.new()
	viewport.add_child(scene)
	var camera := Camera3D.new()
	scene.add_child(camera)
	camera.position = Vector3(0,3.4,0)
	var rig := Rig.new()
	scene.add_child(rig)
	rig.setup(source,camera)
	var point := Vector3(2,0,-12)
	var buoyant: Vector3 = Rig.tackle_velocity_step(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,-0.1,0.025,0.00005,0.0025,0.055,1.0/120.0)
	check(buoyant.y>0.0,"Submerged float rises under buoyancy")
	var dense: Vector3 = Rig.tackle_velocity_step(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,-0.1,0.08,0.000016,0.004,0.025,1.0/120.0)
	check(dense.y<0.0,"Dense feeder sinks under net weight")
	var lifted: Vector3 = Rig.tackle_velocity_step(Vector3.ZERO,Vector3.UP*2.0,Vector3.ZERO,Vector3.ZERO,-0.1,0.08,0.000016,0.004,0.025,1.0/120.0)
	check(lifted.y>0.0,"Line tension can lift submerged tackle")
	check(is_equal_approx(Rig.wet_fraction(0.0,0.05),0.5),"Partial immersion at surface")
	var reach: PackedVector3Array = FisherSkeleton.solve_arm(Vector3.ZERO,Vector3(10,0,0),Vector3.DOWN)
	check(is_equal_approx(reach[0].distance_to(reach[1]),FisherSkeleton.UPPER_M) and is_equal_approx(reach[1].distance_to(reach[2]),FisherSkeleton.FOREARM_M),"IK clamps reach without stretching bones")
	check(rig.fisher.get_bone_count() == 19 and rig.fisher.get_world_3d() == camera.get_world_3d(),"Full technical skeleton shares world")
	for i in range(120):
		rig.fisher.step_reaction(Vector3(0,0,-8),1.0/120.0)
	check(rig.fisher.grip_shift.z < -0.01 and rig.fisher.grip_shift.length()<=FisherSkeleton.MAX_GRIP_SHIFT_M+0.00001,"Grip reacts to applied force")
	rig.fisher.reset_reaction()
	var still := AirLine.new()
	var windy := AirLine.new()
	var a := Vector3(0,2,0)
	var b := Vector3(4,2,0)
	still.reset(a,b)
	windy.reset(a,b)
	for i in range(120):
		still.step(a,b,Vector3.ZERO,1.0/120.0,false)
		windy.step(a,b,Vector3(0,0,5),1.0/120.0,false)
	check(still.points[8].y < 2.0,"Airborne line falls under gravity")
	check(windy.points[8].z > still.points[8].z,"Air drag responds to wind")
	check(still.points[0].is_equal_approx(a) and still.points[-1].is_equal_approx(b),"XPBD cable pins endpoints")
	for p in windy.points:
		check(p.is_finite(),"Finite airborne cable geometry")
	var loaded := AirLine.new()
	loaded.reset(a,b)
	loaded.deployed_m = 3.8
	for i in range(30):
		loaded.step(a,b,Vector3.ZERO,1.0/120.0,false)
	check(loaded.start_force_n.x > 0.0 and loaded.end_force_n.x < 0.0,"Cable transmits opposing tensile forces")
	# Exercise actual material remapping in the shared solver, not a second
	# transport implementation. The terminal material label must stay fixed.
	var transport := AirLine.new()
	var transport_a := Vector3(0,2,0)
	var transport_b := Vector3(8,2,0)
	transport.reset(transport_a,transport_b)
	var initial_budget: float = transport.deployed_m
	var initial_origin: float = transport.full_material_m[0]
	var terminal_label: float = transport.full_material_m[-1]
	transport.full_velocities[8] = Vector3(0,0,2)
	transport.deployed_m -= 1.0
	transport.step(transport_a,transport_b,Vector3.ZERO,1.0/120.0,false)
	check(absf(transport.full_material_m[0]-initial_origin-1.0)<0.00001,"Take-up transports material at spool")
	check(absf(transport.full_material_m[-1]-terminal_label)<0.00001,"Terminal material label stays fixed")
	check(absf(transport.full_velocities[7].z)>0.00001,"Material remapping carries transverse velocity")
	check(transport.full_route[-1].is_equal_approx(transport_b),"Transport preserves tackle endpoint")
	transport.deployed_m = initial_budget
	transport.step(transport_a,transport_b,Vector3.ZERO,1.0/120.0,false)
	check(absf(transport.full_material_m[0]-initial_origin)<0.00001,"Payout reverses axial material transport")
	# Routed test: move a middle guide off the chord while endpoints remain
	# fixed. This consumes free length and generates load on the same cable.
	var routed := AirLine.new()
	var path := PackedVector3Array([Vector3(-2,2,0),Vector3(-1,2,0),a])
	routed.reset_routed(path,b)
	var budget: float = routed.total_rest_m()
	path[1] = Vector3(-1,3,0)
	for i in range(60):
		routed.step_routed(path,b,Vector3.ZERO,1.0/120.0,false,false,Vector3.ZERO)
	check(is_equal_approx(routed.total_rest_m(),budget),"Guide motion does not create or destroy material")
	check(routed.free_rest_m()<routed.deployed_m and routed.start_force_n.length()>0.0,"Guide geometry consumes slack and creates tension")
	check(routed.guide_reactions_n[1].length()>0.0,"Middle guide receives cable reaction")
	check(routed.full_route.size()==(path.size()-1)*AirLine.GUIDE_SEGMENTS+AirLine.SEGMENTS+1 and routed.full_route[routed.guide_indices[1]].is_equal_approx(path[1]),"Full route contains dynamic nodes through every guide")
	var allocated: float = 0.0
	for length in routed.edge_rest_m:
		allocated += length
	check(absf(allocated-routed.total_rest_m())<0.0001,"All physical edges share one rest-length budget")
	var summed := Vector3.ZERO
	for reaction in routed.guide_reactions_n:
		summed += reaction
	check(summed.is_equal_approx(routed.assembly_force_n),"Guide and reel reactions drive assembly")
	var slack_routed := AirLine.new()
	var straight := PackedVector3Array([Vector3(-2,2,0),Vector3(-1,2,0),a])
	slack_routed.reset_routed(straight,b)
	slack_routed.deployed_m += 0.4
	for i in range(60):
		slack_routed.step_routed(straight,b,Vector3(0,0,2),1.0/120.0,false,false,Vector3.ZERO)
	for i in range(straight.size()-1):
		var middle_index: int = slack_routed.guide_indices[i]+2
		check(slack_routed.full_route[middle_index].distance_to(straight[i].lerp(straight[i+1],0.5))>0.00001,"Physical midpoint moves between every pair of contacts")
		check(slack_routed.full_route[slack_routed.guide_indices[i]].is_equal_approx(straight[i]),"Sliding guide constrains position")
	check(slack_routed.full_velocities.size()==slack_routed.full_route.size(),"One velocity per cable node")
	# A slack cable can take up material locally before the next guide moves.
	# Exercise the middle guide with an explicitly taut cable, independent
	# of the slack/wind test above.
	var taut_routed := AirLine.new()
	taut_routed.reset_routed(straight,b)
	taut_routed.deployed_m -= 0.10
	for i in range(60):
		taut_routed.step_routed(straight,b,Vector3.ZERO,1.0/120.0,false,false,Vector3.ZERO)
	var old_label: float = taut_routed.full_material_m[taut_routed.guide_indices[1]]
	var old_last: float = taut_routed.full_material_m[-1]
	taut_routed.deployed_m -= 0.10
	for i in range(30):
		taut_routed.step_routed(straight,b,Vector3.ZERO,1.0/120.0,false,false,Vector3.ZERO)
	check(taut_routed.full_material_m[taut_routed.guide_indices[1]]>old_label+0.001,"Material flows through middle guide during taut take-up")
	check(absf(taut_routed.full_material_m[-1]-old_last)<0.00001,"Terminal material label conserved during taut take-up")
	# When the bail is open, moving the endpoint must feed the distal span
	# through the intermediate contacts instead of storing elastic strain.
	var free_bail := AirLine.new()
	free_bail.reset_routed(straight,b)
	var far_b: Vector3 = b+Vector3(2,0,0)
	free_bail.step_routed(straight,far_b,Vector3.ZERO,1.0/120.0,true,false,Vector3.ZERO)
	check(free_bail.released_m>1.0 and free_bail.guide_flow_mps[1]<0.0,"Open bail supplies material through all contacts")
	check(free_bail.free_rest_m()>5.9,"Open bail supplies distal span without delayed feed")
	# Regression: with guides fixed and no spool motion, slack may persist
	# between contacts. No 1% chord-based cap or hidden length creation.
	var released := AirLine.new()
	released.reset_routed(straight,b)
	released.span_rest_m[0] += 0.12
	released.span_rest_m[-1] -= 0.12
	released.deployed_m += 0.20
	released.span_rest_m[-1] += 0.20
	released.previous_budget_m = released.total_rest_m()
	released.write_edge_lengths()
	released.publish()
	var held_length: float = released.total_rest_m()
	var previous_tick: int = released.ticks
	for i in range(120):
		released.step_routed(straight,b,Vector3.ZERO,1.0/120.0,false,false,Vector3.ZERO)
	check(absf(released.total_rest_m()-held_length)<0.00001 and released.ticks==previous_tick+120,"Stopping reel preserves material and advances dynamics")
	var sum_after_release: float = 0.0
	for length in released.span_rest_m:
		sum_after_release += length
	check(absf(sum_after_release-held_length)<0.0001,"Slip conserves total rest length")
	check(released.span_rest_m[0]>1.01,"Slack is not clamped to one percent of guide chord")
	# The same tensile constraints move a massive tackle, with no delayed
	# force update or artificial path interpolation.
	var coupled := AirLine.new()
	var coupled_a := Vector3(0,2,0)
	var coupled_b := Vector3(4,2,0)
	coupled.reset(coupled_a,coupled_b)
	coupled.deployed_m = 3.9
	coupled.step_routed(PackedVector3Array([coupled_a]),coupled_b,Vector3.ZERO,1.0/120.0,false,false,Vector3.ZERO,0.035)
	check(coupled.full_route[-1].x<coupled_b.x and coupled.terminal_correction_m.x<0.0,"Tension directly moves massive tackle: correction=%s force=%s" % [coupled.terminal_correction_m,coupled.end_force_n])
	check(coupled.full_route[-1].is_finite(),"Coupled terminal is finite")
	# A finite guide is an aperture, not a welded particle or free-floating
	# rope. The offset is physical and limited by the inner radius.
	var aperture := AirLine.new()
	aperture.configure_apertures(PackedFloat64Array([0.0,0.006]),PackedVector3Array([Vector3.ZERO,Vector3.RIGHT]))
	var aperture_path := PackedVector3Array([Vector3(-2,2,0),Vector3(0,2,0)])
	var aperture_end := Vector3(2,1.8,0.4)
	aperture.reset_routed(aperture_path,aperture_end)
	aperture.deployed_m -= 0.08
	for i in range(60):
		aperture.step_routed(aperture_path,aperture_end,Vector3(0,0,2),1.0/120.0,false,false,Vector3.ZERO)
	check(aperture.contact_inside(1,aperture_path[1]),"Line stays within finite guide aperture")
	check(aperture.full_route[aperture.guide_indices[1]].distance_to(aperture_path[1])>0.0001,"Physical crossing is not welded to guide center")
	check(aperture.full_route[aperture.guide_indices[1]].distance_to(aperture_path[1])<=0.006,"Guide motion is millimetric, not artificial sag")
	# A stationary open bail must not dispense extra length just because
	# the coarse numerical mesh has a transient lateral kink.
	var kink := AirLine.new()
	kink.reset(Vector3(0,2,0),Vector3(4,2,0))
	kink.full_route[8] += Vector3(0,0,0.5)
	var kink_budget: float = kink.total_rest_m()
	kink.step(Vector3(0,2,0),Vector3(4,2,0),Vector3.ZERO,1.0/120.0,true)
	check(absf(kink.total_rest_m()-kink_budget)<0.000001,"Open bail does not feed numerical kink")
	check(absf(kink.bending_rigidity_nm2()-kink.modulus_pa*PI*pow(kink.diameter_m,4.0)/64.0)<0.000000000001,"Bending stiffness derives from line diameter and modulus")
	# Controlled physical reference: 0.3 mm monofilament in still air,
	# 0.4 m spans, about 0.5 N of tension. A folded chain under that
	# load is not a plausible equilibrium. Compare sag to the small-sag
	# string approximation w*L^2/(8*T); allow numerical tolerance.
	var reference := AirLine.new()
	var reference_path := PackedVector3Array([Vector3(0,2,0),Vector3(0.4,2,0),Vector3(0.8,2,0)])
	var reference_end := Vector3(1.2,2,0)
	reference.reset_routed(reference_path,reference_end)
	var ea: float = reference.modulus_pa*PI*pow(reference.diameter_m,2.0)*0.25
	var reference_length: float = 1.2/(1.0+0.5/ea)
	reference.deployed_m = reference_length-reference.guide_reference_m
	for i in range(180):
		reference.step_routed(reference_path,reference_end,Vector3.ZERO,1.0/120.0,false,false,Vector3.ZERO)
	for i in range(reference_path.size()):
		var shape: Dictionary = reference.span_geometry(i)
		var tension: float = float(shape["min_tension_n"])
		var weight_per_m: float = reference.density_kgm3*PI*pow(reference.diameter_m,2.0)*0.25*9.80665
		var predicted_sag: float = weight_per_m*pow(float(shape["chord_m"]),2.0)/(8.0*maxf(tension,0.00001))
		check(tension>0.1,"Controlled taut line retains tension: %s" % str(shape))
		var constitutive: float = ea*(AirLine.path_length(reference.full_route)/reference.total_rest_m()-1.0)
		check(absf(tension-constitutive)<0.01,"Short taut force follows EA times solved strain")
		check(float(shape["backwards_m"])<0.0001 and float(shape["sag_m"])<maxf(0.002,4.0*predicted_sag),"Controlled taut line has no large folds: %s" % str(shape))
	# Material motion is not mesh motion: a straight, generously slack
	# stationary span with gravity canceled by neutral buoyancy must not
	# jump longitudinally when its material labels change.
	var remesh := AirLine.new()
	remesh.density_kgm3 = 1000.0
	var remesh_a := Vector3(0,-2,0)
	var remesh_b := Vector3(4,-2,0)
	remesh.reset(remesh_a,remesh_b)
	remesh.deployed_m += 2.0
	var old_middle: Vector3 = remesh.full_route[8]
	remesh.step(remesh_a,remesh_b,Vector3.ZERO,1.0/120.0,false,true,Vector3.ZERO)
	check(remesh.full_route[8].distance_to(old_middle)<0.00001,"Material label change alone cannot displace spatial mesh")
	# The axial equilibrium conserves rest length and transmits uniform
	# strain through ideal contacts in a globally taut short cable.
	var equilibrium := AirLine.new()
	equilibrium.reset_routed(reference_path,reference_end)
	equilibrium.deployed_m = reference_length-equilibrium.guide_reference_m
	equilibrium.apply_spool_boundary()
	equilibrium.slide_material(reference_path,reference_end,1.0/120.0)
	var equilibrium_sum: float = 0.0
	for length in equilibrium.span_rest_m:
		equilibrium_sum += length
		check(absf(length-reference_length/3.0)<0.00001,"Frictionless taut spans share axial strain")
	check(absf(equilibrium_sum-reference_length)<0.00001,"Axial equilibrium conserves material")
	# A numerical energy step must dissipate its objective, not invent
	# compression forces or hidden changes of material length.
	var energy_test := AirLine.new()
	energy_test.reset(Vector3(0,2,0),Vector3(0.4,2,0))
	energy_test.deployed_m = 0.39
	energy_test.apply_spool_boundary()
	energy_test.write_edge_lengths()
	energy_test.full_route[8] += Vector3(0,0,0.01)
	var prediction: PackedVector3Array = energy_test.full_route.duplicate()
	var masses := PackedFloat64Array()
	masses.resize(prediction.size())
	masses.fill(100000.0)
	masses[0] = 0.0
	masses[-1] = 0.0
	var energy_area: float = PI*pow(energy_test.diameter_m,2.0)*0.25
	var energy_ea: float = energy_area*energy_test.modulus_pa
	var energy_before: float = energy_test.cable_energy(prediction,prediction,masses,energy_ea,1.0/120.0,true)
	var forces: PackedFloat64Array = energy_test.solve_cable_energy(prediction,masses,energy_test.guide_path,energy_area,1.0/120.0,-INF,true)
	check(energy_test.cable_energy(energy_test.full_route,prediction,masses,energy_ea,1.0/120.0,true)<=energy_before+0.00000001,"Implicit energy step is non-increasing")
	for force in forces:
		check(force>=0.0 and is_finite(force),"Cable cannot push in compression")
	var before_medium: int = loaded.ticks
	loaded.step(a,b,Vector3.ZERO,1.0/120.0,false,true,Vector3(0.1,0,0))
	check(loaded.ticks == before_medium+1,"Medium change does not reset particles")
	var slack_curve: PackedVector3Array = FishingLineCurve.solve(Vector3(0,1,0),Vector3(4,1,0),5.0)
	check(slack_curve.size() == FishingLineCurve.SEGMENTS+1 and absf(FishingLineCurve.polyline_length(slack_curve)-5.0) < 0.0001,"Slack curve preserves deployed length")
	check(slack_curve[0].is_equal_approx(Vector3(0,1,0)) and slack_curve[-1].is_equal_approx(Vector3(4,1,0)) and slack_curve[10].y < 1.0,"Slack curve sags between fixed endpoints")
	check(FishingLineCurve.submerged_length(slack_curve) > 0.0,"Sagged line intersects water")
	var taut: PackedVector3Array = FishingLineCurve.solve(Vector3.ZERO,Vector3(4,0,0),3.9)
	check(taut.size() == 2 and is_equal_approx(FishingLineCurve.polyline_length(taut),4.0),"Infeasible cable length stays connected")
	var vertical: PackedVector3Array = FishingLineCurve.solve(Vector3.ZERO,Vector3(0,2,0),3.0)
	check(absf(FishingLineCurve.polyline_length(vertical)-3.0) < 0.0001,"Vertical slack degeneracy")
	check(is_equal_approx(FishingLineCurve.submerged_length(PackedVector3Array([Vector3(0,1,0),Vector3(0,-1,0)])),1.0),"Water plane clipping")
	check(is_equal_approx(FishingLineCurve.mass_kg(10.0,0.001,1000.0),PI*0.0025),"Line mass in kg")
	var damped: Vector3 = Rig.surface_velocity_step(Vector3(2,0,0),Vector3.ZERO,Vector3.ZERO,0.08,0.006,0.1)
	check(damped.x > 0.0 and damped.x < 2.0,"Water drag dissipates speed")
	var carried: Vector3 = Rig.surface_velocity_step(Vector3.ZERO,Vector3.ZERO,Vector3(0.2,0,0),0.08,0.006,0.1)
	check(carried.x > 0.0 and carried.x < 0.2,"Current carries unloaded tackle")
	for spec in [["float",0],["spin",0],["feeder",0]]:
		var mode: String = spec[0]
		var index: int = spec[1]
		if not rig.sync(mode,index,0,false,Vector3.ZERO,0.0):
			push_error("Shared world tackle failed to equip")
			quit(1)
			return
		check(rig.rod.get_world_3d() == camera.get_world_3d() and rig.reel.get_world_3d() == camera.get_world_3d(), "Imported tackle shares river world")
		check(rig.assembly.global_position.is_equal_approx(rig.fisher.wrist_world("right")),"Rod grip is bound to wrist")
		for side in ["right","left"]:
			var shoulder: Vector3 = rig.fisher.joint_world(side+"_upper_arm")
			var elbow: Vector3 = rig.fisher.joint_world(side+"_forearm")
			var wrist: Vector3 = rig.fisher.wrist_world(side)
			check(absf(shoulder.distance_to(elbow)-FisherSkeleton.UPPER_M)<0.0001 and absf(elbow.distance_to(wrist)-FisherSkeleton.FOREARM_M)<0.0001,"Arm proportions retained")
		check(rig.sync(mode,index,0,true,point,0.0) and rig.winding_up and not rig.airborne,"Cast starts with held tackle and windup")
		var initial_wrist: Vector3 = rig.fisher.wrist_world("right")
		var initial_axis: Vector3 = rig.assembly.global_basis.x
		var peak_energy: float = 0.0
		for i in range(Rig.BACK_STEPS):
			rig.advance_flight(1.0/120.0)
			peak_energy = maxf(peak_energy,rig.swing_energy_j)
		check(rig.winding_up and rig.assembly.global_basis.x.distance_to(initial_axis)>0.2,"Backswing rotates blank before release")
		check(rig.fisher.wrist_world("right").distance_to(initial_wrist)>0.001 and rig.assembly.global_position.is_equal_approx(rig.fisher.wrist_world("right")),"Backswing moves skeletal grip")
		for i in range(Rig.FORWARD_STEPS):
			rig.advance_flight(1.0/120.0)
			peak_energy = maxf(peak_energy,rig.swing_energy_j)
		check(rig.airborne and not rig.winding_up and peak_energy>0.000001,"Inertia loads blank and cast releases")
		check(rig.marker.global_position.is_equal_approx(rig.launch) and rig.air_line.points[-1].is_equal_approx(rig.launch),"Release preserves held tackle endpoint")
		check(rig.air_line.ticks == Rig.BACK_STEPS+Rig.FORWARD_STEPS,"Cable persists through windup and release")
		var minimum_time: float = Rig.assisted_flight_time(rig.launch,point,0.0,rig.cast_mass_kg)
		check(rig.flight_time <= minimum_time+0.00001,"Elastic energy contributes to assisted launch")
		var baseline: Vector3 = Rig.launch_velocity(rig.launch,point,minimum_time)
		var added_energy: float = 0.5*rig.cast_mass_kg*(rig.velocity.length_squared()-baseline.length_squared())
		check(absf(added_energy-rig.swing_energy_j)<0.001,"Assisted launch energy budget")
		check(rig.bail_open and rig.rendered_line_route.size() == rig.guides.size()*AirLine.GUIDE_SEGMENTS+1+AirLine.SEGMENTS,"Open-bail cast has complete route")
		check(rig.rendered_line_route[0].is_equal_approx(rig.spool_exit_world()) and rig.air_line.contact_inside(1,rig.guide_world(rig.guides.front())),"Spool to first guide during flight")
		check(rig.rendered_line_route[0].distance_to(rig.rendered_line_route[1]) > 0.001,"First line segment is nonzero")
		check(rig.spool_exit_world().distance_to(rig.roller_exit_world()) > 0.001,"Distinct open and closed exits")
		var duration: float = rig.flight_time
		var middle: Vector3 = Rig.flight_position(rig.launch,rig.velocity,duration/2.0)
		check(middle.y > lerpf(rig.launch.y,point.y,0.5),"Gravity arc above chord")
		check(Rig.flight_position(rig.launch,rig.velocity,duration).is_equal_approx(point),"Analytic arrival")
		for i in range(ceili(duration*60.0)+2):
			var old_payout: float = rig.air_line.deployed_m
			rig.advance_flight(1.0/60.0)
			check(rig.air_line.deployed_m >= old_payout,"Open spool does not rewind during flight")
		check(rig.air_line.released_m > 0.0 and is_equal_approx(rig.load_model.line_length_m,rig.air_line.deployed_m),"Cast payout preserved at water arrival")
		check(not rig.airborne and rig.marker.global_position.is_equal_approx(point),"Exact water arrival")
		check(not rig.bail_open and rig.rendered_line_route[0].is_equal_approx(rig.roller_exit_world()),"Closed bail routes through roller")
		check(rig.rendered_line_route[-1].is_equal_approx(rig.marker.global_position),"Route reaches tackle")
		for j in range(rig.guides.size()):
			check(rig.air_line.contact_inside(j+1,rig.guide_world(rig.guides[j])),"Route includes each guide in order")
		check(rig.line_mesh.get_surface_count() == 1 and rig.marker.get_world_3d() == camera.get_world_3d(),"World line and marker")
		check(rig.float_body.visible == (mode == "float") and rig.lure.visible == (mode != "float"),"Method-specific marker")
		check(rig.air_line.ticks > Rig.BACK_STEPS+Rig.FORWARD_STEPS and rig.free_line_points == rig.air_line.points,"Water entry preserves simulated particles")
		check(rig.free_line_mass_kg > 0.0 and is_finite(rig.line_length_residual_m),"Landed line mass and measured arc length")
		check(rig.surface_velocity_mps.length()>0.0 and rig.surface_velocity_mps.y<0.0,"Impact retains three dimensional momentum")
		report_guide_shape(rig,"landing",mode)
		var initial_length: float = rig.load_model.line_length_m
		print("LANDING ",mode," length=",rig.air_line.total_rest_m()," arc=",AirLine.path_length(rig.air_line.full_route)," tension=",rig.air_line.peak_tension_n," velocity=",rig.surface_velocity_mps)
		for i in range(60):
			rig.advance_load(1.0/60.0,false)
		check(rig.marker.global_position.is_finite() and rig.marker.global_position.y >= -rig.bottom_depth_m,"Water motion finite and above provisional bed")
		if mode != "float":
			check(rig.marker.global_position.y<0.0,"Dense tackle enters water: %s y=%s velocity=%s tension=%s length=%s arc=%s broken=%s" % [mode,rig.marker.global_position.y,rig.surface_velocity_mps,rig.load_model.tension_n,rig.air_line.total_rest_m(),AirLine.path_length(rig.air_line.full_route),rig.load_model.broken])
		report_guide_shape(rig,"settled",mode)
		var wet_ticks: int = rig.air_line.ticks
		var wound_before: float = rig.load_model.wound_m
		var payout_before: float = rig.load_model.paid_out_m
		var length_before_wind: float = rig.load_model.line_length_m
		var material_before: float = rig.route_material_m[0]
		var far_material_before: float = rig.route_material_m[-1]
		for i in range(120):
			rig.advance_load(1.0/120.0,true)
		check(rig.load_model.wound_m > wound_before and rig.air_line.ticks > wet_ticks,"Measured take-up uses same cable")
		check(is_equal_approx(rig.load_model.line_length_m,length_before_wind-(rig.load_model.wound_m-wound_before)+(rig.load_model.paid_out_m-payout_before)),"Line length conservation")
		check(is_finite(rig.load_model.tension_n) and rig.load_model.tension_n>=0.0,"Constraint tension finite and nonnegative")
		check(absf(rig.route_material_m[0]-material_before-(length_before_wind-rig.air_line.deployed_m))<0.0001,"Actual reel transport reaches free line")
		check(absf(rig.route_material_m[-1]-far_material_before)<0.0001,"Tackle keeps same material coordinate")
		check(rig.air_line.contact_inside(rig.air_line.guide_indices.size()-1,rig.tip_world()),"Solver starts at current bent guide, not previous frame")
		check(rig.rendered_line_route == rig.air_line.full_route,"Renderer uses complete physical route")
		check(rig.assembly.global_position.is_equal_approx(rig.fisher.wrist_world("right")),"Rod and wrist stay attached")
		check(rig.marker.global_position.is_finite() and rig.marker.global_position.y>=-rig.bottom_depth_m,"Retrieved endpoint remains finite above bed")
		report_guide_shape(rig,"retrieved",mode)
		var fast_position: Vector3 = rig.marker.global_position
		var fast_length: float = rig.load_model.line_length_m
		rig.reset_cast()
		rig.sync(mode,index,0,true,point,0.0)
		for i in range(ceili(float(Rig.BACK_STEPS+Rig.FORWARD_STEPS)/4.0)):
			rig.advance_flight(1.0/30.0)
		for i in range(ceili(rig.flight_time*30.0)+2):
			rig.advance_flight(1.0/30.0)
		check(absf(rig.load_model.line_length_m-initial_length)<0.0001,"Cast payout independent of FPS")
		for i in range(30):
			rig.advance_load(1.0/30.0,false)
		for i in range(30):
			rig.advance_load(1.0/30.0,true)
		check(rig.marker.global_position.distance_to(fast_position) < 0.0001 and absf(rig.load_model.line_length_m-fast_length) < 0.0001,"Coupled retrieval independent of frame rate")
		check(rig.rotor_angle > 0.0 and rig.rod_materials.size() > 0,"Reel and blank receive physical outputs")
		check(rig.rendered_line_route[0].is_equal_approx(rig.roller_exit_world()) and rig.air_line.contact_inside(1,rig.guide_world(rig.guides.front())),"Winding keeps roller and first guide connected")
		check(rig.tip_world().is_finite() and rig.air_line.points[-1].is_equal_approx(rig.marker.global_position),"Cable remains connected after retrieval")
		rig.reset_cast()
		check(is_zero_approx(rig.tip_shift_m) and is_zero_approx(rig.rotor_angle),"Idle resets physical pose")
		check(rig.fisher.grip_shift.is_zero_approx(),"Reset clears grip reaction")
		check(rig.free_line_points.is_empty() and is_zero_approx(rig.free_line_mass_kg),"Idle releases cable cache")
		check(not rig.marker.visible and not rig.line_instance.visible and not rig.cast_started and not rig.winding_up,"Idle hides cast geometry")
	# Cover all six reel models; each must have a finite, distinct spool lip
	# and animated roller anchor in the actual shared scene.
	for reel_index in range(6):
		if not rig.sync("float",0,reel_index,false,Vector3.ZERO,0.0):
			check(false,"Reel variant equips")
			continue
		var lip: Vector3 = rig.spool_exit_world()
		var roller: Vector3 = rig.roller_exit_world()
		check(lip.is_finite() and roller.is_finite() and lip.distance_to(roller)>0.001,"Valid distinct exits for reel variant")
		check(roller.distance_to(rig.guide_world(rig.guides.front()))>0.001,"Reel variant has first guide segment")
	if not failed:
		print("SHARED_FISHING_WORLD_PASS")
	quit(1 if failed else 0)
