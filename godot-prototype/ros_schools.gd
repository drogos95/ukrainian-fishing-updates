extends Node3D
# A shoal holds a reference to the original population record. Positions
# and velocities in metres are transient. Only population stock is saved.
const Body = preload("res://river_fish.gd")
const STEP := 0.10
const DRAW_LIMIT := 3
# 12 m display radius plus a handover band. The largest possible bait
# response is 10 m * sqrt(1.75) * 1.37 for an active perch chasing a lure.
const DETAIL_SQ := 14.0 * 14.0
const BAIT_SQ := 19.0 * 19.0
const DISTANT_STEPS := 5
class Shoal:
	var id: int
	var q: Dictionary
	var home: Vector2
	var p: Vector2
	var v: Vector2
	var target: Vector2
	var preferred: float
	var phase: float
	var depth: float
	var retarget: float
	var turn := 0.0
	var heading := Vector2.RIGHT
	var grazing := false
	var ambush := false
	var chasing := false
	var scatter := 0.0
	var seeking := false
	var alert := 0.0
	var activity := 1.0
	var lane := 0
	var deferred_s := 0.0
var terrain
var groups: Array[Shoal] = []
var records: Array
var rng := RandomNumberGenerator.new()
var clock := 0.0
var remainder := 0.0
var shoal_meshes := {}
var members: Array[MeshInstance3D] = []
var catalogue := {}
var edible := {}
var groundbait := {}
var interest := 0.0
var climate := 1.0
var _temperature := 22.5
var _night := 0.0
var _twilight := 0.0
var _rain := 0.0
var _last_eye := Vector2.INF
var _motion := 0.0
var _ripple_cd := 0.0
var ripple := Callable()
var cover := PackedVector2Array()
var moving_spoon := false
var focus := Vector2.INF
var watched: Shoal
var reserved: Shoal
var _redraw := false
var _lane := 0
var _activities: Dictionary[int,float] = {}
var _posed: Dictionary[int,bool] = {}

# While one individual leaves its school, the group slot cannot draw
# that same fish a second time next to the dedicated bite actor.
func reserve(value: Shoal) -> void:
	reserved = value
	_redraw = true

func watch(group: Shoal, at: Vector2) -> void:
	if group!=watched or focus.is_finite()!=at.is_finite():
		_redraw = true
	watched = group
	focus = at


func conditions(weather, moving: bool) -> void:
	_temperature = weather.temperature
	_night = weather.night
	_twilight = weather.twilight
	_rain = weather._rain
	if moving:
		_motion = 0.65

# At twilight visual hunters venture out, while catfish and zander feed
# in low light. Rain masks bank movement. No preset forbids any species.
func activity_for(id: int) -> float:
	var nocturnal := id in [8,9]
	var cold := id in [2,7,8,29]
	var warm := id in [0,3,4,9,10,11]
	var ideal := 18.0 if cold else (24.0 if warm else 21.0)
	var heat := 1.05 - 0.044*absf(_temperature-ideal)
	var light := 1.0+_twilight*(0.38 if cold or nocturnal else 0.19)
	light += _night*(0.68 if nocturnal else (-0.09 if id in [3,4,6] else -0.47))
	return clampf(heat*light*(1.0+_rain*(0.16 if cold else 0.07)),0.36,1.75)

func splash(at: Vector3) -> void:
	# A cast alarms very close fish, not the entire feeding patch.
	for g in groups:
		var diff := g.p-Vector2(at.x,at.z)
		if diff.length_squared()<3.24:
			g.alert = maxf(g.alert,1.0-0.38*_rain)
			g.target = g.p+diff.normalized()*2.5
			g.retarget = 1.25
			g.scatter = maxf(g.scatter,0.85)


