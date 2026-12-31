extends Skeleton3D
# Technical full-body rig, metres; procedural gait and two-link limb IK.
# Walking uses actual travel. The optional angler mesh shares all joints.
# Arms use analytic two-link IK; grip compliance is a provisional spring.
const UPPER_M: float = 0.33
const FOREARM_M: float = 0.29
const EYE_M: float = 1.65
const GRIP_MASS_KG: float = 2.5
const GRIP_STIFFNESS_NPM: float = 180.0
const GRIP_DAMPING_NS_PM: float = 35.0
const MAX_GRIP_SHIFT_M: float = 0.09
var grip_shift: Vector3 = Vector3.ZERO
var grip_velocity: Vector3 = Vector3.ZERO
var grip_target_world: Vector3 = Vector3.ZERO
var support_target_world: Vector3 = Vector3.ZERO
var crank_center_offset := Vector3.ZERO
var crank_radius_m: float = 0.0
var grip_basis_world: Basis = Basis.IDENTITY
var hand_model: MeshInstance3D
var joint_rest: Dictionary = {}
var joint_pose: Dictionary = {}
const THIGH_M: float = 0.451441026
const SHIN_M: float = 0.436491695
const STEP_M: float = 0.52
const STEP_LIFT_M: float = 0.085
const ANKLE_M: float = 0.055
var gait_active: bool = false
var gait_phase: float = 0.0
var gait_blend: float = 0.0
var gait_right: bool = true
var starting_step: bool = true
var gait_previous_root: Vector3 = Vector3.ZERO
var gait_direction: Vector3 = Vector3.FORWARD
var gait_feet: Dictionary = {}
var gait_swing_from: Vector3 = Vector3.ZERO
var gait_ground: Callable
var gait_pelvis: Vector3 = Vector3.ZERO
var gait_pelvis_basis: Basis = Basis.IDENTITY
var gait_chest_basis: Basis = Basis.IDENTITY
var gait_foot_roll: float = 0.0
var stance_feet: Dictionary = {}
var stance_pitch: Dictionary = {}
var stance_origin := Transform3D.IDENTITY
var stance_drop: float = 0.0
# Separate procedural pose inputs, combined with the same skeleton and IK.
# They are applied on the rig's fixed physics tick, never per render frame.
var action_offset: Vector3 = Vector3.ZERO
var action_angles: Vector3 = Vector3.ZERO
var action_active: bool = false
var previous_cast: float = 0.0
var crank_phase := Vector2.ZERO
var breath_cycle := 0.0
var gaze_pitch := 0.0
var line_release := 0.0
var shoulder_load := 0.0

func _advance_breath(delta: float, rate: float) -> void:
	breath_cycle = fposmod(breath_cycle+clampf(delta,0.0,0.1)*rate,TAU)

func reset_action_pose() -> void:
	action_offset = Vector3.ZERO
	action_angles = Vector3.ZERO
	action_active = false
	previous_cast = 0.0
	line_release = 0.0
	shoulder_load = 0.0
	crank_phase = Vector2.ZERO

func cast_body_pose(angle: float, maximum: float) -> void:
	var phase: float = clampf(angle/maxf(maximum,0.001),0.0,1.0)
	# The hips lead the shoulders on the return stroke. The extra transfer
	# is zero both at the change of direction and at release. No time
	# sampling here: the rod's fixed physics steps are the clock.
	var forward: float = sin(phase*PI) if phase<previous_cast else 0.0
	line_release = 1.0-smoothstep(0.025,0.40,phase) if phase<previous_cast else 0.0
	shoulder_load = 0.0
	previous_cast = phase
	var turn: float = smoothstep(0.05,0.97,phase)
	action_offset = Vector3(0.029*phase-0.025*forward,-0.043*phase-0.015*forward,0.042*phase-0.033*forward)
	action_angles = Vector3(0.083*turn-0.109*forward,-0.225*turn+0.12*forward,-0.06*turn+0.038*forward)
	action_active = phase>0.000001

