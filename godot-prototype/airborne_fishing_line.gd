extends RefCounted
# One continuous, adaptive-discretization cable from spool/roller to tackle.
# All edges use the same tensile XPBD law and all internal nodes have mass,
# velocity, gravity and fluid drag. Guides are ideal sliding point contacts:
# their positions are prescribed, but material coordinates move through them.
# Persistent rest-length reservoirs communicate through local tensile force.
# No prescribed sag or per-frame chord-based rest-length allocation.
# Finite circular guide apertures constrain the crossing, without locking it
# to the centre. Friction, ring thickness and measured dimensions are pending.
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
# Persistent material length between each pair of sliding contacts.
var span_rest_m: PackedFloat64Array = PackedFloat64Array()
var guide_flow_mps: PackedFloat64Array = PackedFloat64Array()
var previous_budget_m: float = 0.0
const MIN_SPAN_M: float = 0.0001
const SLIDE_SWEEPS: int = 8
# Provisional small lip resistance, in newtons, for an open spinning reel.
# Not a measured value for a specific reel.
var open_bail_resistance_n: float = 0.02
# The same circular cross-section determines bending rigidity EI.
# No visual smoothing or imposed sag shape.
func bending_rigidity_nm2() -> float:
	return modulus_pa*PI*pow(diameter_m,4.0)/64.0
var guide_indices: PackedInt32Array = PackedInt32Array()
# Configured apertures are geometry inputs; zero radius means fixed contact.
# Index zero is always the spool/roller boundary.
var aperture_radii_m := PackedFloat64Array()
var aperture_normals := PackedVector3Array()

func configure_apertures(radii: PackedFloat64Array, normals: PackedVector3Array) -> void:
	aperture_radii_m = radii.duplicate()
	aperture_normals = normals.duplicate()

func aperture_radius(i: int) -> float:
	if i<=0 or i>=aperture_radii_m.size() or i>=aperture_normals.size() or aperture_normals[i].length_squared()<0.5:
		return 0.0
	return maxf(0.0,aperture_radii_m[i]-diameter_m*0.5)

static func project_aperture(point: Vector3, center: Vector3, normal: Vector3, radius: float) -> Vector3:
	var axis: Vector3 = normal.normalized()
	var offset: Vector3 = point-center
	offset -= axis*offset.dot(axis)
	return center+offset.limit_length(maxf(0.0,radius))

func contact_inside(i: int, center: Vector3, tolerance: float = 0.0001) -> bool:
	if i<0 or i>=guide_indices.size():
		return false
	var position: Vector3 = full_route[guide_indices[i]]
	var radius: float = aperture_radius(i)
	if radius<=0.0:
		return position.distance_to(center)<=tolerance
	return position.distance_to(project_aperture(position,center,aperture_normals[i],radius))<=tolerance

# Allowed inverse-mass mobility for a crossing in the guide plane.
# The rim inequality is projected after each nonlinear solve.
static func mobility(direction: Vector3, inverse_mass: float, axis: Vector3) -> Vector3:
	return (direction-axis*direction.dot(axis))*inverse_mass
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
# Correction of the predicted tackle position by the same XPBD constraints.
var terminal_correction_m: Vector3 = Vector3.ZERO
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

# Inspect the actual simulated curve, not the drawn line or an imposed sag.
# A slack cable can legitimately fold, so these metrics are diagnostic.
func span_geometry(i: int) -> Dictionary:
	if i<0 or i>=guide_indices.size():
		return {}
	var begin: int = guide_indices[i]
	var end: int = guide_indices[i+1] if i+1<guide_indices.size() else full_route.size()-1
	var a: Vector3 = full_route[begin]
	var b: Vector3 = full_route[end]
	var chord: float = a.distance_to(b)
	var axis: Vector3 = (b-a).normalized()
	var arc: float = 0.0
	var sag: float = 0.0
	var turn: float = 0.0
	var min_tension: float = INF
	var backwards: float = 0.0
	for j in range(begin,end):
		var edge: Vector3 = full_route[j+1]-full_route[j]
		arc += edge.length()
		backwards += maxf(0.0,-edge.dot(axis))
		min_tension = minf(min_tension,edge_tension_n[j])
		var displacement: Vector3 = full_route[j+1]-a
		sag = maxf(sag,(displacement-axis*displacement.dot(axis)).length())
		if j>begin:
			var prior: Vector3 = full_route[j]-full_route[j-1]
			if prior.length_squared()>0.000000000001 and edge.length_squared()>0.000000000001:
				turn = maxf(turn,prior.angle_to(edge))
	return {"chord_m":chord,"arc_m":arc,"rest_m":span_rest_m[i],"sag_m":sag,"backwards_m":backwards,"turn_rad":turn,"min_tension_n":min_tension}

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
	span_rest_m.resize(path.size())
	guide_flow_mps.resize(path.size())
	for i in range(path.size()-1):
		span_rest_m[i] = path[i].distance_to(path[i+1])
	span_rest_m[-1] = deployed_m
	previous_budget_m = total_rest_m()
	write_edge_lengths()
	publish()

