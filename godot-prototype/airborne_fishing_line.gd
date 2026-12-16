extends RefCounted
# Reduced-order XPBD cable for the airborne free line. Endpoints prescribed.
# Uniformly remeshed as line pays out. Not a two-way flight/rod solver yet.
const Physics = preload("res://fishing_physics.gd")
const SEGMENTS: int = 16
const ITERATIONS: int = 12
const DIAMETER_M: float = 0.0003
const DENSITY_KGM3: float = 1140.0
const ELASTIC_MODULUS_PA: float = 1.0e9
const AIR_DENSITY_KGM3: float = 1.225
const DRAG_CD: float = 1.2
var points: PackedVector3Array = PackedVector3Array()
var speeds: PackedVector3Array = PackedVector3Array()
var deployed_m: float = 0.1
var released_m: float = 0.0
var last_a: Vector3 = Vector3.ZERO
var last_b: Vector3 = Vector3.ZERO

func reset(a: Vector3, b: Vector3) -> void:
	points.resize(SEGMENTS+1)
	speeds.resize(SEGMENTS+1)
	for i in range(SEGMENTS+1):
		points[i] = a.lerp(b,float(i)/float(SEGMENTS))
		speeds[i] = Vector3.ZERO
	last_a = a
	last_b = b
	deployed_m = maxf(0.1,a.distance_to(b)+0.05)
	released_m = 0.0

func step(a: Vector3, b: Vector3, wind_mps: Vector3, dt: float, allow_payout: bool = true) -> void:
	if points.size() != SEGMENTS+1 or dt <= 0.0 or not is_finite(dt):
		return
	if allow_payout:
		# Free spool approximation: only pay out, never wind backwards.
		var next_length: float = maxf(deployed_m,a.distance_to(b)+0.05)
		released_m += next_length-deployed_m
		deployed_m = next_length
	var segment_m: float = deployed_m/float(SEGMENTS)
	var area: float = Physics.area_m2(DIAMETER_M)
	var mass: float = area*DENSITY_KGM3*segment_m
	var inverse_mass: float = 1.0/mass
	var alpha: float = segment_m/(ELASTIC_MODULUS_PA*area*dt*dt)
	var drag: float = 0.5*AIR_DENSITY_KGM3*DRAG_CD*DIAMETER_M*segment_m/mass
	var previous := PackedVector3Array()
	previous.resize(SEGMENTS+1)
	for i in range(1,SEGMENTS):
		var fraction: float = float(i)/float(SEGMENTS)
		# Advect the mesh with its moving endpoints as it is uniformly remeshed.
		var advect: Vector3 = (a-last_a).lerp(b-last_b,fraction)
		previous[i] = points[i]+advect
		var relative: Vector3 = speeds[i]+Vector3.DOWN*Physics.G*dt-wind_mps
		speeds[i] = wind_mps+relative/(1.0+drag*relative.length()*dt)
		points[i] = previous[i]+speeds[i]*dt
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
			var change: float = (-(distance-segment_m)-alpha*multipliers[i])/(w0+w1+alpha)
			# A cable supports tension but cannot push.
			var next_lambda: float = minf(0.0,multipliers[i]+change)
			change = next_lambda-multipliers[i]
			multipliers[i] = next_lambda
			var direction: Vector3 = difference/distance
			points[i] -= direction*(w0*change)
			points[i+1] += direction*(w1*change)
	for i in range(1,SEGMENTS):
		speeds[i] = (points[i]-previous[i])/dt
	last_a = a
	last_b = b

func clear() -> void:
	points.clear()
	speeds.clear()
	deployed_m = 0.1
	released_m = 0.0