func setup(bed, population: Array, entries: Array) -> void:
	terrain = bed
	records = population
	rng.seed = 83167
	groups.clear()
	_activities.clear()
	_lane = 0
	_redraw = true
	edible.clear()
	groundbait.clear()
	_last_eye = Vector2.INF
	_motion = 0.0
	catalogue.clear()
	for entry in entries:
		catalogue[int(entry.id)] = entry
	var lairs := PackedVector2Array()
	for q in records:
		var id: int = int(q.id)
		if not catalogue.has(id) or catalogue[id].get("permit")=="trash":
			continue
		for sector in [-1,0,1]:
			var g := Shoal.new()
			g.q = q
			g.id = id
			g.phase = float(q.angle)+float(sector)*2.1
			g.preferred = float(catalogue[id].depth)
			var x := float(sector)*34.0+(float(q.x)-0.5)*34.0
			var inset := clampf(g.preferred*2.4+float(q.y)*3.0,2.5,15.0)
			if id%4==2:
				inset = 2.1+float(q.y)*1.7
			g.home = Vector2(x,terrain.near_z(x)-inset)
			if id==7 and not cover.is_empty():
				# A pike faces upstream at the deep edge of a real weed bed.
				var best := INF
				var rest := g.home
				for weed in cover:
					var r := weed.distance_squared_to(g.home)
					for used in lairs:
						r += 150.0*maxf(0.0,1.0-used.distance_squared_to(weed)/6.25)
					if r<best:
						rest = weed+Vector2(0.05,-0.28)
						best = r
				g.home = rest
				lairs.append(rest)
			g.p = g.home
			g.v = Vector2.from_angle(g.phase)*0.25
			g.heading = g.v.normalized()
			if g.id==7:
				g.v = Vector2.LEFT*0.01
				g.heading = Vector2.LEFT
			g.depth = minf(g.preferred,terrain.depth(g.p)*0.62)
			g.lane = groups.size()%DISTANT_STEPS
			groups.append(g)
	if members.is_empty():
		for i in range(DRAW_LIMIT*3):
			var body := MeshInstance3D.new()
			body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			body.hide()
			add_child(body)
			members.append(body)

func offer(pool: Array, feed_ids: Array) -> void:
	edible.clear()
	groundbait.clear()
	for e in pool:
		edible[int(e.id)] = true
	for id in feed_ids:
		groundbait[int(id)] = true

func _forage(g: Shoal) -> void:
	# Compare patches at the channel edge and over deeper feeding areas.
	if g.id==7 and not cover.is_empty() and sin(clock*0.37+g.phase)>-0.7:
		g.target = g.home
		g.retarget = 4.0
		return
	var best := -INF
	g.target = g.home
	for i in range(5):
		var p := g.home+Vector2(rng.randf_range(-8,8),rng.randf_range(-3,3))
		var column: float = terrain.depth(p)
		if column<0.35:
			continue
		var desired := g.preferred*(1.0-0.28*_twilight)+0.75*maxf(0.0,1.0-g.activity)
		var score: float = rng.randf()+0.3*sin(0.85*p.x+clock*0.11)-0.27*absf(column-desired)
		if score>best:
			best = score
			g.target = p
	g.retarget = rng.randf_range(5,13)

# Far fish still follow their feeding areas and the current. Only one
# lane is moved each tick, without fine steering, ripples or fin animation.
# Sweep to a valid depth before accepting the longer displacement.
func _drift(g: Shoal) -> void:
	var dt := g.deferred_s
	g.deferred_s = 0.0
	if g.retarget<=0.0 or (g.target!=g.home and g.target.distance_squared_to(g.p)<0.16):
		_forage(g)
	g.seeking = false
	g.chasing = false
	g.ambush = g.id==7 and not cover.is_empty() and g.p.distance_squared_to(g.home)<0.16 and g.target==g.home
	g.grazing = g.id==0 and sin(clock*0.53+g.phase)>-0.55
	var flow: Vector2 = terrain.current(g.p)
	var speed := (0.0704 if g.grazing else 0.32)*sqrt(g.activity)
	g.v = (g.target-g.p).limit_length(1.0)*speed+flow*0.21
	if g.ambush:
		g.v = (g.home-g.p)*0.8
	var next := g.p+g.v*dt
	var column: float = terrain.depth(next)
	if column<0.28 or absf(next.x)>65.0:
		g.target = g.home
		g.retarget = 2.0
		g.v = Vector2.ZERO
		return
	g.p = next
	var facing := -flow if g.ambush else g.v
	if facing.length_squared()>0.0004:
		g.heading = facing.normalized()
	g.turn = 0.0
	var preferred := column-0.115 if g.grazing else (column-0.3 if g.ambush else g.preferred)
	g.depth = clampf(move_toward(g.depth,preferred,0.48*dt),0.13,column-0.11)