# Rest length only enters or leaves at the spool boundary. A fixed total
# length does not change when a rod bends or a contact moves.
func apply_spool_boundary() -> void:
	var delta: float = total_rest_m()-previous_budget_m
	if delta>=0.0:
		span_rest_m[0] += delta
	else:
		var remaining: float = -delta
		for i in range(span_rest_m.size()):
			var removed: float = minf(remaining,maxf(0.0,span_rest_m[i]-MIN_SPAN_M))
			span_rest_m[i] -= removed
			remaining -= removed
			if remaining<=0.00000001:
				break
	previous_budget_m = total_rest_m()

func write_edge_lengths() -> void:
	for i in range(span_rest_m.size()):
		var begin: int = guide_indices[i]
		var count: int = GUIDE_SEGMENTS if i+1<span_rest_m.size() else SEGMENTS
		for j in range(count):
			edge_rest_m[begin+j] = span_rest_m[i]/float(count)
	sampled_length_m = span_rest_m[-1]

# Current physical arc length, including moving contact positions. No
# straight-span assumption; slack already present in the curve is retained.
func measured_span(i: int, path: PackedVector3Array, b: Vector3) -> float:
	var begin: int = guide_indices[i]
	var end: int = guide_indices[i+1] if i+1<guide_indices.size() else full_route.size()-1
	var previous: Vector3 = path[i]
	var length: float = 0.0
	for j in range(begin+1,end):
		length += previous.distance_to(full_route[j])
		previous = full_route[j]
	var terminal: Vector3 = path[i+1] if i+1<path.size() else b
	return length+previous.distance_to(terminal)

