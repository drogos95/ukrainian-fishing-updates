extends RefCounted
# One routed cable: spool/roller, frictionless sliding guides and dynamic free span.
# Historical filename retained for update-pack compatibility. Uniform remeshing
# and endpoint coupling are reduced-order approximations, not full contact physics.
const Physics = preload("res://fishing_physics.gd")
const SEGMENTS: int = 16
const ITERATIONS: int = 32
const DIAMETER_M: float = 0.0003
const DENSITY_KGM3: float = 1140.0
const ELASTIC_MODULUS_PA: float = 1.0e9
const AIR_DENSITY_KGM3: float = 1.225
const DRAG_CD: float = 1.2
var points: PackedVector3Array = PackedVector3Array()
var speeds: PackedVector3Array = PackedVector3Array()
var deployed_m: float = 0.1
var released_m: float = 0.0
# Material coordinate at the tip, measured along the line in metres.
# Increasing this coordinate removes material at the tip; decreasing adds it.
var material_origin_m: float = 0.0
var sampled_length_m: float = 0.1
var last_a: Vector3 = Vector3.ZERO
var last_b: Vector3 = Vector3.ZERO
var start_force_n: Vector3 = Vector3.ZERO
var end_force_n: Vector3 = Vector3.ZERO
var ticks: int = 0
var water_density_kgm3: float = 1000.0
var diameter_m: float = DIAMETER_M
var density_kgm3: float = DENSITY_KGM3
var modulus_pa: float = ELASTIC_MODULUS_PA
# Guided spans are analytically eliminated from the dynamic degrees of freedom:
# their prescribed path, rest-length budget, axial compliance and reactions
# remain in this solver. Guides are frictionless point contacts for now.
var guide_path: PackedVector3Array = PackedVector3Array()
var guide_reactions_n: PackedVector3Array = PackedVector3Array()
var guide_reference_m: float = 0.0
var guide_path_m: float = 0.0
var assembly_force_n: Vector3 = Vector3.ZERO
var full_route: PackedVector3Array = PackedVector3Array()
var full_material_m: PackedFloat64Array = PackedFloat64Array()

static func path_length(path: PackedVector3Array) -> float:
	var length: float = 0.0
	for i in range(1,path.size()):
		length += path[i-1].distance_to(path[i])
	return length

func total_rest_m() -> float:
	return deployed_m+guide_reference_m

func free_rest_m() -> float:
	return maxf(0.01,total_rest_m()-guide_path_m)

func set_guide_path(path: PackedVector3Array) -> void:
	guide_path = path.duplicate()
	guide_path_m = path_length(path)

func reset_routed(path: PackedVector3Array, b: Vector3) -> void:
	reset(path[-1],b)
	set_guide_path(path)
	guide_reference_m = guide_path_m
	update_full_route()

func step_routed(path: PackedVector3Array, b: Vector3, wind: Vector3, dt: float, payout: bool, water: bool, current: Vector3) -> void:
	set_guide_path(path)
	step(path[-1],b,wind,dt,payout,water,current)
	update_full_route()

func update_full_route() -> void:
	full_route = guide_path.duplicate()
	full_material_m.clear()
	guide_reactions_n.resize(guide_path.size())
	assembly_force_n = Vector3.ZERO
	# At ideal sliding contacts the upstream tensile force is common to each
	# span. The guide reaction is the vector sum of the adjacent tensions.
	var tension: float = start_force_n.length()
	var coordinate: float = material_origin_m-guide_path_m
	for i in range(guide_path.size()):
		var reaction := Vector3.ZERO
		if i>0:
			reaction += (guide_path[i-1]-guide_path[i]).normalized()*tension
			coordinate += guide_path[i-1].distance_to(guide_path[i])
		if i+1<guide_path.size():
			reaction += (guide_path[i+1]-guide_path[i]).normalized()*tension
		else:
			reaction += start_force_n
		guide_reactions_n[i] = reaction
		assembly_force_n += reaction
		full_material_m.append(coordinate)
	for i in range(1,points.size()):
		full_route.append(points[i])
		full_material_m.append(material_origin_m+float(i)*sampled_length_m/float(SEGMENTS))

func reset(a: Vector3, b: Vector3) -> void:
	guide_path.clear()
	guide_reactions_n.clear()
	guide_reference_m = 0.0
	guide_path_m = 0.0
	assembly_force_n = Vector3.ZERO
	full_route.clear()
	full_material_m.clear()
	points.resize(SEGMENTS+1)
	speeds.resize(SEGMENTS+1)
	for i in range(SEGMENTS+1):
		points[i] = a.lerp(b,float(i)/float(SEGMENTS))
		speeds[i] = Vector3.ZERO
	last_a = a
	last_b = b
	deployed_m = maxf(0.1,a.distance_to(b)+0.05)
	sampled_length_m = deployed_m
	material_origin_m = 0.0
	released_m = 0.0
	start_force_n = Vector3.ZERO
	end_force_n = Vector3.ZERO
	ticks = 0

# The free-line mesh is an Eulerian sampling of material fed through the
# tip guide. Remove/add material at that boundary rather than shortening
# every physical piece in place. The far endpoint keeps its material label.
static func sample_material(values: PackedVector3Array, t: float) -> Vector3:
	var index: float = clampf(t,0.0,1.0)*float(values.size()-1)
	var low: int = mini(floori(index),values.size()-2)
	return values[low].lerp(values[low+1],index-float(low))