func step(dt: float, eye: Vector3, hook: Vector3, economy: bool) -> void:
	if dt<=0.0 or dt>0.25:
		return
	remainder += dt
	var bait := Vector2(hook.x,hook.z)
	var shore := Vector2(eye.x,eye.z)
	if shore.distance_squared_to(_last_eye)>25.0:
		_motion = 0.0
	_last_eye = shore
	var redraw := _redraw
	_redraw = false
	while remainder >= STEP:
		redraw = true
		remainder -= STEP
		clock += STEP
		interest = 0.0
		_ripple_cd -= STEP
		_motion = maxf(0.0,_motion-STEP)
		var effort := 0.0
		var visitors := 0
		_lane = (_lane+1)%DISTANT_STEPS
		for id: int in catalogue:
			_activities[id] = activity_for(id)
		var diving := focus.is_finite()
		var fishing := hook.is_finite()
		for g in groups:
			g.activity = _activities[g.id]
			var close := shore.distance_squared_to(g.p)
			if _motion>0 and close<19.0:
				g.alert = maxf(g.alert,(1.0-close/19.0)*(1.0-_rain*0.47))
				if g.alert>0.33:
					g.scatter = maxf(g.scatter,0.8)
					g.target = g.p+(g.p-shore).normalized()*2.8
					g.retarget = 1.0
			else:
				g.alert = maxf(0.0,g.alert-0.054)
			g.retarget -= STEP
			g.scatter = maxf(0,g.scatter-STEP)
			var can_bite := edible.has(g.id)
			if can_bite:
				effort += g.activity*(1.0-g.alert*0.68)
				visitors += 1
			var range_sq := g.p.distance_squared_to(bait) if fishing else INF
			var near := close<DETAIL_SQ or range_sq<BAIT_SQ or (diving and g.p.distance_squared_to(focus)<DETAIL_SQ)
			if not near and g!=watched and g!=reserved and g.alert<=0.0 and g.scatter<=0.0 and not g.seeking:
				g.deferred_s += STEP
				if g.lane==_lane:
					_drift(g)
				continue
			# Waking a school after a camera switch must not extrapolate an
			# old velocity through the bank or jump past a newly placed hook.
			g.deferred_s = 0.0
			if g.retarget<=0.0 or g.target.distance_squared_to(g.p)<0.16:
				_forage(g)
			var fed := groundbait.has(g.id)
			var radius := (10.0 if fed else 6.5)*sqrt(g.activity)*(1.0-0.5*g.alert)
			var hunt := g.id==2 and moving_spoon and can_bite
			if hunt:
				radius *= 1.37
			g.seeking = (can_bite or fed) and range_sq<radius*radius and g.scatter<=0.0
			g.chasing = hunt and g.seeking
			var free := not g.seeking and g.scatter<=0.0
			g.ambush = free and g.id==7 and not cover.is_empty() and g.p.distance_squared_to(g.home)<0.16 and g.target==g.home
			g.grazing = free and g.id==0 and sin(clock*0.53+g.phase)>-0.55
			var dest := bait if g.seeking else g.target
			var direction := (dest-g.p).limit_length(1.0)
			var speed := (0.91 if g.seeking else 0.32)*sqrt(g.activity)
			if g.chasing:
				speed = 1.42
			elif g.grazing:
				speed *= 0.22
			if g.scatter>0.0:
				speed = 1.38
			var flow: Vector2 = terrain.current(g.p)
			var desired: Vector2 = direction*speed+flow*0.21+Vector2(0,0.036*sin(g.phase+clock*1.5))
			if g.ambush:
				desired = (g.home-g.p)*0.8+Vector2(0.0,sin(clock+g.phase)*0.014)
			g.v = g.v.move_toward(desired,0.13)
			var facing: Vector2 = -flow if g.ambush else g.v
			g.turn *= 0.66
			if facing.length_squared()>0.0004:
				g.turn = clampf(g.heading.angle_to(facing),-1.0,1.0)
				g.heading = Vector2.from_angle(lerp_angle(g.heading.angle(),facing.angle(),0.34))
			var next := g.p+g.v*STEP
			var column: float = terrain.depth(next)
			if column<0.28 or absf(next.x)>65.0:
				g.target = g.home
				g.v = (g.home-g.p).normalized()*0.3
				g.retarget = 2.0
				continue
			g.p = next
			var preferred := -hook.y if g.seeking else g.preferred+0.12*sin(clock+g.phase)
			if g.grazing:
				preferred = column-0.115
			elif g.ambush:
				preferred = column-0.30
			g.depth = clampf(move_toward(g.depth,preferred,0.095 if g.chasing else 0.048),0.13,column-0.11)
			if g.depth<0.46 and close<125.0 and g.v.length_squared()>0.18 and _ripple_cd<=0.0 and ripple.is_valid():
				ripple.call(Vector3(g.p.x,0,g.p.y),0.21 if g.scatter<=0 else 0.43)
				_ripple_cd = 0.85 if economy else 0.46
			if g.seeking and can_bite:
				interest = maxf(interest,float(g.q.stock)*(1.0-g.alert)*exp(-range_sq/12.0-absf(hook.y+g.depth)))
		climate = clampf(effort/visitors,0.46,1.46) if visitors>0 else 1.0
	if redraw:
		_draw_nearby(focus if focus.is_finite() else shore,economy)
	# Shader phase stays continuous between the 10 Hz steering samples.
	# Animate only visible species, even after a long exploration.
	_posed.clear()
	for slot in range(0,members.size(),3):
		if not members[slot].visible:
			continue
		var active: Shoal = members[slot].get_meta("group")
		var id := active.id
		if _posed.has(id):
			continue
		_posed[id] = true
		var swim_effort := 0.26
		if watched and watched.id==id:
			swim_effort = 0.025 if watched.ambush else clampf(watched.v.length()*0.8,0.10,0.92)
		shoal_meshes[id].set_turn(active.turn)
		shoal_meshes[id].pose(clock+remainder,swim_effort)
	for i in range(0,members.size(),3):
		var g: Shoal = members[i].get_meta("group",null) if members[i].visible else null
		if g==null:
			continue
		var p := g.p+g.v*remainder
		var heading := g.heading
		var side := Vector2(-heading.y,heading.x)
		for j in range(3):
			var fish := members[i+j]
			if j>0 and (g.id==7 or float(g.q.stock)<=0.24*j):
				fish.hide()
				continue
			var offset: Vector2 = p-heading*(0.37 if j else 0.0)+side*([0.0,-0.27,0.31][j]+0.05*sin(clock*2+g.phase+j))
			# Keep the observed adult framed, with its two companions in
			# staggered ranks behind it. Only local display offsets change.
			if g==watched and j>0:
				var size: float = shoal_meshes[g.id].length_m
				var space := maxf(0.31,size*1.18)
				offset = p-heading*space*(1.12 if j==1 else -0.63)-side*(space*(0.73+0.39*j)+0.04*sin(clock+g.phase))
			var d: float = terrain.depth(offset)
			fish.visible = d>0.24
			fish.rotation.y = atan2(heading.y,-heading.x)
			fish.rotation.z = 0.33+0.12*sin(clock*4.0+g.phase) if g.grazing else 0.0
			fish.position = Vector3(offset.x,-minf(g.depth,d-0.1),offset.y)