# Implicit frictionless slip: tension is EA * positive strain. Local
# exchange tends toward equal tensile strain between adjacent spans.
# If both spans are slack there is no tensile drive, so no length is moved.
# The finite relaxation rate is derived from the longitudinal wave speed;
# this is an overdamped approximation rather than a prescribed animation.
func slide_material(path: PackedVector3Array, b: Vector3, dt: float) -> void:
	var arc := PackedFloat64Array()
	arc.resize(span_rest_m.size())
	for i in range(arc.size()):
		arc[i] = measured_span(i,path,b)
	guide_flow_mps.fill(0.0)
	var wave_speed: float = sqrt(modulus_pa/density_kgm3)
	var chord_sum: float = path_length(path)+path[-1].distance_to(b)
	# When the entire relaxed material budget is shorter than the minimum
	# geometric path, the cable cannot contain an unloaded slack reservoir
	# at equilibrium. In the frictionless quasistatic axial approximation,
	# minimizing sum(EA * (arc-rest)^2 / (2*rest)) with fixed total rest
	# gives one common positive strain. Use actual curved arc lengths.
	# This changes material coordinates only, never the spatial shape.
	if total_rest_m()<chord_sum and chord_sum/wave_speed<=dt:
		var arc_sum: float = 0.0
		for length in arc:
			arc_sum += length
		var total: float = total_rest_m()
		var prefix_change: float = 0.0
		for i in range(span_rest_m.size()):
			var target: float = total*arc[i]/maxf(arc_sum,0.00000001)
			var change: float = target-span_rest_m[i]
			span_rest_m[i] = target
			prefix_change += change
			if i+1<span_rest_m.size():
				guide_flow_mps[i+1] = prefix_change/dt
		write_edge_lengths()
		# ALE material coordinates inside each span use the same strain.
		# This is an axial equilibrium approximation at a timestep longer
		# than the transit time, not a new stiffness or visual straightener.
		for i in range(span_rest_m.size()):
			var begin: int = guide_indices[i]
			var end: int = guide_indices[i+1] if i+1<guide_indices.size() else full_route.size()-1
			var terminal: Vector3 = path[i+1] if i+1<path.size() else b
			var previous: Vector3 = path[i]
			for j in range(begin,end):
				var next: Vector3 = terminal if j==end-1 else full_route[j+1]
				edge_rest_m[j] = span_rest_m[i]*previous.distance_to(next)/maxf(arc[i],0.00000001)
				previous = next
		return
	for iteration in range(SLIDE_SWEEPS):
		for j in range(1,span_rest_m.size()):
			var i: int = j if iteration%2==0 else span_rest_m.size()-j
			var left: float = span_rest_m[i-1]
			var right: float = span_rest_m[i]
			var strain_left: float = maxf(0.0,arc[i-1]/maxf(left,MIN_SPAN_M)-1.0)
			var strain_right: float = maxf(0.0,arc[i]/maxf(right,MIN_SPAN_M)-1.0)
			if absf(strain_left-strain_right)<0.000000001:
				continue
			var sum: float = left+right
			var target_left: float
			if sum>=arc[i-1]+arc[i]:
				# Relieve the taut side only; never redistribute unused slack
				# just to make the geometry look a particular way.
				target_left = arc[i-1] if strain_left>strain_right else sum-arc[i]
			else:
				target_left = sum*arc[i-1]/maxf(0.00000001,arc[i-1]+arc[i])
			var fraction: float = 1.0-exp(-wave_speed*dt/(float(SLIDE_SWEEPS)*maxf(sum,MIN_SPAN_M)))
			var transfer: float = clampf((target_left-left)*fraction,MIN_SPAN_M-left,right-MIN_SPAN_M)
			span_rest_m[i-1] += transfer
			span_rest_m[i] -= transfer
			guide_flow_mps[i] += transfer/dt
	write_edge_lengths()

# Open spool supply follows endpoint separation and actual previous
# tensile stress. Do not feed against the jagged arc of the remeshed
# prediction: that can create a positive feedback loop of excess material.
func feed_open_bail(path: PackedVector3Array, b: Vector3, dt: float) -> void:
	var ea: float = modulus_pa*Physics.area_m2(diameter_m)
	var allowed_strain: float = open_bail_resistance_n/maxf(ea,0.00001)
	var supplied: float = 0.0
	var downstream: float = 0.0
	for j in range(span_rest_m.size()):
		var i: int = span_rest_m.size()-1-j
		var terminal: Vector3 = path[i+1] if i+1<path.size() else b
		var chord: float = path[i].distance_to(terminal)
		# A necessary lower bound for the available relaxed length, not
		# a target shape or redistribution of existing slack.
		var required: float = chord/(1.0+allowed_strain)
		var demand: float = maxf(0.0,required-span_rest_m[i])
		span_rest_m[i] += demand
		downstream += demand
		guide_flow_mps[i] -= downstream/dt
		supplied += demand
	deployed_m += supplied
	released_m += supplied
	previous_budget_m += supplied
	write_edge_lengths()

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

