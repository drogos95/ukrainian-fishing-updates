extends RefCounted
# Dynamic mass at the existing terminal knot. Positions, velocity and line
# reactions belong to WorldFishingRig. Coefficients are gameplay estimates,
# not measurements of individual species.
const Physics = preload("res://fishing_physics.gd")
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

func _init(entry: Dictionary, weight: float, wound_m: float) -> void:
	mass_kg = maxf(weight,0.001)
	passive = entry.get("permit","") == "trash"
	pull = clampf(float(entry.get("pull",1.0)),0.1,3.0)
	depth_m = maxf(0.1,float(entry.get("depth",1.0)))
	phase = fposmod(float(entry.get("id",0))*2.4+mass_kg*0.73,TAU)
	wound_at_hook_m = wound_m
	cd_area_m2 = (0.012 if passive else 0.0055) * pow(mass_kg,2.0/3.0)

# The fish can accelerate sideways, run away from the tip and dive.
# Energy spent swimming or pulling against a tight line reduces later runs.
# A loose line allows limited recovery. Inert catches have no propulsion.
func swim_force(offset: Vector3, y: float, bed_depth: float, tension_n: float, dt: float) -> Vector3:
	if passive:
		return Vector3.ZERO
	var out := Vector3(offset.x,0.0,offset.z)
	var distance: float = out.length()
	var outward := out.normalized() if distance>0.001 else Vector3.FORWARD
	var side := Vector3(-outward.z,0.0,outward.x)
	var turn: float = sin(phase+elapsed_s*1.87+0.68*sin(elapsed_s*1.17))
	var burst: float = maxf(exp(-elapsed_s*1.35),pow(maxf(0.0,cos(phase+elapsed_s*(1.5+pull*0.24))),4.0))
	var strength: float = 7.0*pow(mass_kg,0.78)*pull
	var effort: float = (0.22+0.78*burst)*stamina
	var preferred: float = minf(depth_m,minf(bed_depth*0.85,distance*0.38))
	var vertical: float = clampf((-preferred-y)*1.4,-0.8,0.8)
	var direction: Vector3 = (outward*(0.74-0.32*absf(turn))+side*turn+Vector3.UP*vertical).normalized()
	var load: float = clampf(tension_n/maxf(strength,0.001),0.0,1.0)
	var cost: float = (0.045*effort+0.115*load)/(0.9+0.16*sqrt(mass_kg))
	var recovery: float = 0.022*(1.0-stamina) if tension_n<0.06 else 0.0
	stamina = clampf(stamina+(recovery-cost)*dt,0.03,1.0)
	return direction*strength*effort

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
	return current+relative/(1.0+500.0*(cd_area_m2+rig_area)*relative.length()*dt/wet_mass)