func transport_material(a: Vector3, b: Vector3) -> void:
	var effective_length: float = free_rest_m()
	var delta_m: float = sampled_length_m-effective_length
	if absf(delta_m)<0.00000001:
		return
	var old_points: PackedVector3Array = points.duplicate()
	var old_speeds: PackedVector3Array = speeds.duplicate()
	for i in range(1,SEGMENTS):
		var fraction: float = float(i)/float(SEGMENTS)
		var old_t: float = (delta_m+fraction*effective_length)/maxf(sampled_length_m,0.00001)
		if old_t<0.0:
			# Newly paid-out material enters at the tip, inheriting tip velocity.
			points[i] = last_a
			speeds[i] = old_speeds[0]
		else:
			points[i] = sample_material(old_points,old_t)
			speeds[i] = sample_material(old_speeds,old_t)
	material_origin_m += delta_m
	sampled_length_m = effective_length

func step(a: Vector3, b: Vector3, wind_mps: Vector3, dt: float, allow_payout: bool = true, water_enabled: bool = false, current_mps: Vector3 = Vector3.ZERO) -> void:
	if points.size() != SEGMENTS+1 or dt <= 0.0 or not is_finite(dt):
		return
	if allow_payout:
		# Free spool approximation: only pay out, never wind backwards.
		var next_length: float = maxf(deployed_m,a.distance_to(b)+0.05+guide_path_m-guide_reference_m)
		released_m += next_length-deployed_m
		deployed_m = next_length
	transport_material(a,b)
	var segment_m: float = free_rest_m()/float(SEGMENTS)
	var area: float = Physics.area_m2(diameter_m)
	var mass: float = area*density_kgm3*segment_m
	var inverse_mass: float = 1.0/mass
	var alpha: float = segment_m/(modulus_pa*area*dt*dt)
	var previous := PackedVector3Array()
	previous.resize(SEGMENTS+1)
	for i in range(1,SEGMENTS):
		var fraction: float = float(i)/float(SEGMENTS)
		# Advect the mesh with its moving endpoints as it is uniformly remeshed.
		var advect: Vector3 = (a-last_a).lerp(b-last_b,fraction)
		previous[i] = points[i]+advect
		# Each node samples its own medium. Water drag and buoyancy replace air
		# drag continuously as the cylinder crosses the water plane.
		var wet: float = clampf(0.5-previous[i].y/maxf(diameter_m,0.00001),0.0,1.0) if water_enabled else 0.0
		var fluid_density: float = lerpf(AIR_DENSITY_KGM3,water_density_kgm3,wet)
		var flow: Vector3 = wind_mps.lerp(current_mps,wet)
		var gravity_factor: float = 1.0-fluid_density/density_kgm3
		var drag: float = 0.5*fluid_density*DRAG_CD*diameter_m*segment_m/mass
		var relative: Vector3 = speeds[i]+Vector3.DOWN*Physics.G*gravity_factor*dt-flow
		speeds[i] = flow+relative/(1.0+drag*relative.length()*dt)
		points[i] = previous[i]+speeds[i]*dt
	speeds[0] = (a-last_a)/dt
	speeds[SEGMENTS] = (b-last_b)/dt
	points[0] = a
	points[SEGMENTS] = b
	var multipliers := PackedFloat64Array()
	multipliers.resize(SEGMENTS)
	for iteration in range(ITERATIONS):
		for j in range(SEGMENTS):
			var i: int = j if iteration%2 == 0 else SEGMENTS-1-j
			var difference: Vector3 = points[i+1]-points[i]
			var distance: float = difference.length()
			if distance < 0.0000001:
				continue
			var w0: float = 0.0 if i == 0 else inverse_mass
			var w1: float = 0.0 if i+1 == SEGMENTS else inverse_mass
			# First constraint also contains the compliance of all analytically
			# routed guide spans in series. An overlong guide path adds strain.
			var local_alpha: float = alpha
			var deficit: float = 0.0
			if i == 0:
				local_alpha += guide_path_m/(modulus_pa*area*dt*dt)
				deficit = maxf(0.0,guide_path_m+segment_m*float(SEGMENTS)-total_rest_m())
			var change: float = (-(distance-segment_m+deficit)-local_alpha*multipliers[i])/(w0+w1+local_alpha)
			# A cable supports tension but cannot push.
			var next_lambda: float = minf(0.0,multipliers[i]+change)
			change = next_lambda-multipliers[i]
			multipliers[i] = next_lambda
			var direction: Vector3 = difference/distance
			points[i] -= direction*(w0*change)
			points[i+1] += direction*(w1*change)
	for i in range(1,SEGMENTS):
		speeds[i] = (points[i]-previous[i])/dt
	# XPBD multipliers are impulses times dt; lambda/dt^2 gives force.
	start_force_n = (points[1]-points[0]).normalized()*(-multipliers[0]/(dt*dt))
	end_force_n = (points[SEGMENTS-1]-points[SEGMENTS]).normalized()*(-multipliers[SEGMENTS-1]/(dt*dt))
	last_a = a
	last_b = b
	ticks += 1

func clear() -> void:
	guide_path.clear()
	guide_reactions_n.clear()
	full_route.clear()
	full_material_m.clear()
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
	ticks = 0