# Solve the linearized XPBD constraints as a coupled tridiagonal system.
# Adjacent edges share a node; fixed guide contacts give zero off-diagonal
# entries. Double precision in the matrix matters for thin line + heavy tackle.
# Active-set projection removes compressive forces, never pushes the cable.
func solve_tensile_system(multipliers: PackedFloat64Array, inverse_masses: PackedFloat64Array, plane_axes: PackedVector3Array, area: float, dt: float) -> PackedFloat64Array:
	var n: int = edge_rest_m.size()
	var diagonal := PackedFloat64Array()
	var off := PackedFloat64Array()
	var rhs := PackedFloat64Array()
	var directions := PackedVector3Array()
	var active := PackedByteArray()
	var result := PackedFloat64Array()
	diagonal.resize(n)
	off.resize(n)
	rhs.resize(n)
	directions.resize(n)
	active.resize(n)
	result.resize(n)
	active.fill(1)
	for i in range(n):
		var diff: Vector3 = full_route[i+1]-full_route[i]
		var length: float = diff.length()
		directions[i] = diff/length if length>0.00000001 else Vector3.ZERO
		var alpha: float = edge_rest_m[i]/(modulus_pa*area*dt*dt)
		var effective: float = directions[i].dot(mobility(directions[i],inverse_masses[i],plane_axes[i])+mobility(directions[i],inverse_masses[i+1],plane_axes[i+1]))
		diagonal[i] = maxf(0.0000000001,alpha+effective)
		rhs[i] = -(length-edge_rest_m[i])+effective*multipliers[i]
		if i>0:
			off[i] = -directions[i-1].dot(mobility(directions[i],inverse_masses[i],plane_axes[i]))
	for i in range(n):
		if i>0:
			rhs[i] += off[i]*multipliers[i-1]
		if i+1<n:
			rhs[i] += off[i+1]*multipliers[i+1]
	# Unknown is the new multiplier rather than its increment. When an
	# inequality is inactive its new multiplier is exactly zero.
	var upper := PackedFloat64Array()
	var forward := PackedFloat64Array()
	upper.resize(n)
	forward.resize(n)
	for pass_index in range(2*n+1):
		for i in range(n):
			if active[i]==0:
				upper[i] = 0.0
				forward[i] = 0.0
				continue
			var lower: float = off[i] if i>0 and active[i-1]!=0 else 0.0
			var next: float = off[i+1] if i+1<n and active[i+1]!=0 else 0.0
			var pivot: float = maxf(0.0000000001,diagonal[i]-(lower*upper[i-1] if i>0 else 0.0))
			upper[i] = next/pivot
			forward[i] = (rhs[i]-(lower*forward[i-1] if i>0 else 0.0))/pivot
		for j in range(n):
			var i: int = n-1-j
			result[i] = forward[i]-(upper[i]*result[i+1] if i+1<n else 0.0) if active[i]!=0 else 0.0
		# Correct the active set in both directions. An edge that was
		# temporarily slack can become tensile when another edge is released.
		var changed: bool = false
		for i in range(n):
			if active[i]!=0 and result[i]>0.0:
				active[i] = 0
				changed = true
		if not changed:
			var worst: float = 0.00000001
			var add: int = -1
			for i in range(n):
				if active[i]!=0:
					continue
				var gradient: float = -rhs[i]
				if i>0:
					gradient += off[i]*result[i-1]
				if i+1<n:
					gradient += off[i+1]*result[i+1]
				if gradient>worst:
					worst = gradient
					add = i
			if add<0:
				break
			active[add] = 1
	var corrections := PackedVector3Array()
	corrections.resize(n+1)
	for i in range(n):
		result[i] = minf(0.0,result[i])
		var delta: float = result[i]-multipliers[i]
		var correction: Vector3 = directions[i]*delta
		corrections[i] -= mobility(correction,inverse_masses[i],plane_axes[i])
		corrections[i+1] += mobility(correction,inverse_masses[i+1],plane_axes[i+1])
	for i in range(n+1):
		full_route[i] += corrections[i]
	return result

# Discrete elastic bending energy: (EI / mean rest length) * angle^2 / 2.
# XPBD angle constraint acts on the very same nodes and permitted contact
# mobility as axial tension. It cannot create length or animate vertices.
func solve_bending(lambda: PackedFloat64Array, inverse_masses: PackedFloat64Array, plane_axes: PackedVector3Array, dt: float) -> void:
	var ei: float = bending_rigidity_nm2()
	for i in range(1,full_route.size()-1):
		var left: Vector3 = full_route[i]-full_route[i-1]
		var right: Vector3 = full_route[i+1]-full_route[i]
		var l: float = left.length()
		var r: float = right.length()
		if l<0.000001 or r<0.000001:
			continue
		var u: Vector3 = left/l
		var v: Vector3 = right/r
		var cosine: float = clampf(u.dot(v),-1.0,1.0)
		var sine: float = u.cross(v).length()
		if sine<0.000001:
			continue
		var angle: float = atan2(sine,cosine)
		var g0: Vector3 = (v-u*cosine)/(l*sine)
		var g2: Vector3 = (v*cosine-u)/(r*sine)
		var g1: Vector3 = -g0-g2
		var w0: Vector3 = mobility(g0,inverse_masses[i-1],plane_axes[i-1])
		var w1: Vector3 = mobility(g1,inverse_masses[i],plane_axes[i])
		var w2: Vector3 = mobility(g2,inverse_masses[i+1],plane_axes[i+1])
		var alpha: float = 0.5*(edge_rest_m[i-1]+edge_rest_m[i])/(maxf(ei,0.000000000001)*dt*dt)
		var delta: float = (-angle-alpha*lambda[i])/(alpha+g0.dot(w0)+g1.dot(w1)+g2.dot(w2))
		lambda[i] += delta
		full_route[i-1] += w0*delta
		full_route[i] += w1*delta
		full_route[i+1] += w2*delta