func load_body_pose(force_world_n: Vector3, winding: bool, dt: float) -> void:
	var force: Vector3 = global_basis.inverse()*force_world_n
	_advance_breath(dt,1.47+minf(force.length()*0.046,1.25))
	# Oppose the pull through a low stance, turning into a side run. The
	# support shoulder follows a fraction of the *actual* crank orbit. Use
	# the last solved position so both arm IK passes see identical anchors.
	var horizontal := Vector3(force.x,0.0,force.z)
	var lean: Vector3 = (-horizontal/810.0).limit_length(0.045)
	var effort: float = clampf(force.length()/30.0,0.0,1.0)
	var crank: Vector2 = crank_phase if winding else Vector2.ZERO
	var offset := Vector3(lean.x,-0.042*effort-(0.016 if winding else 0.0)+0.005*crank.y,lean.z)
	var pitch: float = clampf(-force.z/208.0,-0.142,0.142)
	var twist: float = clampf(-force.x/170.0,-0.14,0.14)
	var roll: float = clampf(force.x/295.0,-0.085,0.085)
	var angles := Vector3(pitch+0.018*crank.y,twist-(0.06 if winding else 0.0)-0.033*crank.x,roll-0.027*crank.y)
	var blend: float = 1.0-exp(-maxf(0.0,dt)*9.0)
	# Shoulder muscles tighten against the loaded line. Drive only
	# the visual arm planes, never the grip pivot or the line solver.
	shoulder_load = lerpf(shoulder_load,effort,blend)
	action_offset = action_offset.lerp(offset,blend)
	action_angles = action_angles.lerp(angles,blend)
	action_active = action_offset.length_squared()+action_angles.length_squared()>0.0000000001

func body_pelvis() -> Vector3:
	return Vector3(joint_rest["pelvis"])+gait_pelvis+action_offset+Vector3.DOWN*(0.0 if gait_active else stance_drop)

func body_pelvis_basis() -> Basis:
	return gait_pelvis_basis*Basis(Vector3.UP,action_angles.y*0.35)

func body_chest_basis() -> Basis:
	return gait_chest_basis*Basis.from_euler(action_angles)

func ground_ankle(world_point: Vector3) -> Vector3:
	var p: Vector3 = world_point
	p.y = float(gait_ground.call(Vector2(p.x,p.z)))+ANKLE_M if gait_ground.is_valid() else global_position.y+ANKLE_M
	return p

func neutral_ankle(side: String) -> Vector3:
	var sign_x: float = 1.0 if side=="right" else -1.0
	return ground_ankle(to_global(Vector3(sign_x*0.14,ANKLE_M,0.0)))

# Two sole samples per foot at a new stance, cached throughout a cast.
# The lower foot determines how far the hips must drop to stay in reach.
func plant_stance() -> void:
	if not gait_ground.is_valid() or (not stance_feet.is_empty() and stance_origin==global_transform):
		return
	stance_origin = global_transform
	stance_drop = 0.0
	for side in ["right","left"]:
		var ankle := Vector3(joint_rest[side+"_foot"])
		var heel: Vector3 = to_local(ground_ankle(to_global(ankle+Vector3.BACK*0.044)))
		var toe: Vector3 = to_local(ground_ankle(to_global(ankle+Vector3.FORWARD*0.174)))
		ankle.y = lerpf(heel.y,toe.y,0.044/0.218)
		stance_feet[side] = ankle
		stance_pitch[side] = clampf(atan2(toe.y-heel.y,0.218),-0.36,0.36)
		stance_drop = maxf(stance_drop,minf(0.10,ANKLE_M-ankle.y))

func reset_gait() -> void:
	gait_active = false
	gait_phase = 0.0
	gait_blend = 0.0
	gait_right = true
	starting_step = true
	gait_feet.clear()
	gait_pelvis = Vector3.ZERO
	gait_pelvis_basis = Basis.IDENTITY
	gait_chest_basis = Basis.IDENTITY
	gait_foot_roll = 0.0