func _draw_nearby(eye: Vector2, economy: bool) -> void:
	var near: Array[Shoal] = []
	for g in groups:
		if g==reserved:
			continue
		var dist := eye.distance_squared_to(g.p)
		if g!=watched and watched!=null and watched.id==7 and g.id==7 and dist<3.2:
			continue
		if g==watched:
			dist = -1.0
		elif dist>144.0 or (not focus.is_finite() and g.depth>1.8):
			continue
		var k := 0
		while k<near.size() and (near[k]==watched or eye.distance_squared_to(near[k].p)<dist):
			k += 1
		near.insert(k,g)
		if near.size()>(1 if economy else DRAW_LIMIT):
			near.pop_back()
	for i in range(DRAW_LIMIT):
		if i>=near.size():
			for j in range(3):
				members[3*i+j].hide()
			continue
		var g := near[i]
		if not shoal_meshes.has(g.id):
			var prototype := Body.new()
			prototype.build(g.id,clampf(float(catalogue[g.id].avg)*0.6,0.09,0.85))
			prototype.hide()
			add_child(prototype)
			shoal_meshes[g.id] = prototype
		var source: Body = shoal_meshes[g.id]
		for j in range(3):
			var fish := members[3*i+j]
			if fish.mesh!=source.mesh:
				fish.mesh = source.mesh
				fish.material_override = source.skin_material
				fish.custom_aabb = source.custom_aabb
				fish.extra_cull_margin = source.extra_cull_margin
				fish.scale = Vector3.ONE*(1.0-0.08*j)
			if not fish.has_meta("group") or fish.get_meta("group")!=g:
				fish.set_meta("group",g)
			if j==0:
				fish.show()

func influence(g: Shoal, hook: Vector3) -> float:
	var r2 := g.p.distance_squared_to(Vector2(hook.x,hook.z))
	return float(g.q.stock)*exp(-r2/18.0-absf(hook.y+g.depth)*0.75)

func factor(id: int, hook: Vector3) -> float:
	var value := 0.16
	for g in groups:
		if g.id==id:
			value += 1.6*influence(g,hook)*(1.0-g.alert*0.81)
	return minf(3.5,value*activity_for(id))

func scatter(id: int, at: Vector3) -> Dictionary:
	var best := 0.0
	var record := {}
	for g in groups:
		if g.id==id:
			var score := influence(g,at)
			if score>best:
				record = g.q
				best = score
		var diff := g.p-Vector2(at.x,at.z)
		if diff.length_squared()<12.25:
			g.target = g.p+diff.normalized()*4.0
			g.retarget = 2.8
			g.scatter = 2.5
	return record
