extends RefCounted
# One continuous, adaptive-discretization cable from spool/roller to tackle.
# All edges use the same tensile XPBD law and all internal nodes have mass,
# velocity, gravity and fluid drag. Guides are ideal sliding point contacts:
# their positions are prescribed, but material coordinates move through them.
# Rest length is redistributed by span geometry (quasi-static sliding);
# finite guide aperture, friction and individual strand contact are future work.
const Physics = preload("res://fishing_physics.gd")
const SEGMENTS: int = 16
const GUIDE_SEGMENTS: int = 4
const ITERATIONS: int = 32
const DIAMETER_M: float = 0.0003
const DENSITY_KGM3: float = 1140.0
const ELASTIC_MODULUS_PA: float = 1.0e9
const AIR_DENSITY_KGM3: float = 1.225
const DRAG_CD: float = 1.2
# Compatibility views of the distal span, not separate simulated particles.
var points: PackedVector3Array = PackedVector3Array()
var speeds: PackedVector3Array = PackedVector3Array()
var full_route: PackedVector3Array = PackedVector3Array()
var full_velocities: PackedVector3Array = PackedVector3Array()
var full_material_m: PackedFloat64Array = PackedFloat64Array()
var edge_rest_m: PackedFloat64Array = PackedFloat64Array()
var edge_tension_n: PackedFloat64Array = PackedFloat64Array()
var guide_indices: PackedInt32Array = PackedInt32Array()
var guide_path: PackedVector3Array = PackedVector3Array()
var guide_reactions_n: PackedVector3Array = PackedVector3Array()
var guide_reference_m: float = 0.0
var guide_path_m: float = 0.0
var assembly_force_n: Vector3 = Vector3.ZERO
var deployed_m: float = 0.1
var released_m: float = 0.0
var material_origin_m: float = 0.0
var sampled_length_m: float = 0.1
var last_a: Vector3 = Vector3.ZERO
var last_b: Vector3 = Vector3.ZERO
var start_force_n: Vector3 = Vector3.ZERO
var end_force_n: Vector3 = Vector3.ZERO
var peak_tension_n: float = 0.0
var ticks: int = 0
var water_density_kgm3: float = 1000.0
var diameter_m: float = DIAMETER_M
var density_kgm3: float = DENSITY_KGM3
var modulus_pa: float = ELASTIC_MODULUS_PA
# Torsional degree of freedom on the SAME material mesh. This does not
# alter the 234 centreline solver or any of its length allocations.
# Circular isotropic monofilament: J=pi*d^4/32, G=E/(2*(1+nu)).
# Poisson ratio and reel-to-strand coupling are provisional until measured.
var twist_poisson: float = 0.39
var twist_reel_radius_m: float = 0.025
var twist_reel_coupling: float = 1.0
var twist_angle_rad := PackedFloat64Array()
var twist_speed_radps := PackedFloat64Array()
var twist_torque_nm := PackedFloat64Array()
var twist_source_rad: float = 0.0
var twist_pending_rad: float = 0.0

func torsional_rigidity_nm2() -> float:
	return modulus_pa*PI*pow(diameter_m,4.0)/(64.0*(1.0+twist_poisson))

func polar_inertia_per_m() -> float:
	return density_kgm3*PI*pow(diameter_m,4.0)/32.0

# Ideal no-slip winding boundary; the effective transfer is not measured.
# Positive take-up and negative payout are opposite signed wraps.
# A freely spinning roller/swivel can reduce this coupling in future.
func drive_twist_from_reel(takeup_m: float, payout_m: float) -> void:
	twist_pending_rad += twist_reel_coupling*(takeup_m-payout_m)/maxf(twist_reel_radius_m,0.000001)

static func sample_twist(values: PackedFloat64Array, labels: PackedFloat64Array, coordinate: float) -> float:
	if values.is_empty() or labels.size()!=values.size():
		return 0.0
	if coordinate<=labels[0]:
		return values[0]
	if coordinate>=labels[-1]:
		return values[-1]
	var low: int = 0
	var high: int = labels.size()-1
	while high-low>1:
		var middle: int = (low+high)>>1
		if labels[middle]<=coordinate:
			low = middle
		else:
			high = middle
	return lerpf(values[low],values[high],clampf((coordinate-labels[low])/maxf(labels[high]-labels[low],0.000000001),0.0,1.0))

