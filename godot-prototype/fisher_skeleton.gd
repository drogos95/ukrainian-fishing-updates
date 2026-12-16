extends Skeleton3D
# Technical full-body rig, metres; no skin, walking or ragdoll yet.
# Camera-derived standing origin is temporary until terrain locomotion.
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
var grip_basis_world: Basis = Basis.IDENTITY
var joint_rest: Dictionary = {}
var joint_pose: Dictionary = {}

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
	var shoulder: Vector3 = joint_rest[upper]
	var sign_x: float = 1.0 if side == "right" else -1.0
	var points: PackedVector3Array = solve_arm(shoulder,to_local(target_world),Vector3(sign_x,-0.65,0.4))
	var upper_basis := Basis(Quaternion(Vector3.DOWN,(points[1]-points[0]).normalized()))
	var lower_basis := Basis(Quaternion(Vector3.DOWN,(points[2]-points[1]).normalized()))
	write_joint(upper,points[0],upper_basis)
	write_joint(forearm,points[1],lower_basis)
	write_joint(hand,points[2],global_basis.inverse()*wrist_basis_world)
	return to_global(points[2])

func solve_grip(wanted: Vector3) -> Vector3:
	var shoulder: Vector3 = joint_rest["right_upper_arm"]
	var points: PackedVector3Array = solve_arm(shoulder,to_local(wanted),Vector3(1,-0.65,0.4))
	return to_global(points[2])

func update_pose() -> void:
	joint_pose.clear()
	# Static body/legs in a planted standing pose; arms are procedural.
	for i in range(get_bone_count()):
		var label: String = get_bone_name(i)
		if label.ends_with("_upper_arm") or label.ends_with("_forearm") or label.ends_with("_hand"):
			continue
		write_joint(label,joint_rest[label],Basis.IDENTITY)
	pose_arm("right",grip_target_world+grip_shift,grip_basis_world)
	pose_arm("left",support_target_world,grip_basis_world)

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
