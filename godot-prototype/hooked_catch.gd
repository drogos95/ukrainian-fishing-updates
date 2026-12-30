extends RefCounted
# Dynamic mass at the existing terminal knot. Positions, velocity and line
# reactions belong to WorldFishingRig. Coefficients are gameplay estimates,
# not measurements of individual species.
const Physics = preload("res://fishing_physics.gd")
const SCOOP_S := 1.04
var mass_kg: float
var pull: float
var depth_m: float
var phase: float
var passive: bool
var elapsed_s: float = 0.0
var stamina: float = 1.0
var thrust_n: Vector3 = Vector3.ZERO
var cd_area_m2: float
var wound_at_hook_m: float
var landed: bool = false
var running_drag: bool = false
var last_slip_s: float = -1.0
var sprinting: bool = false
var netting: bool = false
var scoop_s: float = 0.0
var sprint_s: float
var rest_s: float
var dive: float
var dash_age_s := 0.0
var dash_count := 0
var bank_dash := false
var escape_side: float
var strength_n: float

func _init(entry: Dictionary, weight: float, wound_m: float) -> void:
	mass_kg = maxf(weight,0.001)
	passive = entry.get("permit","") == "trash"
	pull = clampf(float(entry.get("pull",1.0)),0.1,3.0)
	depth_m = maxf(0.1,float(entry.get("depth",1.0)))
	var species := int(entry.get("id",0))
	phase = fposmod(float(species)*2.4+mass_kg*0.73,TAU)
	wound_at_hook_m = wound_m
	cd_area_m2 = (0.012 if passive else 0.0055) * pow(mass_kg,2.0/3.0)
	# Perch and pike make short lateral dashes. Carp pull for longer.
	# Catfish and zander tend to dive if the riverbed allows it.
	sprint_s = 0.55 if species in [2,7] else (1.25 if species in [3,9,10] else 0.86)
	rest_s = 1.35+0.30*cos(phase)+0.16*sqrt(mass_kg)
	dive = 0.68 if species in [8,9] else (0.08 if species in [2,7] else 0.25)
	escape_side = 1.0 if sin(phase)>=0.0 else -1.0
	strength_n = 7.0*pow(mass_kg,0.78)*pull

# The first dash is the hook set. After a rest the fish changes direction.
# A taut line shortens the rest interval. A healthy fish may bolt once more
# in the shallows. No random samples or render-frame counters affect motion.
func dash_power(distance: float, load: float, dt: float) -> float:
	dash_age_s += dt
	var can_dash := stamina>0.26 and not netting
	var near_shore := distance<2.35 and not bank_dash and elapsed_s>1.4 and stamina>0.43
	var rest := rest_s*(1.0+0.28*sin(phase+dash_count*2.2)+0.7*(1.0-stamina)-0.25*load)
	if can_dash and dash_age_s>sprint_s and (near_shore or dash_age_s>sprint_s+rest):
		bank_dash = bank_dash or near_shore
		dash_age_s = 0.0
		dash_count += 1
		escape_side *= -1.0
	var t := dash_age_s/sprint_s
	var rise := 1.0 if dash_count==0 else smoothstep(0.0,0.19,t)
	var burst := rise*(1.0-smoothstep(0.36,1.0,t))
	sprinting = can_dash and burst>0.42
	return burst if can_dash else 0.0

func swim_force(offset: Vector3, y: float, bed_depth: float, tension_n: float, dt: float) -> Vector3:
	if passive:
		return Vector3.ZERO
	var out := Vector3(offset.x,0.0,offset.z)
	var distance: float = out.length()
	var outward := out.normalized() if distance>0.001 else Vector3.FORWARD
	var side := Vector3(-outward.z,0.0,outward.x)
	var load: float = clampf(tension_n/maxf(strength_n,0.001),0.0,1.0)
	var burst := dash_power(distance,load,dt)
	var turn := 0.52*sin(phase+elapsed_s*1.87+0.68*sin(elapsed_s*1.17))+0.45*burst*escape_side
	var effort: float = (0.21+0.79*burst)*stamina
	var preferred := minf(depth_m+dive*burst,minf(bed_depth*0.85,distance*0.38))
	# Steer out of the bottom boundary layer, even during a diving burst.
	var bottom := 1.0-smoothstep(0.055,0.33,bed_depth+y)
	var vertical := clampf((-preferred-y)*1.4-dive*burst+bottom*1.4,-0.8,0.8)
	var direction := (outward*(0.81-0.26*absf(turn))+side*turn+Vector3.UP*vertical).normalized()
	var cost := (0.038*effort+0.072*effort*effort+0.099*load)/(0.9+0.16*sqrt(mass_kg))
	var recovery := 0.062*(1.0-stamina) if load<0.035 and not sprinting else 0.0
	stamina = clampf(stamina+(recovery-cost)*dt,0.03,1.0)
	return direction*strength_n*effort

# Net starts automatically on a taut retrieve. Releasing the reel during
# the scoop is safe. Fish that leave reach before the rim closes can run.
func step_net(start: bool, in_reach: bool, dt: float) -> void:
	if not netting and start and in_reach:
		netting = true
		sprinting = false
		scoop_s = 0.0
	if not netting:
		return
	if not in_reach and scoop_s < SCOOP_S*0.57:
		netting = false
		scoop_s = 0.0
		return
	scoop_s = minf(SCOOP_S,scoop_s+dt)
	landed = scoop_s >= SCOOP_S

func step_velocity(p: Vector3, tip: Vector3, velocity: Vector3, current: Vector3, line_n: Vector3, rig_mass: float, rig_volume: float, rig_area: float, bed_depth: float, dt: float) -> Vector3:
	thrust_n = swim_force(p-tip,p.y,bed_depth,line_n.length(),dt)
	elapsed_s += dt
	running_drag = elapsed_s-last_slip_s < 0.22
	# Near-neutral buoyancy for fish, denser for debris. Approximate added
	# water mass, then integrate quadratic drag relative to the stream.
	var wet_mass: float = rig_mass+1.18*mass_kg
	var displaced_kg: float = rig_volume*1000.0+mass_kg*(0.58 if passive else 1.0)
	var net: Vector3 = line_n+thrust_n+Vector3.UP*((displaced_kg-rig_mass-mass_kg)*Physics.G)
	var relative: Vector3 = velocity-current+net*(dt/wet_mass)
	var drift := current+relative/(1.0+500.0*(cd_area_m2+rig_area)*relative.length()*dt/wet_mass)
	if netting and scoop_s>=SCOOP_S*0.57:
		# The mesh resists lateral motion and lifts the catch to the surface.
		var lift := Vector3.UP*clampf((-0.01-p.y)*13.0,0.0,1.6)
		drift = drift.lerp(lift,1.0-exp(-dt*50.0))
	return drift
