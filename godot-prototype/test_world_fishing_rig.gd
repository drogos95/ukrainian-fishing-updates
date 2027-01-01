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
	# The current can fold the last metres of line back toward the player.
	# Keep these particles in the solver and lose the glare on the water.
	var eye := Vector3(12.17,1.7,-1.81)
	var film := Vector3(13.1,0.01,-6.2)
	check(rig.line_material.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA and rig.line_material.vertex_color_use_as_albedo,"Per-vertex filament coverage enabled")
	check(Rig.line_coverage(film,eye)<0.02 and Rig.line_coverage(film+Vector3.UP,eye)>0.2,"Surface slack fades without hiding the aerial span")
	check(Rig.line_coverage(Vector3(12.85,0.416,-6.3),eye)<0.08,"No bright loop at the short cast's projected low point")
	check(Rig.line_coverage(film+Vector3.DOWN,eye)==0 and Rig.line_coverage(film+Vector3.DOWN,Vector3.DOWN)>0.2,"Submerged line visible in dive view")
	check(rig.angler==null,"First person does not allocate a character surface")
	rig.show_angler(true)
	var body: MeshInstance3D = rig.angler
	check(body.skin.get_bind_count()==rig.fisher.get_bone_count(),"Every joint has a skin bind")
	check(body.mesh.get_surface_count()==1 and body.mesh.get_aabb().size.y>1.7,"One human-scale character surface")
	rig.show_angler(false)
	check(not body.visible,"First person hides the body")
	rig.show_angler(true)
	check(body==rig.angler and body.visible,"Camera changes reuse the same mesh")
	print("ANGLER_SKIN_PASS ",body.mesh.surface_get_array_len(0)," vertices")
	# Check every imported rod's actual liner geometry, including the old
	# manifest fallback. An inner lip is not the aperture centre.
	for mode in source.manifest["rods"]:
		for entry in source.manifest["rods"][mode]:
			var exact: Array = Rig.read_guide_apertures(entry)
			var legacy: Dictionary = entry.duplicate(true)
			legacy.erase("apertures")
			var reconstructed: Array = Rig.read_guide_apertures(legacy)
			check(exact.size()==entry["guides"].size(),"Every ring has physical aperture metadata")
			for g in range(exact.size()):
				var center: Vector3 = exact[g]["center"]
				var lip: Vector3 = Native.v3(entry["guides"][g])
				var inner: float = float(exact[g]["inner"])
				check(inner>0.0 and absf(center.distance_to(lip)-(inner-0.0004))<0.000001,"Guide centre agrees with original ceramic lip")
				check(center.distance_to(reconstructed[g]["center"])<0.000001 and absf(inner-float(reconstructed[g]["inner"]))<0.000001,"Old manifest reconstructs identical aperture")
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
	# Real travel drives gait; support foot remains anchored while the
	# opposite foot lifts. Fixed-length legs and attached rod are retained.
	var initial_camera: Transform3D = camera.transform
	check(rig.sync("float",0,0,false,Vector3.ZERO,0.0,false,true),"Walking rig initializes")
	var stance: Vector3 = rig.fisher.gait_feet["left"]
	var initial_grip: Vector3 = rig.assembly.global_position-camera.global_position
	var max_lift: float = 0.0
	var max_grip_change: float = 0.0
	for i in range(24):
		camera.position.z -= 0.012
		rig.sync("float",0,0,false,Vector3.ZERO,1.0/120.0,false,true)
		max_lift = maxf(max_lift,Vector3(rig.fisher.gait_feet["right"]).y-stance.y)
		max_grip_change = maxf(max_grip_change,(rig.assembly.global_position-camera.global_position).distance_to(initial_grip))
		check(Vector3(rig.fisher.gait_feet["left"]).distance_to(stance)<0.00001,"Stance anchor remains fixed in world")
		for side in ["right","left"]:
			var hip: Vector3 = rig.fisher.joint_world(side+"_thigh")
			var knee: Vector3 = rig.fisher.joint_world(side+"_shin")
			var ankle: Vector3 = rig.fisher.joint_world(side+"_foot")
			check(absf(hip.distance_to(knee)-FisherSkeleton.THIGH_M)<0.0001 and absf(knee.distance_to(ankle)-FisherSkeleton.SHIN_M)<0.0001,"Walking preserves leg lengths")
		check(rig.assembly.global_position.distance_to(rig.fisher.wrist_world("right"))<0.0001,"Walking rod remains attached to grip")
	check(max_lift>0.04 and max_grip_change>0.01,"Travel moves foot and carried rod")
	for i in range(60):
		rig.sync("float",0,0,false,Vector3.ZERO,1.0/120.0,false,true)
	check(rig.fisher.gait_blend<0.0001 and rig.fisher.gait_phase==0.0,"Stationary gait settles")
	camera.transform = initial_camera
	rig.sync("float",0,0,false,Vector3.ZERO,0.0)
	check(not rig.fisher.gait_active,"Fishing restores standing pose")
	print("FISHER_GAIT_PASS")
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
	# Longitudinal compliance must not depend on the number of light nodes.
	var expected_n: float = loaded.modulus_pa*Rig.Physics.area_m2(loaded.diameter_m)*(a.distance_to(b)/loaded.total_rest_m()-1.0)
	for force in loaded.edge_tension_n:
		check(absf(force-expected_n)<expected_n*0.01,"Steady taut line carries EA strain at every edge")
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
	var old_label: float = slack_routed.full_material_m[slack_routed.guide_indices[1]]
	slack_routed.deployed_m -= 0.1
	slack_routed.step_routed(straight,b,Vector3.ZERO,1.0/120.0,false,false,Vector3.ZERO)
	check(slack_routed.full_material_m[slack_routed.guide_indices[1]]>old_label,"Material flows through middle guide during take-up")
	# A moving roller is a spatial boundary of the cable, not an angular
	# animation. Opposite rotor motion must produce opposite lateral
	# response beyond the first guide while preserving the same material.
	var positive := AirLine.new()
	var negative := AirLine.new()
	var motion_path := PackedVector3Array([Vector3(0,2,0),Vector3(0.2,2,0),Vector3(0.45,2,0)])
	var motion_end := Vector3(0.9,2,0)
	var radii := PackedFloat64Array([0.0,0.006,0.003])
	var normals := PackedVector3Array([Vector3.ZERO,Vector3.RIGHT,Vector3.RIGHT])
	positive.configure_guides(radii,normals)
	negative.configure_guides(radii,normals)
	positive.reset_routed(motion_path,motion_end)
	negative.reset_routed(motion_path,motion_end)
	positive.deployed_m -= 0.08
	negative.deployed_m -= 0.08
	var downstream_motion: float = 0.0
	for i in range(120):
		var phase: float = float(i)*TAU/120.0
		var plus: PackedVector3Array = motion_path.duplicate()
		var minus: PackedVector3Array = motion_path.duplicate()
		plus[0] += Vector3(0,0.025*cos(phase),0.025*sin(phase))
		minus[0] += Vector3(0,0.025*cos(phase),-0.025*sin(phase))
		positive.step_routed(plus,motion_end,Vector3.ZERO,1.0/120.0,false,false,Vector3.ZERO)
		negative.step_routed(minus,motion_end,Vector3.ZERO,1.0/120.0,false,false,Vector3.ZERO)
		for g in range(1,motion_path.size()):
			check(positive.guide_contact_valid(g,motion_path[g]),"Moving cable remains within guide aperture")
		var index: int = positive.guide_indices[1]+2
		downstream_motion = maxf(downstream_motion,absf(positive.full_route[index].z-negative.full_route[index].z))
	check(downstream_motion>0.00001,"Rotor movement transfers through the first guide into the same spatial cable")
	check(absf(positive.total_rest_m()-negative.total_rest_m())<0.000001,"Rotor movement does not manufacture line length")
	print("ROTOR_TRANSFER_M ",downstream_motion)
	# A short guided span must use the actual crossing separation,
	# not the centre-to-centre length. Opposite lateral offsets can
	# alter the geometry appreciably on the last, shortest interval.
	var crossing_test := AirLine.new()
	var short_path := PackedVector3Array([Vector3(0,2,0),Vector3(0.12,2,0),Vector3(0.18,2.004,0)])
	var short_end := Vector3(1.2,2,0)
	crossing_test.reset_routed(short_path,short_end)
	var shifted := short_path.duplicate()
	shifted[1].y += 0.002
	shifted[2].y -= 0.002
	var short_budget: float = crossing_test.total_rest_m()
	crossing_test.allocate_rest_lengths(short_end,shifted)
	var chord: float = shifted[1].distance_to(shifted[2])
	var span_length: float = 0.0
	var summed_length: float = 0.0
	for j in range(crossing_test.edge_rest_m.size()):
		var rest: float = crossing_test.edge_rest_m[j]
		summed_length += rest
		if j>=crossing_test.guide_indices[1] and j<crossing_test.guide_indices[2]:
			span_length += rest
	check(span_length<=chord*1.01+0.0000001,"Short final span budget follows actual contact geometry")
	check(absf(summed_length-short_budget)<0.000001,"Moving contact length allocation conserves material")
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
		var initial_chest: Vector3 = rig.fisher.joint_world("chest")
		var initial_pelvis: Vector3 = rig.fisher.joint_world("pelvis")
		var peak_energy: float = 0.0
		for i in range(Rig.BACK_STEPS):
			rig.advance_flight(1.0/120.0)
			peak_energy = maxf(peak_energy,rig.swing_energy_j)
		check(rig.winding_up and rig.assembly.global_basis.x.distance_to(initial_axis)>0.2,"Backswing rotates blank before release")
		check(rig.fisher.joint_world("chest").distance_to(initial_chest)>0.01 and rig.fisher.joint_world("pelvis").distance_to(initial_pelvis)>0.01,"Backswing transfers weight and moves torso")
		for side in ["right","left"]:
			var hip: Vector3 = rig.fisher.joint_world(side+"_thigh")
			var knee: Vector3 = rig.fisher.joint_world(side+"_shin")
			var ankle: Vector3 = rig.fisher.joint_world(side+"_foot")
			check(absf(hip.distance_to(knee)-FisherSkeleton.THIGH_M)<0.0001 and absf(knee.distance_to(ankle)-FisherSkeleton.SHIN_M)<0.0001,"Casting preserves leg lengths")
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
		check(rig.rendered_line_route[0].is_equal_approx(rig.spool_exit_world()) and rig.air_line.guide_contact_valid(1,rig.guide_world(rig.guides.front())),"Spool to first guide during flight")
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
			check(rig.air_line.guide_contact_valid(j+1,rig.guide_world(rig.guides[j])),"Route includes each guide in order")
		check(rig.line_mesh.get_surface_count() == 1 and rig.marker.get_world_3d() == camera.get_world_3d(),"World line and marker")
		check(rig.float_body.visible == (mode == "float") and rig.lure.visible == (mode != "float"),"Method-specific marker")
		check(rig.air_line.ticks > Rig.BACK_STEPS+Rig.FORWARD_STEPS and rig.free_line_points == rig.air_line.points,"Water entry preserves simulated particles")
		check(rig.free_line_mass_kg > 0.0 and is_finite(rig.line_length_residual_m),"Landed line mass and measured arc length")
		check(rig.surface_velocity_mps.length()>0.0 and rig.surface_velocity_mps.y<0.0,"Impact retains three dimensional momentum")
		var initial_length: float = rig.load_model.line_length_m
		for i in range(60):
			rig.advance_load(1.0/60.0,false)
		check(rig.marker.global_position.is_finite() and rig.marker.global_position.y >= -rig.bottom_depth_m,"Water motion finite and above provisional bed")
		if mode != "float":
			check(rig.marker.global_position.y<0.0,"Dense tackle enters water")
		var wet_ticks: int = rig.air_line.ticks
		var wound_before: float = rig.load_model.wound_m
		var payout_before: float = rig.load_model.paid_out_m
		var length_before_wind: float = rig.load_model.line_length_m
		var material_before: float = rig.route_material_m[0]
		var far_material_before: float = rig.route_material_m[-1]
		var peak_taut_sag_m: float = 0.0
		var taut_samples: int = 0
		var crossing_ranges := PackedFloat64Array()
		crossing_ranges.resize(rig.guides.size())
		for i in range(120):
			rig.advance_load(1.0/120.0,true)
			# Compare to the two moving crossings, never the nominal ring centres.
			var cable: AirLine = rig.air_line
			if i>=30 and cable.end_force_n.length()>0.15:
				taut_samples += 1
				var first: int = cable.guide_indices[-2]
				var last: int = cable.guide_indices[-1]
				var origin: Vector3 = cable.full_route[first]
				var direction: Vector3 = (cable.full_route[last]-origin).normalized()
				for j in range(first+1,last):
					peak_taut_sag_m = maxf(peak_taut_sag_m,(cable.full_route[j]-origin).cross(direction).length())
				check(cable.edge_tension_n[last-1]>0.7*cable.end_force_n.length(),"Taut load reaches the tip span")
			for g in range(rig.guides.size()):
				var center: Vector3 = rig.air_line.guide_path[g+1]
				var crossing: Vector3 = rig.air_line.full_route[rig.air_line.guide_indices[g+1]]
				var offset: Vector3 = crossing-center
				check(offset.length()<=rig.guide_inner_radii_m[g]+0.0001,"Retrieval stays in actual liner")
				crossing_ranges[g] = maxf(crossing_ranges[g],absf(offset.dot(rig.assembly.global_basis.z)))
		check(taut_samples>=60 and peak_taut_sag_m<0.001,"No spurious tip loop during loaded retrieval")
		print("TAUT_TIP_PEAK_MM ",mode," ",peak_taut_sag_m*1000.0," ticks=",taut_samples)
		print("GUIDE_LATERAL_M ",mode," ",str(crossing_ranges))
		var last_index: int = rig.air_line.guide_indices[-1]
		var prior_index: int = rig.air_line.guide_indices[-2]
		var p0: Vector3 = rig.air_line.full_route[prior_index]
		var p1: Vector3 = rig.air_line.full_route[last_index]
		var span_axis: Vector3 = (p1-p0).normalized()
		var span_sag: float = 0.0
		var span_arc: float = 0.0
		var span_rest: float = 0.0
		for j in range(prior_index,last_index):
			span_arc += rig.air_line.full_route[j].distance_to(rig.air_line.full_route[j+1])
			span_rest += rig.air_line.edge_rest_m[j]
			var offset: Vector3 = rig.air_line.full_route[j]-p0
			span_sag = maxf(span_sag,(offset-span_axis*offset.dot(span_axis)).length())
		print("TIP_SPAN ",mode," chord=",p0.distance_to(p1)," rest=",span_rest," arc=",span_arc," sag=",span_sag)
		check(rig.load_model.wound_m > wound_before and rig.air_line.ticks > wet_ticks,"Measured take-up uses same cable")
		check(rig.handle_grip_blend>0.99 and rig.fisher.action_active,"Retrieval engages full-body stance")
		check(rig.fisher.support_target_world.distance_to(rig.handle_knob_world())<0.0001,"Left IK target follows rotating crank knob")
		var hand_error: float = rig.fisher.wrist_world("left").distance_to(rig.handle_knob_world())
		check(hand_error<0.001,"Left wrist stays on the actual crank")
		print("FISHER_CRANK_REACH_ERROR_M ",mode," ",hand_error)
		check(is_equal_approx(rig.load_model.line_length_m,length_before_wind-(rig.load_model.wound_m-wound_before)+(rig.load_model.paid_out_m-payout_before)),"Line length conservation")
		check(is_finite(rig.load_model.tension_n) and rig.load_model.tension_n>=0.0,"Constraint tension finite and nonnegative")
		check(absf(rig.route_material_m[0]-material_before-(length_before_wind-rig.air_line.deployed_m))<0.0001,"Actual reel transport reaches free line")
		check(absf(rig.route_material_m[-1]-far_material_before)<0.0001,"Tackle keeps same material coordinate")
		check(rig.air_line.guide_contact_valid(rig.air_line.guide_indices.size()-1,rig.tip_world()),"Solver starts at current bent guide, not previous frame")
		check(rig.rendered_line_route == rig.air_line.full_route,"Renderer uses complete physical route")
		check(rig.assembly.global_position.is_equal_approx(rig.fisher.wrist_world("right")),"Rod and wrist stay attached")
		check(rig.marker.global_position.is_finite() and rig.marker.global_position.y>=-rig.bottom_depth_m,"Retrieved endpoint remains finite above bed")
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
		check(rig.rendered_line_route[0].is_equal_approx(rig.roller_exit_world()) and rig.air_line.guide_contact_valid(1,rig.guide_world(rig.guides.front())),"Winding keeps roller and first guide connected")
		check(rig.tip_world().is_finite() and rig.air_line.points[-1].is_equal_approx(rig.marker.global_position),"Cable remains connected after retrieval")
		rig.reset_cast()
		check(is_zero_approx(rig.tip_shift_m) and is_zero_approx(rig.rotor_angle),"Idle resets physical pose")
		check(rig.fisher.grip_shift.is_zero_approx(),"Reset clears grip reaction")
		check(not rig.fisher.action_active and rig.handle_grip_blend==0.0,"Reset clears fishing body animation")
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
	# All seat positions and handle orbits. A finite but unreachable target
	# previously passed with the wrist over half a metre from the knob.
	var max_gap: float = 0.0
	for mode in source.manifest["rods"]:
		for r in range(source.manifest["rods"][mode].size()):
			for k in range(6):
				check(rig.sync(mode,r,k,false,Vector3.ZERO,0.0),"Rod/reel pairing")
				rig.handle_grip_blend = 1.0
				for phase in range(12):
					rig.load_model.wound_m = TAU*Rig.SPOOL_RADIUS_M*Rig.REEL_RATIO*phase/12.0
					rig.animate_physical_reel()
					rig.update_fisher_pose()
					max_gap = maxf(max_gap,rig.fisher.wrist_world("left").distance_to(rig.handle_knob_world()))
					check(rig.fisher.wrist_world("right").distance_to(rig.assembly.global_position)<0.0001,"Right grip attached")
				var entry: Dictionary = source.manifest["rods"][mode][r]
				var center: Vector3 = Rig.read_guide_apertures(entry)[-1]["center"]
				check(rig.rod.to_global(center).distance_to(rig.tip_world())<0.0001,"Rest tip coincides with GLB after moving grip pivot")
	check(max_gap<0.001,"All crank phases within 1 mm")
	print("ANGLER_GRIP_MAX_MM ",max_gap*1000.0)
	verify_coupled_fight(rig)
	if not failed:
		print("SHARED_FISHING_WORLD_PASS")
	quit(1 if failed else 0)