# Backward Euler on the entire material chain: I*theta_ddot + C*theta_dot
# = d/ds(GJ*dtheta/ds). One tridiagonal solve, no welded angular DOF at
# guides. Air/water viscous spin drag uses the rotating-cylinder limit.
# Source is a prescribed angular boundary; tackle end is torque-free.
# Scalar twist is relative to a transported cross-section frame, without
# twist/bend coupling, finite ring friction or tackle rotational inertia.
func step_twist(old_labels: PackedFloat64Array, dt: float, water: bool) -> void:
	var count: int = full_route.size()
	if count<2:
		return
	if twist_angle_rad.size()!=count:
		twist_angle_rad.resize(count)
		twist_speed_radps.resize(count)
		twist_angle_rad.fill(0.0)
		twist_speed_radps.fill(0.0)
	var old_angle: PackedFloat64Array = twist_angle_rad.duplicate()
	var old_speed: PackedFloat64Array = twist_speed_radps.duplicate()
	var old_source: float = twist_source_rad
	twist_source_rad += twist_pending_rad
	twist_pending_rad = 0.0
	var upper := PackedFloat64Array()
	var forward := PackedFloat64Array()
	var reference := PackedFloat64Array()
	upper.resize(count)
	forward.resize(count)
	reference.resize(count)
	var gj: float = torsional_rigidity_nm2()
	var inertia_per_m: float = polar_inertia_per_m()
	var radius: float = diameter_m*0.5
	forward[0] = twist_source_rad
	reference[0] = old_source
	for i in range(1,count):
		var left: float = maxf(edge_rest_m[i-1],0.000001)
		var right: float = maxf(edge_rest_m[i],0.000001) if i<count-1 else 0.0
		var length: float = 0.5*(left+right)
		var inertia: float = inertia_per_m*length
		var wet: float = clampf(0.5-full_route[i].y/maxf(diameter_m,0.000001),0.0,1.0) if water else 0.0
		var viscosity: float = lerpf(0.0000181,0.001,wet)
		var damping: float = 4.0*PI*viscosity*radius*radius*length
		var theta: float = sample_twist(old_angle,old_labels,full_material_m[i])
		var omega: float = sample_twist(old_speed,old_labels,full_material_m[i])
		reference[i] = theta
		var kl: float = gj/left
		var kr: float = gj/right if right>0.0 else 0.0
		var diagonal: float = inertia/(dt*dt)+damping/dt+kl+kr
		var rhs: float = inertia/(dt*dt)*(theta+dt*omega)+damping/dt*theta
		var pivot: float = diagonal+kl*upper[i-1]
		upper[i] = -kr/pivot
		forward[i] = (rhs+kl*forward[i-1])/pivot
	twist_angle_rad[0] = twist_source_rad
	for j in range(count-1):
		var i: int = count-1-j
		twist_angle_rad[i] = forward[i]-(upper[i]*twist_angle_rad[i+1] if i<count-1 else 0.0)
	for i in range(count):
		twist_speed_radps[i] = (twist_angle_rad[i]-reference[i])/dt
	twist_torque_nm.resize(count-1)
	for i in range(count-1):
		twist_torque_nm[i] = gj*(twist_angle_rad[i+1]-twist_angle_rad[i])/maxf(edge_rest_m[i],0.000001)


static func path_length(path: PackedVector3Array) -> float:
	var length: float = 0.0
	for i in range(1,path.size()):
		length += path[i-1].distance_to(path[i])
	return length

func total_rest_m() -> float:
	return deployed_m+guide_reference_m

func free_rest_m() -> float:
	return sampled_length_m

func set_guide_path(path: PackedVector3Array) -> void:
	guide_path = path.duplicate()
	guide_path_m = path_length(path)

func reset(a: Vector3, b: Vector3) -> void:
	reset_routed(PackedVector3Array([a]),b)

func reset_routed(path: PackedVector3Array, b: Vector3) -> void:
	clear()
	set_guide_path(path)
	guide_reference_m = guide_path_m
	deployed_m = maxf(0.1,path[-1].distance_to(b)+0.05)
	sampled_length_m = deployed_m
	last_a = path[-1]
	last_b = b
	var count: int = (path.size()-1)*GUIDE_SEGMENTS+SEGMENTS+1
	full_route.resize(count)
	full_velocities.resize(count)
	edge_rest_m.resize(count-1)
	edge_tension_n.resize(count-1)
	guide_indices.resize(path.size())
	for i in range(path.size()):
		var index: int = i*GUIDE_SEGMENTS
		guide_indices[i] = index
		full_route[index] = path[i]
		if i+1<path.size():
			for j in range(1,GUIDE_SEGMENTS):
				full_route[index+j] = path[i].lerp(path[i+1],float(j)/float(GUIDE_SEGMENTS))
	var tip: int = guide_indices[-1]
	for j in range(1,SEGMENTS+1):
		full_route[tip+j] = path[-1].lerp(b,float(j)/float(SEGMENTS))
	for i in range(count):
		full_velocities[i] = Vector3.ZERO
	allocate_rest_lengths(b)
	publish()
	twist_angle_rad.resize(count)
	twist_speed_radps.resize(count)
	twist_torque_nm.resize(count-1)

