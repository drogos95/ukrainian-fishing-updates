extends RefCounted
# Experimental SI-unit tackle model. No catalog calibration or save coupling.
# Quasi-static elastic rod and line in series; prescribed fish/hand endpoints.
# Valid for taut line and small deflections, not yet a large-bend rod solver.
const G: float = 9.80665
const STEP: float = 1.0 / 120.0
const MAX_FRAME: float = 0.25

var rod_length_m: float = 2.0
var rod_ei_nm2: float = 120.0
var line_e_pa: float = 1.0e9
var line_diameter_m: float = 0.0003
var line_length_m: float = 5.0
var line_break_n: float = 35.0
var drag_n: float = 12.0
var payout_limit_mps: float = 2.0
var reel_speed_mps: float = 0.0
var minimum_line_m: float = 0.1
var tension_n: float = 0.0
var tip_deflection_m: float = 0.0
var paid_out_m: float = 0.0
var wound_m: float = 0.0
# Sine of the angle between the line pull and the unloaded rod axis.
var transverse_factor: float = 1.0
var broken: bool = false
var clutch_open := false
var accumulator_s: float = 0.0
var ticks: int = 0

static func area_m2(diameter_m: float) -> float:
	return PI * diameter_m * diameter_m * 0.25

static func line_stiffness_npm(e_pa: float, diameter_m: float, length_m: float) -> float:
	return e_pa * area_m2(diameter_m) / length_m

static func rod_stiffness_npm(length_m: float, ei_nm2: float) -> float:
	return 3.0 * ei_nm2 / pow(length_m, 3.0)

# Cantilever displacement at a distance along the blank for an end load.
# This is a linear beam approximation with constant EI and transverse force.
static func rod_displacement_m(force_n: float, x_m: float, length_m: float, ei_nm2: float) -> float:
	var x: float = clampf(x_m, 0.0, length_m)
	return force_n * x * x * (3.0 * length_m - x) / (6.0 * ei_nm2)

static func buoyancy_n(fluid_density_kgm3: float, displaced_volume_m3: float) -> float:
	return fluid_density_kgm3 * G * displaced_volume_m3

# Force on the object, opposite its velocity relative to the fluid.
static func fluid_drag_n(relative_velocity_mps: Vector3, density_kgm3: float, cd: float, area: float) -> Vector3:
	return -0.5 * density_kgm3 * cd * area * relative_velocity_mps.length() * relative_velocity_mps

func valid_parameters() -> bool:
	for value: float in [rod_length_m,rod_ei_nm2,line_e_pa,line_diameter_m,line_length_m,line_break_n,drag_n,payout_limit_mps,reel_speed_mps,minimum_line_m,transverse_factor]:
		if not is_finite(value):
			return false
	return rod_length_m > 0.0 and rod_ei_nm2 > 0.0 and line_e_pa > 0.0 and line_diameter_m > 0.0 and minimum_line_m > 0.0 and line_length_m >= minimum_line_m and line_break_n > 0.0 and drag_n >= 0.0 and payout_limit_mps >= 0.0 and reel_speed_mps >= 0.0 and transverse_factor >= 0.0 and transverse_factor <= 1.0

func compliance_mpn() -> float:
	return 1.0 / line_stiffness_npm(line_e_pa,line_diameter_m,line_length_m) + transverse_factor * transverse_factor / rod_stiffness_npm(rod_length_m,rod_ei_nm2)

func load_for_span_n(span_m: float) -> float:
	return maxf(0.0, span_m - line_length_m) / compliance_mpn()

# span_m is the prescribed separation from unloaded tip to line endpoint.
# Reel take-up and clutch payout change available unstretched line length.
func step_fixed(span_m: float) -> void:
	if broken:
		return
	var old_length: float = line_length_m
	line_length_m = maxf(minimum_line_m,line_length_m - reel_speed_mps * STEP)
	wound_m += old_length - line_length_m
	var trial_n: float = load_for_span_n(span_m)
	if trial_n > drag_n:
		var excess_m: float = (trial_n - drag_n) * compliance_mpn()
		var payout_m: float = minf(excess_m, payout_limit_mps * STEP)
		line_length_m += payout_m
		paid_out_m += payout_m
	tension_n = load_for_span_n(span_m)
	if tension_n >= line_break_n:
		broken = true
		tension_n = 0.0
	tip_deflection_m = rod_displacement_m(tension_n * transverse_factor,rod_length_m,rod_length_m,rod_ei_nm2)
	ticks += 1

# Fixed timestep independent of presentation rate for the same endpoint inputs.
# Large suspension gaps are deliberately dropped, not simulated as catch-up.
func advance(delta_s: float, span_m: float) -> bool:
	if not is_finite(delta_s) or delta_s < 0.0 or not is_finite(span_m) or span_m < 0.0 or not valid_parameters():
		return false
	if delta_s > MAX_FRAME:
		accumulator_s = 0.0
		return true
	accumulator_s += delta_s
	while accumulator_s + 1.0e-9 >= STEP:
		accumulator_s = maxf(0.0,accumulator_s - STEP)
		step_fixed(span_m)
	return true

# Geometry-independent inputs for future procedural rig and hand IK.
# Only normalized blank positions are sampled; returned offsets are metres.
func guide_offsets_m(fractions: PackedFloat32Array) -> PackedFloat32Array:
	var offsets := PackedFloat32Array()
	for fraction in fractions:
		offsets.append(rod_displacement_m(tension_n * transverse_factor,clampf(fraction,0.0,1.0)*rod_length_m,rod_length_m,rod_ei_nm2))
	return offsets

func small_bend_valid() -> bool:
	return absf(tip_deflection_m) <= 0.1 * rod_length_m

# Sliding clutch in the routed 3D rig. Static breakaway is the user's
# setting. Once moving, friction falls slightly until tension relaxes.
func clutch_payout_m(dt: float) -> float:
	if not clutch_open and tension_n>drag_n:
		clutch_open = true
	if broken or tension_n<drag_n*0.89 or tension_n<=0.0:
		clutch_open = false
	if not clutch_open:
		return 0.0
	var excess := maxf(0.0,tension_n-drag_n*0.94)
	return minf(payout_limit_mps*dt,excess*compliance_mpn())

# Loaded handle cadence falls as the reel approaches its drag limit.
# Under light load the rate comes from the actual spool radius and gearing.
func retrieve_rate(radius_m: float, ratio: float, unloaded_rps: float) -> float:
	var effort := smoothstep(0.23,1.08,tension_n/maxf(0.01,drag_n))
	return TAU*radius_m*ratio*unloaded_rps*(1.0-0.38*effort)