# Implicit velocity stabilization for under-resolved transverse elastic
# modes. For a taut strand the geometric tangent stiffness is T/L.
# Backward-Euler filtering of the old transverse velocity solves
# (M + dt^2 K_geo) v_filtered = M v_old, with moving contact boundaries.
# This dissipates unresolved numerical oscillations, not static sag.
# No position is changed here, and slack edges have zero tensile stiffness.
func stabilize_transverse_velocity(velocities: PackedVector3Array, old_positions: PackedVector3Array, crossings: PackedVector3Array, b: Vector3, dt: float) -> PackedVector3Array:
	var filtered: PackedVector3Array = velocities.duplicate()
	var area: float = Physics.area_m2(diameter_m)
	var linear_mass: float = area*density_kgm3
	for span in range(guide_indices.size()):
		var begin: int = guide_indices[span]
		var end: int = guide_indices[span+1] if span+1<guide_indices.size() else old_positions.size()-1
		var n: int = end-begin-1
		if n<=0:
			continue
		var axis: Vector3 = (old_positions[end]-old_positions[begin]).normalized()
		if axis.length_squared()<0.5:
			continue
		var arc: float = 0.0
		var rest: float = 0.0
		for j in range(begin,end):
			arc += old_positions[j].distance_to(old_positions[j+1])
			rest += edge_rest_m[j]
		var tension: float = modulus_pa*area*maxf(0.0,arc/maxf(rest,0.00000001)-1.0)
		if tension<=0.000000001:
			continue
		var left_speed: Vector3 = (crossings[span]-old_positions[begin])/dt
		var terminal: Vector3 = crossings[span+1] if span+1<crossings.size() else b
		var right_speed: Vector3 = (terminal-old_positions[end])/dt
		var upper := PackedFloat64Array()
		var forward := PackedVector3Array()
		upper.resize(n)
		forward.resize(n)
		for j in range(n):
			var i: int = begin+j+1
			var mass: float = maxf(0.0000000001,linear_mass*0.5*(edge_rest_m[i-1]+edge_rest_m[i]))
			var kl: float = dt*dt*tension/maxf(edge_rest_m[i-1],0.000001)
			var kr: float = dt*dt*tension/maxf(edge_rest_m[i],0.000001)
			var lower: float = -kl if j>0 else 0.0
			var next: float = -kr if j+1<n else 0.0
			var rhs: Vector3 = velocities[i]*mass
			if j==0:
				rhs += kl*left_speed
			if j==n-1:
				rhs += kr*right_speed
			var pivot: float = mass+kl+kr-(lower*upper[j-1] if j>0 else 0.0)
			upper[j] = next/pivot
			forward[j] = (rhs-(lower*forward[j-1] if j>0 else Vector3.ZERO))/pivot
		var next_velocity := Vector3.ZERO
		for j in range(n-1,-1,-1):
			var i: int = begin+j+1
			var v: Vector3 = forward[j]-upper[j]*next_velocity
			next_velocity = v
			# Keep tangential material transport unchanged.
			filtered[i] = v-axis*v.dot(axis)+axis*velocities[i].dot(axis)
	return filtered

# Axial wave transit shorter than dt: use the quasistatic, frictionless
# material equilibrium, with one common tensile force EA*(arc/rest-1).
# Solve spatial inertia and the gradient of this elastic energy implicitly;
# do not impose a straight chord, a sag limit or a specified tension.
func short_taut_energy(positions: PackedVector3Array, predicted: PackedVector3Array, inverse_masses: PackedFloat64Array, ea: float, dt: float) -> float:
	var extension: float = maxf(0.0,path_length(positions)-total_rest_m())
	var energy: float = 0.5*ea*extension*extension/maxf(total_rest_m(),0.00000001)
	for i in range(positions.size()):
		if inverse_masses[i]>0.0:
			energy += positions[i].distance_squared_to(predicted[i])/(2.0*inverse_masses[i]*dt*dt)
	return energy