# One shared material budget. Frictionless sliding is approximated by
# rebalancing rest length against the current span lengths each step.
# A taut cable has a common axial strain; any surplus is shared, with the
# distal span carrying most slack. No guide span has its own line reservoir.
func allocate_rest_lengths(b: Vector3) -> void:
	var total: float = maxf(0.0001,total_rest_m())
	var chord_sum: float = guide_path_m+guide_path[-1].distance_to(b)
	var taut_scale: float = minf(1.0,total/maxf(chord_sum,0.0001))
	var slack: float = maxf(0.0,total-chord_sum)
	var used: float = 0.0
	for i in range(guide_path.size()-1):
		var chord: float = guide_path[i].distance_to(guide_path[i+1])
		var share: float = chord*taut_scale
		if slack>0.0:
			# Allow actual transverse deflection on the short spans, bounded
			# by available cable, rather than hard-wiring a straight chord.
			var extra: float = minf(slack*chord/maxf(chord_sum,0.0001),chord*0.01)
			share += extra
		share = maxf(0.000001,share)
		for j in range(GUIDE_SEGMENTS):
			edge_rest_m[guide_indices[i]+j] = share/float(GUIDE_SEGMENTS)
		used += share
	sampled_length_m = maxf(0.000001,total-used)
	for j in range(SEGMENTS):
		edge_rest_m[guide_indices[-1]+j] = sampled_length_m/float(SEGMENTS)

func sample_coordinate(values: PackedVector3Array, labels: PackedFloat64Array, coordinate: float) -> Vector3:
	if coordinate<=labels[0]:
		return values[0]
	if coordinate>=labels[-1]:
		return values[-1]
	var low: int = 0
	var high: int = labels.size()-1
	while high-low>1:
		var middle: int = (low+high) >> 1
		if labels[middle]<=coordinate:
			low = middle
		else:
			high = middle
	return values[low].lerp(values[high],clampf((coordinate-labels[low])/maxf(0.00000001,labels[high]-labels[low]),0.0,1.0))

func update_material_labels() -> void:
	full_material_m.resize(full_route.size())
	# The terminal end retains the same material label when the reel winds
	# or pays out. Only the material entering/leaving the spool is changed.
	var far_label: float = 0.0
	var coordinate: float = far_label-total_rest_m()
	full_material_m[0] = coordinate
	for i in range(edge_rest_m.size()):
		coordinate += edge_rest_m[i]
		full_material_m[i+1] = coordinate
	material_origin_m = full_material_m[guide_indices[-1]]

func publish() -> void:
	update_material_labels()
	var tip: int = guide_indices[-1]
	points = full_route.slice(tip)
	speeds = full_velocities.slice(tip)

func step(a: Vector3, b: Vector3, wind: Vector3, dt: float, allow_payout: bool = true, water: bool = false, current: Vector3 = Vector3.ZERO) -> void:
	step_routed(PackedVector3Array([a]),b,wind,dt,allow_payout,water,current)

