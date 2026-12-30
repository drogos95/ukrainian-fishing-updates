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
var gait_previous_root: Vector3 = Vector3.ZERO
var gait_direction: Vector3 = Vector3.FORWARD
var gait_feet: Dictionary = {}
var gait_swing_from: Vector3 = Vector3.ZERO
var gait_ground: Callable
var gait_pelvis: Vector3 = Vector3.ZERO
var gait_pelvis_basis: Basis = Basis.IDENTITY
var gait_chest_basis: Basis = Basis.IDENTITY
# Separate procedural pose inputs, combined with the same skeleton and IK.
# They are applied on the rig's fixed physics tick, never per render frame.
var action_offset: Vector3 = Vector3.ZERO
var action_angles: Vector3 = Vector3.ZERO
var action_active: bool = false

func reset_action_pose() -> void:
	action_offset = Vector3.ZERO
	action_angles = Vector3.ZERO
	action_active = false

func cast_body_pose(angle: float, maximum: float) -> void:
	var phase: float = clampf(angle/maxf(maximum,0.001),0.0,1.0)
	# Backswing loads rear foot, shoulders rotate and torso leans.
	# Returning to zero restores the original standing release pose.
	action_offset = Vector3(0.018*phase,-0.032*phase,0.035*phase)
	action_angles = Vector3(-0.11*phase,0.17*phase,0.045*phase)
	action_active = phase>0.000001

func load_body_pose(force_world_n: Vector3, winding: bool, dt: float) -> void:
	var force: Vector3 = global_basis.inverse()*force_world_n
	# Provisional braced-body compliance, small bounded displacements.
	# Oppose the horizontal pull, flex knees and counter-rotate shoulders.
	var horizontal := Vector3(force.x,0.0,force.z)
	var lean: Vector3 = (-horizontal/1200.0).limit_length(0.032)
	var effort: float = clampf(force.length()/35.0,0.0,1.0)
	var offset := Vector3(lean.x,-0.018*effort-(0.012 if winding else 0.0),lean.z)
	var angles := Vector3(clampf(-force.z/420.0,-0.075,0.075),0.045 if winding else 0.0,clampf(force.x/420.0,-0.06,0.06))
	var blend: float = 1.0-exp(-maxf(0.0,dt)*9.0)
	action_offset = action_offset.lerp(offset,blend)
	action_angles = action_angles.lerp(angles,blend)
	action_active = action_offset.length_squared()+action_angles.length_squared()>0.0000000001

func body_pelvis() -> Vector3:
	return Vector3(joint_rest["pelvis"])+gait_pelvis+action_offset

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

func reset_gait() -> void:
	gait_active = false
	gait_phase = 0.0
	gait_blend = 0.0
	gait_right = true
	gait_feet.clear()
	gait_pelvis = Vector3.ZERO
	gait_pelvis_basis = Basis.IDENTITY
	gait_chest_basis = Basis.IDENTITY

# Step distance is measured from the real camera/root displacement,
# not joystick input. World-space stance foot remains planted.
func advance_gait(camera: Camera3D, delta: float, enabled: bool, ground: Callable = Callable()) -> void:
	place_from_camera(camera)
	if not enabled:
		reset_gait()
		return
	gait_ground = ground
	if not gait_active:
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
		gait_phase += distance/STEP_M
		while gait_phase>=1.0:
			var landed: String = "right" if gait_right else "left"
			gait_feet[landed] = ground_ankle(neutral_ankle(landed)+gait_direction*(STEP_M*0.5))
			gait_phase -= 1.0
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
			gait_phase = 0.0
			gait_swing_from = gait_feet["right" if gait_right else "left"]
	var phase: float = PI*gait_phase+(0.0 if gait_right else PI)
	var local_dir: Vector3 = global_basis.inverse()*gait_direction
	var sway: float = sin(phase)*gait_blend
	gait_pelvis = Vector3(0.024*sway,-0.065*gait_blend+0.012*cos(2.0*phase)*gait_blend,0.0)
	gait_pelvis_basis = Basis(Vector3.UP,0.11*sway)*Basis(Vector3.BACK,0.045*sway)
	gait_chest_basis = Basis(Vector3.UP,-0.09*sway)*Basis(Vector3.RIGHT,-local_dir.z*0.055*gait_blend)*Basis(Vector3.FORWARD,local_dir.x*0.04*gait_blend)

func chest_transform() -> Transform3D:
	var pelvis: Vector3 = body_pelvis()
	var chest: Vector3 = pelvis+body_pelvis_basis()*(Vector3(joint_rest["chest"])-Vector3(joint_rest["pelvis"]))
	return Transform3D(body_chest_basis(),chest)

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
	var wanted: Vector3 = to_local(gait_feet[side]) if gait_active else Vector3(joint_rest[side+"_foot"])
	var points: PackedVector3Array = solve_leg(hip,wanted,Vector3.FORWARD)
	write_joint(side+"_thigh",points[0],Basis(Quaternion(Vector3.DOWN,(points[1]-points[0]).normalized())))
	write_joint(side+"_shin",points[1],Basis(Quaternion(Vector3.DOWN,(points[2]-points[1]).normalized())))
	write_joint(side+"_foot",points[2],Basis.IDENTITY)
	write_joint(side+"_toe",points[2]+Vector3(joint_rest[side+"_toe"])-Vector3(joint_rest[side+"_foot"]),Basis.IDENTITY)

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
	var points: PackedVector3Array = solve_arm(shoulder,to_local(target_world),Vector3(sign_x,-0.65,0.4))
	var upper_basis := Basis(Quaternion(Vector3.DOWN,(points[1]-points[0]).normalized()))
	var lower_basis := Basis(Quaternion(Vector3.DOWN,(points[2]-points[1]).normalized()))
	write_joint(upper,points[0],upper_basis)
	write_joint(forearm,points[1],lower_basis)
	write_joint(hand,points[2],global_basis.inverse()*wrist_basis_world)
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
	if gait_active or action_active:
		var pelvis: Vector3 = body_pelvis()
		var chest: Transform3D = chest_transform()
		var pelvis_basis: Basis = body_pelvis_basis()
		write_joint("pelvis",pelvis,pelvis_basis)
		write_joint("spine",pelvis+pelvis_basis*(Vector3(joint_rest["spine"])-Vector3(joint_rest["pelvis"])),pelvis_basis)
		write_joint("chest",chest.origin,chest.basis)
		for label in ["neck","head"]:
			write_joint(label,chest*(Vector3(joint_rest[label])-Vector3(joint_rest["chest"])),Basis.IDENTITY)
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
	var effort: float = clampf(grip_shift.length()/MAX_GRIP_SHIFT_M,0.0,1.0)
	var bend: float = 0.26*turn.y-0.12*turn.x
	pose_arm("right",grip,grip_basis_world*Basis(Vector3.RIGHT,0.07*effort))
	pose_arm("left",support_target_world,grip_basis_world*Basis(Vector3.BACK,bend))
	if is_instance_valid(hand_model) and hand_model.visible:
		# Keep the sum at or below one for the normalised shape mixer.
		var engaged: float = smoothstep(0.12,0.96,turn.length())
		hand_model.set_blend_shape_value(0,1.0-engaged)
		hand_model.set_blend_shape_value(1,0.40*(1.0-effort)*engaged)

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
