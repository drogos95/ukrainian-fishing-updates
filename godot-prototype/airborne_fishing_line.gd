extends RefCounted
# One continuous, adaptive-discretization cable from spool/roller to tackle.
# All edges use the same tensile XPBD law and all internal nodes have mass,
# velocity, gravity and fluid drag. Only the source and tackle are fixed.
# Guide crossing nodes can move inside finite apertures in the same solve.
# Preload the stretched strand before solving local excess length.
# Guide friction and ring thickness remain approximations.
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
var guide_radii_m := PackedFloat64Array()
var guide_normals := PackedVector3Array()

func configure_guides(radii: PackedFloat64Array, normals: PackedVector3Array) -> void:
	guide_radii_m = radii.duplicate()
	guide_normals = normals.duplicate()

func guide_radius(i: int) -> float:
	if i<=0 or i>=guide_radii_m.size() or i>=guide_normals.size() or guide_normals[i].length_squared()<0.5:
		return 0.0
	return maxf(0.0,guide_radii_m[i]-diameter_m*0.5)

func project_guide(p: Vector3, center: Vector3, i: int) -> Vector3:
	var radius: float = guide_radius(i)
	if radius<=0.0:
		return center
	var axis: Vector3 = guide_normals[i].normalized()
	var offset: Vector3 = p-center
	return center+(offset-axis*offset.dot(axis)).limit_length(radius)

func guide_contact_valid(i: int, center: Vector3) -> bool:
	if i<0 or i>=guide_indices.size():
		return false
	var p: Vector3 = full_route[guide_indices[i]]
	return p.distance_to(project_guide(p,center,i))<0.0001

# Guide plane removes only normal mobility, not lateral movement.
# Radial inequality is projected within each XPBD sweep.
static func projected_direction(direction: Vector3, axis: Vector3) -> Vector3:
	return direction-axis*direction.dot(axis)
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

# One shared material budget. Frictionless sliding is approximated by
# rebalancing rest length against the current span lengths each step.
# A taut cable has a common axial strain; any surplus is shared, with the
# distal span carrying most slack. No guide span has its own line reservoir.
func allocate_rest_lengths(b: Vector3, crossings: PackedVector3Array = PackedVector3Array()) -> void:
	# The relaxed material budget remains the same. The moving crossings,
	# rather than the ring centres, determine the minimum routed length.
	var route: PackedVector3Array = crossings if crossings.size()==guide_path.size() else guide_path
	var total: float = maxf(0.0001,total_rest_m())
	var chord_sum: float = path_length(route)+route[-1].distance_to(b)
	var taut_scale: float = minf(1.0,total/maxf(chord_sum,0.0001))
	var slack: float = maxf(0.0,total-chord_sum)
	var used: float = 0.0
	for i in range(guide_path.size()-1):
		var chord: float = route[i].distance_to(route[i+1])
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

# For a taut frictionless cable each span already carries T = EA * strain.
# Solving from zero multipliers every tick loses most of this tension on
# short, light edges. Split off the linear term with stiffness T / stretched
# length. Its implicit step is tridiagonal. Eliminate free interior nodes,
# solve the remaining guide displacements inside their apertures, then
# back-substitute. The same particles retain their mass, motion and drag.
func apply_prestress(tension: float, stretch: float, inverse_masses: PackedFloat64Array, dt: float) -> void:
	var count: int = full_route.size()
	var diagonal := PackedFloat64Array()
	var coupling := PackedFloat64Array()
	var rhs := PackedVector3Array()
	var left_link := PackedFloat64Array()
	diagonal.resize(count)
	coupling.resize(count-1)
	rhs.resize(count)
	left_link.resize(count)
	for i in range(count-1):
		var k: float = tension/(stretch*edge_rest_m[i])
		coupling[i] = k
		diagonal[i] += k
		diagonal[i+1] += k
		var load: Vector3 = k*(full_route[i+1]-full_route[i])
		rhs[i] += load
		rhs[i+1] -= load
	for i in range(1,count-1):
		if inverse_masses[i]>0.0:
			diagonal[i] += 1.0/(inverse_masses[i]*dt*dt)
	var tip: int = guide_indices[-1]
	for span in range(guide_indices.size()):
		var left: int = guide_indices[span]
		var right: int = left+GUIDE_SEGMENTS if left<tip else count-1
		for i in range(left+1,right):
			var a: float = coupling[left]/diagonal[i]
			var b: float = coupling[i]/diagonal[i]
			left_link[i] = a
			diagonal[left] -= a*coupling[left]
			diagonal[i+1] -= b*coupling[i]
			rhs[left] += a*rhs[i]
			rhs[i+1] += b*rhs[i]
			coupling[left] = a*coupling[i]
	var offset := PackedVector3Array()
	offset.resize(count)
	for sweep in range(6):
		for j in range(1,guide_indices.size()):
			var g: int = j if sweep%2==0 else guide_indices.size()-j
			var i: int = guide_indices[g]
			if inverse_masses[i]==0.0:
				continue
			var left: int = guide_indices[g-1]
			var right: int = i+GUIDE_SEGMENTS if i<tip else count-1
			var delta: Vector3 = (rhs[i]+coupling[left]*offset[left]+coupling[i]*offset[right])/diagonal[i]
			offset[i] = project_guide(full_route[i]+delta,guide_path[g],g)-full_route[i]
	for span in range(guide_indices.size()):
		var left: int = guide_indices[span]
		var right: int = left+GUIDE_SEGMENTS if left<tip else count-1
		for i in range(right-1,left,-1):
			offset[i] = left_link[i]*offset[left]+(rhs[i]+coupling[i]*offset[i+1])/diagonal[i]
	for i in range(1,count-1):
		full_route[i] += offset[i]