func step_routed(path: PackedVector3Array, b: Vector3, wind: Vector3, dt: float, payout: bool, water: bool, current: Vector3) -> void:
	if path.is_empty() or guide_indices.size()!=path.size() or full_route.is_empty() or dt<=0.0 or not is_finite(dt):
		return
	var old_labels: PackedFloat64Array = full_material_m.duplicate()
	var old_positions: PackedVector3Array = full_route.duplicate()
	var old_velocities: PackedVector3Array = full_velocities.duplicate()
	set_guide_path(path)
	if payout:
		var required: float = path[-1].distance_to(b)+0.05+guide_path_m-guide_reference_m
		var next_length: float = maxf(deployed_m,required)
		drive_twist_from_reel(0.0,next_length-deployed_m)
		released_m += next_length-deployed_m
		deployed_m = next_length
	allocate_rest_lengths(b)
	update_material_labels()
	var count: int = full_route.size()
	var previous := PackedVector3Array()
	previous.resize(count)
	var inverse_masses := PackedFloat64Array()
	inverse_masses.resize(count)
	var area: float = Physics.area_m2(diameter_m)
	var linear_mass: float = area*density_kgm3
	var pinned := PackedByteArray()
	pinned.resize(count)
	var pin_positions := PackedVector3Array()
	pin_positions.resize(count)
	for i in range(path.size()):
		pinned[guide_indices[i]] = 1
		pin_positions[guide_indices[i]] = path[i]
	pinned[count-1] = 1
	pin_positions[count-1] = b
	# Material slides along the same curve. Resample both position and
	# velocity, including nodes between guides. A contact constrains a
	# spatial position, not a permanently attached piece of monofilament.
	var span: int = 0
	for i in range(count):
		if pinned[i]!=0:
			full_route[i] = pin_positions[i]
			full_velocities[i] = (full_route[i]-old_positions[i])/dt
			previous[i] = full_route[i]
			continue
		while span+1<guide_indices.size() and i>guide_indices[span+1]:
			span += 1
		var left: int = guide_indices[span]
		var right: int = guide_indices[span+1] if span+1<guide_indices.size() else count-1
		var coordinate: float = clampf(full_material_m[i],old_labels[left],old_labels[right])
		var position: Vector3 = sample_coordinate(old_positions,old_labels,coordinate)
		var speed: Vector3 = sample_coordinate(old_velocities,old_labels,coordinate)
		# ALE motion of the sampling mesh follows the current guide anchors.
		# Actual transverse dynamics are still integrated at every node.
		var fraction: float = float(i-left)/float(right-left)
		var advect: Vector3 = (pin_positions[left]-old_positions[left]).lerp(pin_positions[right]-old_positions[right],fraction)
		previous[i] = position+advect
		var length: float = 0.5*(edge_rest_m[i-1]+edge_rest_m[i])
		var mass: float = maxf(0.0000000001,length*linear_mass)
		inverse_masses[i] = 1.0/mass
		var wet: float = clampf(0.5-previous[i].y/maxf(diameter_m,0.00001),0.0,1.0) if water else 0.0
		var fluid_density: float = lerpf(AIR_DENSITY_KGM3,water_density_kgm3,wet)
		var flow: Vector3 = wind.lerp(current,wet)
		var drag: float = 0.5*fluid_density*DRAG_CD*diameter_m*length/mass
		var relative: Vector3 = speed+Vector3.DOWN*Physics.G*(1.0-fluid_density/density_kgm3)*dt-flow
		full_velocities[i] = flow+relative/(1.0+drag*relative.length()*dt)
		full_route[i] = previous[i]+full_velocities[i]*dt
	var multipliers := PackedFloat64Array()
	multipliers.resize(count-1)
	# All edges from the spool to the terminal tackle are solved together.
	for iteration in range(ITERATIONS):
		for j in range(count-1):
			var i: int = j if iteration%2==0 else count-2-j
			var difference: Vector3 = full_route[i+1]-full_route[i]
			var length: float = difference.length()
			if length<0.0000001:
				continue
			var alpha: float = edge_rest_m[i]/(modulus_pa*area*dt*dt)
			var w0: float = inverse_masses[i]
			var w1: float = inverse_masses[i+1]
			var change: float = (-(length-edge_rest_m[i])-alpha*multipliers[i])/(w0+w1+alpha)
			var next_lambda: float = minf(0.0,multipliers[i]+change)
			change = next_lambda-multipliers[i]
			multipliers[i] = next_lambda
			var direction: Vector3 = difference/length
			full_route[i] -= direction*(w0*change)
			full_route[i+1] += direction*(w1*change)
	for i in range(count):
		if pinned[i]==0:
			full_velocities[i] = (full_route[i]-previous[i])/dt
	edge_tension_n.resize(count-1)
	peak_tension_n = 0.0
	for i in range(count-1):
		edge_tension_n[i] = -multipliers[i]/(dt*dt)
		peak_tension_n = maxf(peak_tension_n,edge_tension_n[i])
	guide_reactions_n.resize(path.size())
	assembly_force_n = Vector3.ZERO
	for i in range(path.size()):
		var index: int = guide_indices[i]
		var reaction := Vector3.ZERO
		if index>0:
			reaction += (full_route[index-1]-full_route[index]).normalized()*edge_tension_n[index-1]
		reaction += (full_route[index+1]-full_route[index]).normalized()*edge_tension_n[index]
		guide_reactions_n[i] = reaction
		assembly_force_n += reaction
	var tip: int = guide_indices[-1]
	start_force_n = (full_route[tip+1]-full_route[tip]).normalized()*edge_tension_n[tip]
	end_force_n = (full_route[-2]-full_route[-1]).normalized()*edge_tension_n[-1]
	last_a = path[-1]
	last_b = b
	ticks += 1
	publish()
	step_twist(old_labels,dt,water)

func clear() -> void:
	guide_path.clear()
	guide_indices.clear()
	guide_reactions_n.clear()
	full_route.clear()
	full_velocities.clear()
	full_material_m.clear()
	edge_rest_m.clear()
	edge_tension_n.clear()
	guide_reference_m = 0.0
	guide_path_m = 0.0
	assembly_force_n = Vector3.ZERO
	points.clear()
	speeds.clear()
	deployed_m = 0.1
	sampled_length_m = 0.1
	material_origin_m = 0.0
	released_m = 0.0
	start_force_n = Vector3.ZERO
	end_force_n = Vector3.ZERO
	peak_tension_n = 0.0
	twist_angle_rad.clear()
	twist_speed_radps.clear()
	twist_torque_nm.clear()
	twist_source_rad = 0.0
	twist_pending_rad = 0.0
	ticks = 0