# Step distance is measured from the real camera/root displacement,
# not joystick input. World-space stance foot remains planted.
func advance_gait(camera: Camera3D, delta: float, enabled: bool, ground: Callable = Callable()) -> void:
	_advance_breath(delta,1.43+gait_blend*0.78)
	# Track the camera vertically without moving either arm's IK target.
	gaze_pitch = lerpf(gaze_pitch,clampf(-camera.global_basis.z.y*0.58,-0.37,0.24),1.0-exp(-maxf(0.0,delta)*6.0))
	if gait_ground!=ground:
		stance_feet.clear()
		stance_pitch.clear()
		stance_drop = 0.0
		gait_ground = ground
	place_from_camera(camera)
	if not enabled:
		reset_gait()
		plant_stance()
		return
	if not gait_active:
		plant_stance()
		gait_pelvis.y = -stance_drop
		gait_active = true
		gait_previous_root = global_position
		for side in ["right","left"]:
			gait_feet[side] = neutral_ankle(side)
		gait_swing_from = gait_feet["right"]
		return
	var movement: Vector3 = global_position-gait_previous_root
	gait_previous_root = global_position
	movement.y = 0.0
	var distance: float = movement.length()
	var moving: bool = distance>0.00001 and delta>0.0
	gait_blend = move_toward(gait_blend,1.0 if moving else 0.0,clampf(delta,0.0,0.1)*6.0)
	if moving:
		gait_direction = movement.normalized()
		# Both feet begin under the hips. Take a shorter first stride to
		# avoid dragging the planted boot when starting uphill.
		var stride_m := STEP_M*(0.64 if starting_step else 1.0)
		gait_phase += distance/stride_m
		while gait_phase>=1.0:
			var landed: String = "right" if gait_right else "left"
			gait_feet[landed] = ground_ankle(neutral_ankle(landed)+gait_direction*(STEP_M*0.5))
			gait_phase = (gait_phase-1.0)*stride_m/STEP_M
			stride_m = STEP_M
			starting_step = false
			gait_right = not gait_right
			gait_swing_from = gait_feet["right" if gait_right else "left"]
		var side: String = "right" if gait_right else "left"
		# The target advances with the body; the supporting foot does not.
		var target: Vector3 = ground_ankle(neutral_ankle(side)+gait_direction*(STEP_M*0.5))
		var smooth: float = gait_phase*gait_phase*(3.0-2.0*gait_phase)
		var ankle: Vector3 = gait_swing_from.lerp(target,smooth)
		ankle.y = ground_ankle(ankle).y+STEP_LIFT_M*sin(PI*gait_phase)
		gait_feet[side] = ankle
	else:
		# At rest smoothly return to a planted stance (also handles turning
		# in place); no continued cyclic motion at an impassable boundary.
		for side in ["right","left"]:
			var foot: Vector3 = gait_feet[side]
			gait_feet[side] = foot.move_toward(neutral_ankle(side),maxf(0.0,delta)*1.8)
		if gait_blend<=0.00001:
			starting_step = true
			gait_phase = 0.0
			gait_swing_from = gait_feet["right" if gait_right else "left"]
	var phase: float = PI*gait_phase+(0.0 if gait_right else PI)
	var local_dir: Vector3 = global_basis.inverse()*gait_direction
	# Over the planted leg at mid-stance, then down at heel strike.
	# Hip rotation follows the advancing thigh, the shoulders counter it.
	var sway: float = -sin(phase)*gait_blend
	var stride: float = cos(phase)*local_dir.z*gait_blend
	gait_pelvis = Vector3(0.026*sway,(-0.056-0.017*cos(2.0*phase))*gait_blend,0.0)
	gait_pelvis_basis = Basis(Vector3.UP,0.105*stride)*Basis(Vector3.BACK,-0.039*sway)
	gait_chest_basis = Basis(Vector3.UP,-0.098*stride)*Basis(Vector3.RIGHT,local_dir.z*0.075*gait_blend)*Basis(Vector3.FORWARD,local_dir.x*0.064*gait_blend)
	# Toe off then dorsiflex; the planted boot is never rotated in place.
	gait_foot_roll = 0.21*local_dir.z*sin(TAU*gait_phase)*gait_blend
	# Lower the hips for downhill steps before the fixed-length IK solve.
	# This avoids hovering over the planted ankle on sloping terrain.
	for side in ["left","right"]:
		var hip: Vector3 = body_pelvis()+gait_pelvis_basis*(Vector3(joint_rest[side+"_thigh"])-Vector3(joint_rest["pelvis"]))
		var leg: Vector3 = hip-to_local(gait_feet[side])
		var reach := THIGH_M+SHIN_M-0.001
		var extra: float = leg.y-sqrt(maxf(0.0,reach*reach-leg.x*leg.x-leg.z*leg.z))
		gait_pelvis.y -= clampf(extra,0.0,maxf(0.0,0.15+gait_pelvis.y))