func step_routed(path: PackedVector3Array, b: Vector3, wind: Vector3, dt: float, payout: bool, water: bool, current: Vector3) -> void:
	if path.is_empty() or guide_indices.size()!=path.size() or full_route.is_empty() or dt<=0.0 or not is_finite(dt):
		return
	var old_labels: PackedFloat64Array = full_material_m.duplicate()
	var old_positions: PackedVector3Array = full_route.duplicate()
	var old_velocities: PackedVector3Array = full_velocities.duplicate()
	# Carry crossing offsets along with the rod; no forced rotor phase.
	var crossings: PackedVector3Array = path.duplicate()
	for i in range(1,path.size()):
		if guide_radius(i)>0.0:
			crossings[i] = project_guide(path[i]+old_positions[guide_indices[i]]-guide_path[i],path[i],i)
	set_guide_path(path)
	if payout:
		var required: float = crossings[-1].distance_to(b)+0.05+path_length(crossings)-guide_reference_m
		var next_length: float = maxf(deployed_m,required)
		released_m += next_length-deployed_m
		deployed_m = next_length
	allocate_rest_lengths(b,crossings)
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
	var contact_by_node := PackedInt32Array()
	contact_by_node.resize(count)
	contact_by_node.fill(-1)
	var axes := PackedVector3Array()
	axes.resize(count)
	var radii := PackedFloat64Array()
	radii.resize(path.size())
	for i in range(path.size()):
		var index: int = guide_indices[i]
		contact_by_node[index] = i
		pin_positions[index] = crossings[i]
		radii[i] = guide_radius(i)
		if radii[i]>0.0:
			axes[index] = guide_normals[i].normalized()
		else:
			pinned[index] = 1
	pinned[count-1] = 1
	pin_positions[count-1] = b
	# Material slides along the same curve. Resample both position and
	# velocity, including nodes between guides. A contact constrains a
	# spatial position, not a permanently attached piece of monofilament.
	var span: int = 0
	var cursor := 0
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
		# The material coordinates increase monotonically. One traversal
		# supplies both interpolants, including when the spool pays out.
		while cursor+1<count-1 and old_labels[cursor+1]<=coordinate:
			cursor += 1
		var weight := clampf((coordinate-old_labels[cursor])/maxf(0.00000001,old_labels[cursor+1]-old_labels[cursor]),0.0,1.0)
		var position := old_positions[cursor].lerp(old_positions[cursor+1],weight)
		var speed := old_velocities[cursor].lerp(old_velocities[cursor+1],weight)
		# ALE motion of the sampling mesh follows the current guide anchors.
		# Actual transverse dynamics are still integrated at every node.
		var fraction: float = float(i-left)/float(right-left)
		var advect: Vector3 = (pin_positions[left]-old_positions[left]).lerp(pin_positions[right]-old_positions[right],fraction)
		previous[i] = position+advect
		var contact: int = contact_by_node[i]
		if contact>=0:
			# The crossing has its own spatial velocity on this same cable.
			# The old guide position is advected exactly once.
			previous[i] = crossings[contact]
			speed = projected_direction(old_velocities[i],axes[i])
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
		if contact>=0:
			full_route[i] = project_guide(full_route[i],path[contact],contact)
	# Unilateral residual acts only beyond the stretched reference length.
	var chord_sum: float = path_length(crossings)+crossings[-1].distance_to(b)
	var stretch: float = maxf(1.0,chord_sum/maxf(total_rest_m(),0.0001))
	var preload_n: float = modulus_pa*area*(stretch-1.0)
	if preload_n>0.0:
		apply_prestress(preload_n,stretch,inverse_masses,dt)
	var multipliers := PackedFloat64Array()
	multipliers.resize(count-1)
	# Compliance and guide geometry stay fixed during all 32 sweeps.
	var compliance := PackedFloat64Array()
	compliance.resize(count-1)
	var relaxed := PackedFloat64Array()
	relaxed.resize(count-1)
	var divisor := modulus_pa*area*dt*dt
	for j in range(count-1):
		relaxed[j] = stretch*edge_rest_m[j]
		compliance[j] = relaxed[j]/divisor
	for iteration in range(ITERATIONS):
		var backwards := iteration%2==1
		for j in range(count-1):
			var i: int = count-2-j if backwards else j
			var difference: Vector3 = full_route[i+1]-full_route[i]
			var length: float = difference.length()
			# A slack, unloaded segment cannot produce a compressive
			# force. Re-evaluate next sweep, as its neighbours may pull it.
			if length<0.0000001 or (length<=relaxed[i] and multipliers[i]==0.0):
				continue
			var alpha := compliance[i]
			var direction: Vector3 = difference/length
			var g0 := direction if contact_by_node[i]<0 else projected_direction(direction,axes[i])
			var g1 := direction if contact_by_node[i+1]<0 else projected_direction(direction,axes[i+1])
			var w0: float = inverse_masses[i]
			var w1: float = inverse_masses[i+1]
			var effective: float = w0*direction.dot(g0)+w1*direction.dot(g1)
			var change: float = (-(length-relaxed[i])-alpha*multipliers[i])/(effective+alpha)
			var next_lambda: float = minf(0.0,multipliers[i]+change)
			change = next_lambda-multipliers[i]
			multipliers[i] = next_lambda
			full_route[i] -= g0*(w0*change)
			full_route[i+1] += g1*(w1*change)
		# No rotating target or visual displacement. The adjacent cable
		# forces move the crossing; the ring only constrains its aperture.
		for g in range(1,path.size()):
			if radii[g]>0.0:
				var index: int = guide_indices[g]
				var axis := axes[index]
				var offset := full_route[index]-path[g]
				full_route[index] = path[g]+(offset-axis*offset.dot(axis)).limit_length(radii[g])
	for i in range(count):
		if pinned[i]==0:
			full_velocities[i] = (full_route[i]-previous[i])/dt
	edge_tension_n.resize(count-1)
	peak_tension_n = 0.0
	for i in range(count-1):
		edge_tension_n[i] = preload_n-multipliers[i]/(dt*dt)
		peak_tension_n = maxf(peak_tension_n,edge_tension_n[i])
	guide_reactions_n.resize(path.size())
	assembly_force_n = Vector3.ZERO
	for i in range(path.size()):
		var index: int = guide_indices[i]
		var reaction := Vector3.ZERO
		if index>0:
			reaction += (full_route[index-1]-full_route[index]).normalized()*edge_tension_n[index-1]
		reaction += (full_route[index+1]-full_route[index]).normalized()*edge_tension_n[index]
		if guide_radius(i)>0.0:
			var axis: Vector3 = axes[index]
			var blocked: Vector3 = axis*reaction.dot(axis)
			var offset: Vector3 = full_route[index]-path[i]
			if offset.length()>=guide_radius(i)-0.00001:
				var radial: Vector3 = offset.normalized()
				blocked += radial*maxf(0.0,reaction.dot(radial))
			reaction = blocked
		guide_reactions_n[i] = reaction
		assembly_force_n += reaction
	var tip: int = guide_indices[-1]
	start_force_n = (full_route[tip+1]-full_route[tip]).normalized()*edge_tension_n[tip]
	end_force_n = (full_route[-2]-full_route[-1]).normalized()*edge_tension_n[-1]
	last_a = path[-1]
	last_b = b
	ticks += 1
	publish()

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
	ticks = 0

# While the float is free the terminal leader hangs below its attachment
# and isn't in the rod-to-float constraint. At the strike include this
# existing length in the terminal span, without resetting the spool,
# guide contacts, velocity field or physical clock.
func include_leader(hook: Vector3) -> float:
	if full_route.is_empty() or not hook.is_finite():
		return 0.0
	var joint := full_route[-1]
	var length := joint.distance_to(hook)
	if length<0.001:
		return 0.0
	var old_points := full_route.duplicate()
	var old_v := full_velocities.duplicate()
	var before := full_material_m.duplicate()
	deployed_m += length
	allocate_rest_lengths(hook)
	update_material_labels()
	for i in range(guide_indices[-1]+1,full_route.size()):
		var at := full_material_m[i]+length
		if at<0.0:
			full_route[i] = sample_coordinate(old_points,before,at)
			full_velocities[i] = sample_coordinate(old_v,before,at)
		else:
			full_route[i] = joint.lerp(hook,clampf(at/length,0.0,1.0))
			full_velocities[i] = old_v[-1]
	full_route[-1] = hook
	last_b = hook
	publish()
	return length
