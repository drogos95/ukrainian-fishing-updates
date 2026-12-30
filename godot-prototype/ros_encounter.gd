extends RefCounted
# One candidate from one local school, materialised before the bite window.
# The angler, float and underwater observer all use this same timed encounter.
enum Phase { NONE, APPROACH, INSPECT, TASTE, SPIT, HOLD }
var phase := Phase.NONE
var fish := {}
var mass := 0.0
var school
var start := Vector3.ZERO
var axis := Vector3.RIGHT
var budget := 0.0
var declines := false
var refused_once := false
var fraction := 0.0
var elapsed := 0.0
var pull := 0.0
var mouth := 0.0
var predator := false
var clock_at_hook := 0.0

func clear(new_cast := true) -> void:
	phase = Phase.NONE
	fish = {}
	mass = 0.0
	school = null
	elapsed = 0.0
	fraction = 0.0
	declines = false
	pull = 0.0
	mouth = 0.0
	if new_cast:
		refused_once = false
		clock_at_hook = 0.0

func begin(entry: Dictionary, kg: float, shoals, hook: Vector3, seconds: float, spinning: bool, choice: float) -> void:
	fish = entry
	mass = kg
	budget = maxf(seconds,0.001)
	if entry.get("permit")=="trash":
		return
	# Distance is used directly here. Far-away groups must not tie at
	# zero after the exponential weighting of the gameplay lottery.
	var best := INF
	for g in shoals.groups:
		if g.id!=int(entry.id):
			continue
		var d: float = g.p.distance_squared_to(Vector2(hook.x,hook.z))+absf(hook.y+g.depth)*2.0+g.alert*2.0
		if d<best:
			school = g
			best = d
	if school==null:
		return
	phase = Phase.APPROACH
	predator = spinning or school.id in [7,8,24]
	start = Vector3(school.p.x,-school.depth,school.p.y)
	axis = Vector3(start.x-hook.x,0,start.z-hook.z).normalized()
	if axis.length_squared()<0.5:
		axis = Vector3.RIGHT
	var caution := clampf(0.16+0.30*school.alert+0.10*(1.0-school.activity),0.06,0.52)
	declines = not refused_once and seconds>=1.5 and choice<caution

func matches(entry: Dictionary, kg: float) -> bool:
	return phase==Phase.HOLD and not fish.is_empty() and int(fish.id)==int(entry.get("id",-1)) and mass==kg

func retreat() -> void:
	refused_once = true
	if school!=null:
		school.scatter = 1.4
		school.target = school.p+Vector2(axis.x,axis.z)*2.5
		school.retarget = 2.0
	clear(false)

func present(actor, terrain, hook: Vector3, left: float, dt: float, holding: bool) -> void:
	if phase==Phase.NONE:
		return
	elapsed += clampf(dt,0.0,0.25)
	fraction = 1.0 if holding else clampf(1.0-left/budget,0.0,1.0)
	var t := fraction
	var side := Vector3(-axis.z,0,axis.x)
	var tail := axis
	var gap := 0.0
	var sway := 0.0
	var rise := 0.0
	var effort := 0.33
	var approach_end := 0.69 if predator else 0.56
	var inspect_end := 0.89 if predator else 0.76
	var margin := 0.42 if predator else 0.16
	var coming := minf(1.0,t/approach_end)
	mouth = 0.0
	pull = 0.0
	if holding:
		phase = Phase.HOLD
		mouth = 0.29+0.07*sin(elapsed*12.2)
		effort = 0.48
		tail = axis.rotated(Vector3.UP,0.12*sin(elapsed*7.4))
	elif t<approach_end:
		phase = Phase.APPROACH
		gap = margin
		sway = 0.18*sin(PI*coming)
		rise = 0.081*sin(TAU*coming)
		effort = 0.38 if not predator else 0.52
	elif t<inspect_end:
		phase = Phase.INSPECT
		var s := (t-approach_end)/(inspect_end-approach_end)
		gap = margin*(1.0-0.38*s)
		sway = (0.095 if predator else 0.048)*sin(s*PI)
		tail = axis.rotated(Vector3.UP,-0.35*sin(s*PI))
		mouth = 0.14*sin(s*PI)
		effort = 0.12
	else:
		phase = Phase.TASTE
		var s := (t-inspect_end)/(1.0-inspect_end)
		gap = margin*0.62*(1.0-smoothstep(0.0,0.43,s))
		mouth = 0.93*smoothstep(0.02,0.36,s)-0.62*smoothstep(0.49,0.78,s)
		pull = sin(PI*clampf((s-0.4)/0.47,0.0,1.0))
		effort = 0.97 if predator else 0.30
		if declines and s>0.55:
			phase = Phase.SPIT
			var escape := smoothstep(0.55,1.0,s)
			gap = 0.46*escape
			sway = 0.59*escape
			mouth = 1.0-escape
			tail = axis.rotated(Vector3.UP,2.56*escape)
			effort = 0.87
			pull = 0.0
	var goal := hook+axis*gap+side*sway+Vector3.UP*rise
	var pos := start.lerp(goal,coming*(1.42-0.42*coming))
	if not holding:
		pos.z = clampf(pos.z,terrain.far_z(pos.x)+0.24,terrain.near_z(pos.x)-0.24)
		if t>inspect_end:
			pos.z = lerpf(pos.z,goal.z,smoothstep(inspect_end,1.0,t))
		var bed: float = terrain.depth(Vector2(pos.x,pos.z))
		pos.y = clampf(pos.y,minf(-0.016,-bed+0.039),-0.016)
	# At contact the anatomical mouth is exactly the hook position.
	if holding or (phase==Phase.TASTE and gap<0.0001):
		pos = hook
	var x_axis := Vector3(tail.x,clampf(-pos.y-0.10,-0.125,0.13),tail.z).normalized()
	var z_axis := x_axis.cross(Vector3.UP).normalized()
	actor.global_transform = Transform3D(Basis(x_axis,z_axis.cross(x_axis),z_axis),pos)
	actor.set_turn(clampf(3.2*sway,-0.70,0.70))
	actor.set_mouth(mouth)
	actor.pose(elapsed,effort)