func chest_transform() -> Transform3D:
	var pelvis: Vector3 = body_pelvis()
	# Share the bend across lumbar and upper spine while retaining both
	# segment lengths. The neck can then counter-rotate to track the water.
	var lower: Basis = body_pelvis_basis()
	var upper: Basis = body_chest_basis()
	var waist: Vector3 = pelvis+lower*(Vector3(joint_rest["spine"])-Vector3(joint_rest["pelvis"]))
	var chest: Vector3 = waist+lower.slerp(upper,0.62)*(Vector3(joint_rest["chest"])-Vector3(joint_rest["spine"]))
	return Transform3D(upper,chest)

func shoulder_position(side: String) -> Vector3:
	return chest_transform()*(Vector3(joint_rest[side+"_upper_arm"])-Vector3(joint_rest["chest"]))

func walk_grip_offset() -> Vector3:
	# Carried rod follows pelvis/upper-body motion through the hand IK.
	return global_basis*(gait_pelvis+Vector3(0.012*sin(gait_phase*PI*2.0)*gait_blend,0.02*gait_blend,0.0))

static func solve_leg(hip: Vector3, wanted: Vector3, pole: Vector3) -> PackedVector3Array:
	var toward: Vector3 = wanted-hip
	var direction: Vector3 = toward.normalized() if toward.length_squared()>0.00000001 else Vector3.DOWN
	var distance: float = clampf(toward.length(),absf(THIGH_M-SHIN_M)+0.005,THIGH_M+SHIN_M-0.001)
	var along: float = (THIGH_M*THIGH_M-SHIN_M*SHIN_M+distance*distance)/(2.0*distance)
	var height: float = sqrt(maxf(0.0,THIGH_M*THIGH_M-along*along))
	var bend: Vector3 = pole-direction*pole.dot(direction)
	if bend.length_squared()<0.00000001:
		bend = direction.cross(Vector3.RIGHT)
	if bend.length_squared()<0.00000001:
		bend = direction.cross(Vector3.UP)
	return PackedVector3Array([hip,hip+direction*along+bend.normalized()*height,hip+direction*distance])

func pose_leg(side: String) -> void:
	var hip: Vector3 = body_pelvis()+body_pelvis_basis()*(Vector3(joint_rest[side+"_thigh"])-Vector3(joint_rest["pelvis"]))
	# During casting/retrieval the feet use the planted standing anchors.
	var wanted: Vector3 = to_local(gait_feet[side]) if gait_active else stance_feet.get(side,joint_rest[side+"_foot"])
	var points: PackedVector3Array = solve_leg(hip,wanted,Vector3.FORWARD)
	write_joint(side+"_thigh",points[0],Basis(Quaternion(Vector3.DOWN,(points[1]-points[0]).normalized())))
	write_joint(side+"_shin",points[1],Basis(Quaternion(Vector3.DOWN,(points[2]-points[1]).normalized())))
	var swing: bool = gait_active and (side=="right")==gait_right
	var pitch: float = (gait_foot_roll if swing else 0.0) if gait_active else stance_pitch.get(side,0.0)
	var foot := Basis(Vector3.RIGHT,pitch)
	write_joint(side+"_foot",points[2],foot)
	write_joint(side+"_toe",points[2]+foot*(Vector3(joint_rest[side+"_toe"])-Vector3(joint_rest[side+"_foot"])),foot)