func verify_fight(rig: Rig, rate: int, mode: String, drag: float, weight: float) -> Array:
	rig.reset_cast()
	rig.select_line(0,2.0)
	rig.set_drag_fraction(drag)
	var point := Vector3(0,0,-9)
	check(rig.sync(mode,0,0,true,point,0.0),"Start fight test")
	check(not rig.begin_fight({"pull":1.4},weight),"No fish before splash")
	while rig.airborne or rig.winding_up:
		rig.advance_flight(1.0/float(rate))
	rig.advance_load(0.20,false)
	var ticks: int = rig.air_line.ticks
	var labels: PackedFloat64Array = rig.route_material_m.duplicate()
	var start: Vector3 = rig.marker.global_position
	var spool: float = rig.load_model.paid_out_m
	var span: float = rig.air_line.deployed_m
	var original_axis := rig.assembly.global_basis.x
	var success := rig.begin_fight({"pull":1.4,"depth":1.7,"id":3},weight)
	check(success and not rig.begin_fight({},weight),"One animal per hook")
	if not success:
		return []
	check(rig.air_line.ticks==ticks and rig.route_material_m==labels and start==rig.marker.global_position,"Hook set preserves cable and knot")
	check(is_equal_approx(rig.air_line.diameter_m,0.00018),"Catalog line diameter in metres")
	check(is_equal_approx(rig.load_model.drag_n,2.0*Rig.Physics.G*drag),"Working load sets drag threshold")
	var lift: float = 0.0
	for i in range(rate*2):
		rig.advance_load(1.0/float(rate),true)
		lift = maxf(lift,original_axis.distance_to(rig.assembly.global_basis.x))
		if rig.load_model.broken:
			break
	check(lift>0.15,"Strike rotates the rod")
	check(rig.fish_mesh.visible and rig.fish_mesh.global_position.is_equal_approx(rig.marker.global_position),"Fish mouth coincides with hook")
	check(rig.fish_mesh.mesh.get_surface_count()==1,"Fish uses one surface")
	if drag == 1.0:
		check(rig.load_model.broken and not rig.hooked.landed,"Locked drag overload cannot land")
		return []
	check(not rig.load_model.broken and rig.hooked.stamina<1.0,"Fish tires under load")
	check(rig.air_line.ticks==ticks+240,"120 Hz simulation during fight")
	check(rig.air_line.full_route[-1].is_equal_approx(rig.marker.global_position),"Terminal follows hooked mass")
	check(rig.load_model.paid_out_m>spool,"Fish can take line against drag")
	check(is_equal_approx(rig.air_line.deployed_m,span-rig.load_model.wound_m+rig.load_model.paid_out_m-spool),"One shared line budget through a run")
	check(rig.marker.global_position.y>=-rig.bottom_depth_m and rig.marker.global_position.y<=0.0,"Fish stays in the water column")
	return [rig.marker.global_position,rig.air_line.deployed_m,rig.load_model.tension_n]

func verify_coupled_fight(rig: Rig) -> void:
	var slow: Array = verify_fight(rig,30,"float",0.45,4.0)
	var fast: Array = verify_fight(rig,120,"float",0.45,4.0)
	if not slow.is_empty() and not fast.is_empty():
		check(slow[0].distance_to(fast[0])<0.0001 and absf(slow[1]-fast[1])<0.0001 and absf(slow[2]-fast[2])<0.001,"Same fish, line budget and peak tension at 30 and 120 Hz")
	verify_fight(rig,60,"feeder",0.45,4.0)
	verify_fight(rig,60,"spin",1.0,18.0)
	rig.reset_cast()
	check(rig.hooked==null and rig.air_line.full_route.is_empty(),"Release clears hooked state")
	var debris := Rig.HookedCatch.new({"permit":"trash","pull":0.4},0.5,0.0)
	check(debris.swim_force(Vector3.FORWARD,-0.4,3.0,2.0,0.1)==Vector3.ZERO,"Debris cannot swim")
	if not failed:
		print("HOOKED_CATCH_COUPLING_PASS")