func solve_short_taut(predicted: PackedVector3Array, inverse_masses: PackedFloat64Array, path: PackedVector3Array, area: float, dt: float, terminal_min_y: float) -> float:
	var ea: float = modulus_pa*area
	var count: int = full_route.size()
	# Fixed contact nodes divide the tridiagonal coordinate solve into
	# intervals, but all intervals share the same material energy/tension.
	# A mobile aperture crossing is updated by its local force balance.
	for iteration in range(20):
		var old: PackedVector3Array = full_route.duplicate()
		var tension: float = ea*maxf(0.0,path_length(old)/maxf(total_rest_m(),0.00000001)-1.0)
		var stiffness := PackedFloat64Array()
		stiffness.resize(count-1)
		for i in range(count-1):
			stiffness[i] = tension/maxf(old[i].distance_to(old[i+1]),0.000001)
		var candidate: PackedVector3Array = old.duplicate()
		for span in range(guide_indices.size()):
			var begin: int = guide_indices[span]
			var end: int = guide_indices[span+1] if span+1<guide_indices.size() else count-1
			var free_terminal: bool = end==count-1 and inverse_masses[end]>0.0
			var n: int = end-begin-1+(1 if free_terminal else 0)
			if n<=0:
				continue
			var upper := PackedFloat64Array()
			var forward := PackedVector3Array()
			upper.resize(n)
			forward.resize(n)
			for j in range(n):
				var i: int = begin+j+1
				var inertia: float = 1.0/(inverse_masses[i]*dt*dt)
				var kl: float = stiffness[i-1]
				var kr: float = stiffness[i] if i<count-1 else 0.0
				var lower: float = -kl if j>0 else 0.0
				var next: float = -kr if j+1<n else 0.0
				var rhs: Vector3 = predicted[i]*inertia
				if j==0:
					rhs += kl*old[begin]
				if j==n-1 and not free_terminal:
					rhs += kr*old[end]
				var pivot: float = inertia+kl+kr-(lower*upper[j-1] if j>0 else 0.0)
				upper[j] = next/pivot
				forward[j] = (rhs-(lower*forward[j-1] if j>0 else Vector3.ZERO))/pivot
			var next_position := Vector3.ZERO
			for j in range(n-1,-1,-1):
				var i: int = begin+j+1
				candidate[i] = forward[j]-upper[j]*next_position
				next_position = candidate[i]
		for g in range(1,guide_indices.size()):
			var i: int = guide_indices[g]
			var radius: float = aperture_radius(g)
			if radius<=0.0:
				continue
			var inertia: float = 1.0/(inverse_masses[i]*dt*dt)
			var kl: float = stiffness[i-1]
			var kr: float = stiffness[i]
			var equilibrium: Vector3 = (inertia*predicted[i]+kl*candidate[i-1]+kr*candidate[i+1])/(inertia+kl+kr)
			candidate[i] = project_aperture(equilibrium,path[g],aperture_normals[g],radius)
		if inverse_masses[count-1]>0.0:
			candidate[-1].y = maxf(candidate[-1].y,terminal_min_y)
		# Lagged stiffness may overshoot when the tension changes. Accept
		# only a descent of the actual elastic + inertial energy.
		var energy: float = short_taut_energy(old,predicted,inverse_masses,ea,dt)
		var accepted: bool = false
		var max_change: float = 0.0
		var fraction: float = 1.0
		for attempt in range(14):
			var trial: PackedVector3Array = old.duplicate()
			max_change = 0.0
			for i in range(count):
				trial[i] = old[i].lerp(candidate[i],fraction)
				max_change = maxf(max_change,old[i].distance_to(trial[i]))
			if short_taut_energy(trial,predicted,inverse_masses,ea,dt)<=energy+0.000000000001:
				full_route = trial
				accepted = true
				break
			fraction *= 0.5
		if not accepted or max_change<0.0000002:
			break
	var arc: float = path_length(full_route)
	var tension: float = ea*maxf(0.0,arc/maxf(total_rest_m(),0.00000001)-1.0)
	if tension<=0.0:
		full_route = predicted.duplicate()
		return -1.0
	# Recover material coordinates from uniform strain of the solved curve.
	# Every edge retains its geometric displacement from the force solve.
	var total: float = total_rest_m()
	var prefix_change: float = 0.0
	for s in range(guide_indices.size()):
		var begin: int = guide_indices[s]
		var end: int = guide_indices[s+1] if s+1<guide_indices.size() else count-1
		var rest: float = 0.0
		for i in range(begin,end):
			edge_rest_m[i] = total*full_route[i].distance_to(full_route[i+1])/arc
			rest += edge_rest_m[i]
		prefix_change += rest-span_rest_m[s]
		span_rest_m[s] = rest
		if s+1<guide_indices.size():
			guide_flow_mps[s+1] += prefix_change/dt
	sampled_length_m = span_rest_m[-1]
	return tension