func add_joint(label: String, parent: String, at: Vector3) -> void:
	var index: int = get_bone_count()
	add_bone(label)
	var offset: Vector3 = at
	if not parent.is_empty():
		set_bone_parent(index,find_bone(parent))
		offset -= Vector3(joint_rest[parent])
	joint_rest[label] = at
	set_bone_rest(index,Transform3D(Basis.IDENTITY,offset))

func initialize() -> void:
	add_joint("pelvis","",Vector3(0,0.94,0))
	add_joint("spine","pelvis",Vector3(0,1.12,0))
	add_joint("chest","spine",Vector3(0,1.40,0))
	add_joint("neck","chest",Vector3(0,1.51,0))
	add_joint("head","neck",Vector3(0,1.65,0))
	for side in ["right","left"]:
		var sign_x: float = 1.0 if side == "right" else -1.0
		var shoulder := Vector3(sign_x*0.19,1.40,0)
		var elbow: Vector3 = shoulder+Vector3.DOWN*UPPER_M
		var wrist: Vector3 = elbow+Vector3.DOWN*FOREARM_M
		add_joint(side+"_upper_arm","chest",shoulder)
		add_joint(side+"_forearm",side+"_upper_arm",elbow)
		add_joint(side+"_hand",side+"_forearm",wrist)
		var hip := Vector3(sign_x*0.10,0.94,0)
		add_joint(side+"_thigh","pelvis",hip)
		add_joint(side+"_shin",side+"_thigh",Vector3(sign_x*0.12,0.49,-0.03))
		add_joint(side+"_foot",side+"_shin",Vector3(sign_x*0.14,0.055,0))
		add_joint(side+"_toe",side+"_foot",Vector3(sign_x*0.14,0.035,-0.17))
	reset_bone_poses()

func place_from_camera(camera: Camera3D) -> void:
	var forward: Vector3 = -camera.global_basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.00001:
		forward = Vector3.FORWARD
	forward = forward.normalized()
	var right: Vector3 = forward.cross(Vector3.UP).normalized()
	global_transform = Transform3D(Basis(right,Vector3.UP,-forward),camera.global_position-Vector3.UP*EYE_M)
	if not gait_active:
		plant_stance()

# Return shoulder, elbow and reachable wrist. Pole determines elbow plane.
static func solve_arm(shoulder: Vector3, wanted: Vector3, pole: Vector3) -> PackedVector3Array:
	var toward: Vector3 = wanted-shoulder
	var direction: Vector3 = toward.normalized() if toward.length_squared()>0.00000001 else Vector3.FORWARD
	var distance: float = clampf(toward.length(),absf(UPPER_M-FOREARM_M)+0.005,UPPER_M+FOREARM_M-0.005)
	var along: float = (UPPER_M*UPPER_M-FOREARM_M*FOREARM_M+distance*distance)/(2.0*distance)
	var height: float = sqrt(maxf(0.0,UPPER_M*UPPER_M-along*along))
	var bend: Vector3 = pole-direction*pole.dot(direction)
	if bend.length_squared()<0.00000001:
		bend = direction.cross(Vector3.RIGHT)
	if bend.length_squared()<0.00000001:
		bend = direction.cross(Vector3.UP)
	var elbow: Vector3 = shoulder+direction*along+bend.normalized()*height
	return PackedVector3Array([shoulder,elbow,shoulder+direction*distance])

