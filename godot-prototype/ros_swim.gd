extends RefCounted
# A local observer, independent of bank movement, casts and the active save.
const MARGIN := 0.16
const MIN_COLUMN := 0.52
const TRAVEL := 2.25
const STICK := 52.0
var active := false
var move_id := -1
var aim_id := -1
var origin := Vector2.ZERO
var stick := Vector2.ZERO
var yaw := 0.0
var pitch := 0.0
var wanted_depth := 0.8
var sounder := 0.0

func enter(cam: Camera3D) -> void:
	active = true
	yaw = cam.rotation.y
	pitch = clampf(cam.rotation.x,-1.29,1.29)
	wanted_depth = maxf(MARGIN,-cam.position.y)

func stop() -> void:
	active = false
	move_id = -1
	aim_id = -1
	stick = Vector2.ZERO

func press(id: int, point: Vector2, width: float) -> void:
	if point.x<width*0.5 and move_id<0:
		move_id = id
		origin = point
		stick = Vector2.ZERO
	elif point.x>=width*0.5 and aim_id<0:
		aim_id = id

func capture(event: InputEvent) -> bool:
	if event is InputEventScreenTouch and not event.pressed:
		if event.index==move_id:
			stick = Vector2.ZERO
			move_id = -1
		elif event.index==aim_id:
			aim_id = -1
		else:
			return false
	elif event is InputEventScreenDrag:
		if event.index==move_id:
			stick = ((event.position-origin)/STICK).limit_length()
		elif event.index==aim_id:
			yaw = wrapf(yaw-event.relative.x*0.005,-PI,PI)
			pitch = clampf(pitch-event.relative.y*0.005,-1.29,1.29)
		else:
			return false
	else:
		return false
	return true

func depth_change(metres: float) -> void:
	wanted_depth = clampf(wanted_depth+metres,MARGIN,maxf(MARGIN,sounder-MARGIN))

func advance(dt: float, cam: Camera3D, terrain) -> Vector3:
	var elapsed := clampf(dt,0.0,0.10)
	var here := Vector2(cam.position.x,cam.position.z)
	# A shoal camera can look across shallower water than we can swim in.
	# Move off that shelf before testing the player's first steering input.
	here.x = clampf(here.x,-68.0,68.0)
	if terrain.depth(here)<MIN_COLUMN:
		var middle: float = terrain.streamline(here.x,0.5)
		for i in range(64):
			here.y = move_toward(here.y,middle,0.25)
			if terrain.depth(here)>=MIN_COLUMN:
				break
	var velocity := stick.rotated(-yaw)*TRAVEL
	# Slide along the bank on diagonal contact, staying inside the
	# detailed channel. The landscape beyond both bends stays visible.
	for axis in [Vector2.RIGHT,Vector2.DOWN]:
		var trial: Vector2 = here+axis*velocity*elapsed
		if absf(trial.x)<=68.0 and terrain.depth(trial)>=MIN_COLUMN:
			here = trial
	sounder = terrain.depth(here)
	var floor_y := minf(-MARGIN,MARGIN-sounder)
	var y := clampf(move_toward(cam.position.y,-wanted_depth,1.16*elapsed),floor_y,-MARGIN)
	cam.position = Vector3(here.x,y,here.y)
	cam.rotation = Vector3(pitch,yaw,0.0)
	return cam.position-cam.basis.z*1.6
