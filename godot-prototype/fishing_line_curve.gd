extends RefCounted
# Length-constrained quasi-static parabolic cable approximation.
# Not a dynamic rope or an exact catenary. Geometry does not feed tension back
# into the existing axial/beam solver; distributed drag is lumped at the end.
const SEGMENTS: int = 20
const BISECTION_STEPS: int = 20
const EPSILON: float = 0.00001

static func mass_kg(length_m: float, diameter_m: float, density_kgm3: float) -> float:
	return maxf(length_m,0.0) * PI * diameter_m * diameter_m * 0.25 * density_kgm3

static func point_at(a: Vector3, b: Vector3, down: Vector3, sag_m: float, t: float) -> Vector3:
	return a.lerp(b,t) + down * (4.0*t*(1.0-t)*sag_m)

static func sampled_length(a: Vector3, b: Vector3, down: Vector3, sag_m: float) -> float:
	var length_m: float = 0.0
	var previous: Vector3 = a
	for i in range(1,SEGMENTS+1):
		var p: Vector3 = point_at(a,b,down,sag_m,float(i)/float(SEGMENTS))
		length_m += p.distance_to(previous)
		previous = p
	return length_m

static func solve(a: Vector3, b: Vector3, requested_length_m: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	if not a.is_finite() or not b.is_finite() or not is_finite(requested_length_m) or requested_length_m < 0.0:
		return points
	var chord: Vector3 = b-a
	var span: float = chord.length()
	# An impossible shorter length is represented by a taut chord, never
	# disconnected endpoints. The caller can inspect the length residual.
	if requested_length_m <= span + EPSILON:
		return PackedVector3Array([a,b])
	var axis: Vector3 = chord / span if span > EPSILON else Vector3.RIGHT
	var down: Vector3 = Vector3.DOWN - axis * Vector3.DOWN.dot(axis)
	# A vertical slack cable has no unique bending plane in this approximation.
	if down.length_squared() < EPSILON*EPSILON:
		down = Vector3.RIGHT - axis * Vector3.RIGHT.dot(axis)
	down = down.normalized()
	var lo: float = 0.0
	# Arc length >= 2*sag, so requested_length is a conservative upper bound.
	var hi: float = requested_length_m
	for i in range(BISECTION_STEPS):
		var mid: float = (lo+hi)*0.5
		if sampled_length(a,b,down,mid) < requested_length_m:
			lo = mid
		else:
			hi = mid
	var sag: float = (lo+hi)*0.5
	for i in range(SEGMENTS+1):
		points.append(point_at(a,b,down,sag,float(i)/float(SEGMENTS)))
	return points

static func polyline_length(points: PackedVector3Array) -> float:
	var length_m: float = 0.0
	for i in range(1,points.size()):
		length_m += points[i-1].distance_to(points[i])
	return length_m

# Clip each segment analytically at the water plane; no physics-body query.
static func submerged_length(points: PackedVector3Array, water_y: float = 0.0) -> float:
	var length_m: float = 0.0
	for i in range(1,points.size()):
		var a: Vector3 = points[i-1]
		var b: Vector3 = points[i]
		var segment: float = a.distance_to(b)
		var ay: float = a.y-water_y
		var by: float = b.y-water_y
		if ay <= 0.0 and by <= 0.0:
			length_m += segment
		elif (ay < 0.0 and by > 0.0) or (by < 0.0 and ay > 0.0):
			length_m += segment * absf(minf(ay,by)) / absf(ay-by)
	return length_m