func write_joint(label: String, at: Vector3, orientation: Basis) -> void:
	var index: int = find_bone(label)
	var pose := Transform3D(orientation,at)
	var parent: int = get_bone_parent(index)
	var local: Transform3D = pose
	if parent >= 0:
		var parent_pose: Transform3D = joint_pose[get_bone_name(parent)]
		local = parent_pose.affine_inverse()*pose
	set_bone_pose_position(index,local.origin)
	set_bone_pose_rotation(index,local.basis.get_rotation_quaternion())
	joint_pose[label] = pose

func pose_arm(side: String, target_world: Vector3, wrist_basis_world: Basis) -> Vector3:
	var upper: String = side+"_upper_arm"
	var forearm: String = side+"_forearm"
	var hand: String = side+"_hand"
	var shoulder: Vector3 = shoulder_position(side)
	var sign_x: float = 1.0 if side == "right" else -1.0
	var points: PackedVector3Array = solve_arm(shoulder,to_local(target_world),Vector3(sign_x*0.82,-0.88,0.34))
	var upper_basis := Basis(Quaternion(Vector3.DOWN,(points[1]-points[0]).normalized()))
	var lower_basis := Basis(Quaternion(Vector3.DOWN,(points[2]-points[1]).normalized()))
	# Share pronation with the radius/ulna. This rotates only the sleeve
	# about its long axis and leaves the solved hand and elbow in place.
	var wrist := global_basis.inverse()*wrist_basis_world
	var forearm_axis := -lower_basis.y
	var palm_axis := (wrist.z if side=="right" else wrist.y).slide(forearm_axis)
	if palm_axis.length_squared()>0.001:
		var roll := lower_basis.z.signed_angle_to(palm_axis.normalized(),forearm_axis)
		lower_basis = lower_basis.rotated(forearm_axis,0.46*sin(roll))
	write_joint(upper,points[0],upper_basis)
	write_joint(forearm,points[1],lower_basis)
	write_joint(hand,points[2],wrist)
	return to_global(points[2])

func solve_grip(wanted: Vector3) -> Vector3:
	var shoulder: Vector3 = shoulder_position("right")
	var local: Vector3 = to_local(wanted)
	if crank_radius_m>0.0:
		# Intersect right-arm reach with the left-arm reach translated
		# by the reel offset. Preserve bone lengths and the crank radius.
		var center: Vector3 = shoulder_position("left")-global_basis.inverse()*crank_center_offset
		var reach: float = UPPER_M+FOREARM_M-0.006
		for i in range(2):
			local = shoulder+(local-shoulder).limit_length(reach)
			local = center+(local-center).limit_length(reach-crank_radius_m)
	var points: PackedVector3Array = solve_arm(shoulder,local,Vector3(1,-0.65,0.4))
	return to_global(points[2])