func step(a: Vector3, b: Vector3, wind: Vector3, dt: float, allow_payout: bool = true, water: bool = false, current: Vector3 = Vector3.ZERO) -> void:
	step_routed(PackedVector3Array([a]),b,wind,dt,allow_payout,water,current)

func step_routed(path: PackedVector3Array, b: Vector3, wind: Vector3, dt: float, payout: bool, water: bool, current: Vector3, terminal_mass_kg: float = 0.0, terminal_min_y: float = -INF) -> void:
	if path.is_empty() or guide_indices.size()!=path.size() or full_route.is_empty() or dt<=0.0 or not is_finite(dt):
		return
	var old_labels: PackedFloat64Array = full_material_m.duplicate()
	var old_positions: PackedVector3Array = full_route.duplicate()
	var old_velocities: PackedVector3Array = full_velocities.duplicate()
	# Preserve the previous crossing offset as the guide moves with the rod.
	var crossings: PackedVector3Array = path.duplicate()
	for i in range(1,path.size()):
		var radius: float = aperture_radius(i)
		if radius>0.0:
			var old_offset: Vector3 = old_positions[guide_indices[i]]-guide_path[i]
			crossings[i] = project_aperture(path[i]+old_offset,path[i],aperture_normals[i],radius)
	set_guide_path(path)
	apply_spool_boundary()
	# Feed before local slip so a temporary predicted stretch does not
	# relocate metres of slack from the distal line into short guide spans.
	if payout:
		feed_open_bail(crossings,b,dt)
	else:
		slide_material(crossings,b,dt)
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
	var plane_axes := PackedVector3Array()
	plane_axes.resize(count)
	var guide_by_node := PackedInt32Array()
	guide_by_node.resize(count)
	guide_by_node.fill(-1)
	for i in range(path.size()):
		var index: int = guide_indices[i]
		guide_by_node[index] = i
		var radius: float = aperture_radius(i)
		pinned[index] = 0 if radius>0.0 else 1
		pin_positions[index] = crossings[i]
		if radius>0.0:
			plane_axes[index] = aperture_normals[i].normalized()
	# A cast trajectory can prescribe the endpoint. Once landed, the tackle
	# is a massive terminal particle, not a separately force-driven anchor.
	var dynamic_terminal: bool = terminal_mass_kg>0.0
	pinned[count-1] = 0 if dynamic_terminal else 1
	pin_positions[count-1] = b
	terminal_correction_m = Vector3.ZERO
	# Transport material velocity before the implicit stabilization.
	var transported_velocities: PackedVector3Array = old_velocities.duplicate()
	for i in range(1,count-1):
		if guide_by_node[i]>=0:
			continue
		var tangent: Vector3 = (old_positions[i+1]-old_positions[i-1]).normalized()
		var transported: Vector3 = sample_coordinate(old_velocities,old_labels,full_material_m[i])
		transported_velocities[i] = transported-tangent*transported.dot(tangent)+tangent*old_velocities[i].dot(tangent)
	var chord_sum: float = path_length(crossings)+crossings[-1].distance_to(b)
	var short_taut: bool = not payout and total_rest_m()<chord_sum and chord_sum/sqrt(modulus_pa/density_kgm3)<=dt
	var stable_velocities: PackedVector3Array = transported_velocities if short_taut else stabilize_transverse_velocity(transported_velocities,old_positions,crossings,b,dt)
	# The axial constraints and guide slip determine the next geometry.
	for i in range(count):
		if i==count-1 and dynamic_terminal:
			full_route[i] = b
			previous[i] = b
			inverse_masses[i] = 1.0/terminal_mass_kg
			continue
		if pinned[i]!=0:
			full_route[i] = pin_positions[i]
			full_velocities[i] = (full_route[i]-old_positions[i])/dt
			previous[i] = full_route[i]
			continue
		var position: Vector3 = old_positions[i]
		var speed: Vector3 = stable_velocities[i]
		var contact: int = guide_by_node[i]
		if contact>=0:
			position = crossings[contact]
			# Contact nodes store crossing velocity, not strand velocity.
			speed = old_velocities[i]-plane_axes[i]*old_velocities[i].dot(plane_axes[i])
		previous[i] = position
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
			full_route[i] = project_aperture(full_route[i],path[contact],plane_axes[i],aperture_radius(contact))
	var multipliers := PackedFloat64Array()
	multipliers.resize(count-1)
	var bend_multipliers := PackedFloat64Array()
	bend_multipliers.resize(count)
	var common_tension: float = -1.0
	if short_taut:
		# Retain the physical bend correction in the predicted state;
		# axial equilibrium then solves inertia and tension together.
		solve_bending(bend_multipliers,inverse_masses,plane_axes,dt)
		for g in range(1,path.size()):
			var radius: float = aperture_radius(g)
			if radius>0.0:
				var index: int = guide_indices[g]
				full_route[index] = project_aperture(full_route[index],path[g],plane_axes[index],radius)
		if dynamic_terminal:
			full_route[-1].y = maxf(full_route[-1].y,terminal_min_y)
		common_tension = solve_short_taut(full_route.duplicate(),inverse_masses,path,area,dt,terminal_min_y)
	if common_tension>=0.0:
		multipliers.fill(-common_tension*dt*dt)
	else:
		# Simultaneous longitudinal solve: avoids the slow force propagation of
		# local Gauss-Seidel when tackle mass dwarfs the line-node mass.
		for iteration in range(24):
			solve_bending(bend_multipliers,inverse_masses,plane_axes,dt)
			multipliers = solve_tensile_system(multipliers,inverse_masses,plane_axes,area,dt)
			for i in range(1,path.size()):
				var radius: float = aperture_radius(i)
				if radius>0.0:
					var index: int = guide_indices[i]
					full_route[index] = project_aperture(full_route[index],path[i],plane_axes[index],radius)
			# Unilateral bed contact participates in each solver sweep.
			if dynamic_terminal and full_route[-1].y<terminal_min_y:
				full_route[-1].y = terminal_min_y
			# Check the actual complementarity residual after contact projection.
			# For active constraints C + alpha*lambda = 0; slack C <= 0.
			if iteration>=11:
				var residual: float = 0.0
				for i in range(count-1):
					var c: float = full_route[i].distance_to(full_route[i+1])-edge_rest_m[i]
					var alpha: float = edge_rest_m[i]/(modulus_pa*area*dt*dt)
					var error: float = absf(c+alpha*multipliers[i]) if multipliers[i]<0.0 else maxf(0.0,c)
					residual = maxf(residual,error)
				if residual<0.00001:
					break
	if dynamic_terminal:
		terminal_correction_m = full_route[-1]-b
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
		# Only the component blocked by the guide is transferred to the blank.
		# Interior tangential motion remains free; at the rim only outward
		# radial force is additionally blocked.
		var radius: float = aperture_radius(i)
		if radius>0.0:
			var axis: Vector3 = plane_axes[index]
			var blocked: Vector3 = axis*reaction.dot(axis)
			var offset: Vector3 = full_route[index]-path[i]
			if offset.length()>=radius-0.00001:
				var radial: Vector3 = offset.normalized()
				blocked += radial*maxf(0.0,reaction.dot(radial))
			reaction = blocked
		guide_reactions_n[i] = reaction
		assembly_force_n += reaction
	var tip: int = guide_indices[-1]
	start_force_n = (full_route[tip+1]-full_route[tip]).normalized()*edge_tension_n[tip]
	end_force_n = (full_route[-2]-full_route[-1]).normalized()*edge_tension_n[-1]
	last_a = path[-1]
	last_b = full_route[-1]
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
	span_rest_m.clear()
	guide_flow_mps.clear()
	previous_budget_m = 0.0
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
	terminal_correction_m = Vector3.ZERO
	ticks = 0