func update_pose() -> void:
	joint_pose.clear()
	# Standing, gait and fishing all share the same body/limb hierarchy.
	if gait_active or action_active or not stance_feet.is_empty():
		var pelvis: Vector3 = body_pelvis()
		var chest: Transform3D = chest_transform()
		var pelvis_basis: Basis = body_pelvis_basis()
		write_joint("pelvis",pelvis,pelvis_basis)
		write_joint("spine",pelvis+pelvis_basis*(Vector3(joint_rest["spine"])-Vector3(joint_rest["pelvis"])),pelvis_basis.slerp(chest.basis,0.62))
		write_joint("chest",chest.origin,chest.basis)
		var neck: Vector3 = chest*(Vector3(joint_rest["neck"])-Vector3(joint_rest["chest"]))
		var inhale := sin(breath_cycle)+0.15*sin(2.0*breath_cycle)
		var glance := gaze_pitch+0.012*inhale-0.041*gait_blend
		glance += 0.046*previous_cast+0.032*line_release-0.045*shoulder_load
		var head_turn := clampf(-action_angles.y*0.42+0.029*crank_phase.x*shoulder_load,-0.12,0.12)
		neck.y += 0.003*inhale
		var neck_basis: Basis = Basis.IDENTITY.slerp(chest.basis,0.58)*Basis.from_euler(Vector3(glance*0.44,head_turn*0.47,0.0))
		var head: Vector3 = neck+neck_basis*(Vector3(joint_rest["head"])-Vector3(joint_rest["neck"]))
		write_joint("neck",neck,neck_basis)
		write_joint("head",head,Basis.IDENTITY.slerp(chest.basis,0.21)*Basis.from_euler(Vector3(glance+action_offset.y*1.55,head_turn,-0.04*gait_pelvis_basis.x.y)))
		for side in ["right","left"]:
			pose_leg(side)
	else:
		for i in range(get_bone_count()):
			var label: String = get_bone_name(i)
			if label.ends_with("_upper_arm") or label.ends_with("_forearm") or label.ends_with("_hand"):
				continue
			write_joint(label,joint_rest[label],Basis.IDENTITY)
	# Project the actual driven knob orbit into the rod frame. Its radius
	# rises as the hand leaves the hub and takes hold. The knob spins
	# freely about Z, so the wrist rocks without a full turn each cycle.
	var grip: Vector3 = solve_grip(grip_target_world+grip_shift)
	var orbit: Vector3 = grip_basis_world.inverse()*(support_target_world-grip-crank_center_offset)
	var turn := Vector2(orbit.x,orbit.y)/maxf(crank_radius_m,0.001) if crank_radius_m>0.0 else Vector2.ZERO
	turn = turn.limit_length(1.0)
	crank_phase = turn
	var effort: float = clampf(grip_shift.length()/MAX_GRIP_SHIFT_M,0.0,1.0)
	var bend: float = 0.28*turn.y-0.10*turn.x+0.035*turn.y*turn.x
	pose_arm("right",grip,grip_basis_world*Basis(Vector3.RIGHT,0.07*effort+0.037*shoulder_load-0.035*line_release))
	pose_arm("left",support_target_world,grip_basis_world*Basis(Vector3.BACK,bend))
	update_digits()

func follow_release(seconds: float, in_flight: bool) -> void:
	if line_release<=0.0:
		return
	line_release = 1.0-smoothstep(0.045,0.32,seconds) if in_flight else 0.0
	update_digits()

func update_digits() -> void:
	if not is_instance_valid(hand_model) or not hand_model.visible:
		return
	# The normalised shape mixer must remain within a unit sum.
	var load := clampf(grip_shift.length()/MAX_GRIP_SHIFT_M+0.22*shoulder_load,0.0,1.0)
	var engaged := smoothstep(0.12,0.96,crank_phase.length())
	var relax := 0.34-0.083*crank_phase.y-0.056*crank_phase.x
	var grip := 1.0-line_release
	hand_model.set_blend_shape_value(0,(1.0-engaged)*grip)
	hand_model.set_blend_shape_value(1,relax*(1.0-load)*engaged*grip)
	hand_model.set_blend_shape_value(2,line_release)

func reset_reaction() -> void:
	grip_shift = Vector3.ZERO
	grip_velocity = Vector3.ZERO

func step_reaction(force_world_n: Vector3, dt: float) -> void:
	var acceleration: Vector3 = (force_world_n-GRIP_STIFFNESS_NPM*grip_shift-GRIP_DAMPING_NS_PM*grip_velocity)/GRIP_MASS_KG
	grip_velocity += acceleration*dt
	grip_shift += grip_velocity*dt
	if grip_shift.length()>MAX_GRIP_SHIFT_M:
		grip_shift = grip_shift.normalized()*MAX_GRIP_SHIFT_M
		var outward: Vector3 = grip_shift.normalized()
		grip_velocity -= outward*maxf(0.0,grip_velocity.dot(outward))

func wrist_world(side: String) -> Vector3:
	var pose: Transform3D = joint_pose[side+"_hand"]
	return to_global(pose.origin)

func joint_world(label: String) -> Vector3:
	var pose: Transform3D = joint_pose[label]
	return to_global(pose.origin)
