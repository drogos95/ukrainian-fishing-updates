extends SceneTree
# From godot-prototype, run godot --headless -s ../integration/bake-ros-canopy.gd
# R is broadleaf coverage, G premultiplied light, B trailing willow sprays.
# The two tiles differ in leaf shape, branch forks and the gaps between shoots.
const N := 384
var data := Image.create(N*2,N,false,Image.FORMAT_RGB8)
var rng := RandomNumberGenerator.new()
var tile := 0

func _initialize() -> void:
	for variant in 2:
		tile = variant
		rng.seed = 56287+variant*861
		deciduous()
		willow()
	var result := data.save_png("res://materials/canopy.png")
	assert(result==OK)
	quit()

func paint(p: Vector2, value: float, trailing: bool) -> void:
	var x := int(p.x)
	var y := int(p.y)
	if x<3 or y<3 or x>N-4 or y>N-4:
		return
	x += tile*N
	if trailing:
		var c := data.get_pixel(x,y)
		c.b = value
		data.set_pixel(x,y,c)
	else:
		data.set_pixel(x,y,Color(1.0,value,0.0))

func limb(a: Vector2,b: Vector2,r: float,trailing := false) -> void:
	var n := ceili(a.distance_to(b)*1.6)
	var across := (b-a).normalized().orthogonal()
	for i in n:
		var t := float(i)/n
		var pt := a.lerp(b,t)
		var w := r*(1.0-0.48*t)
		for j in range(-floori(w),floori(w)+1):
			paint(pt+across*j,0.36 if trailing else 0.04,trailing)

func blade(start: Vector2,dir: Vector2,span: float,girth: float,lit: float,trailing := false) -> void:
	var across := dir.orthogonal()
	var arch := rng.randf_range(-0.44,0.44)*girth
	var fold := rng.randf_range(-0.135,0.135)
	var n := ceili(span*1.32)
	for i in n:
		var f := float(i)/n
		var taper := sin(f*PI)
		var mid := start+dir*span*f+across*(arch*taper)
		var w := girth*pow(taper,0.82 if trailing else 0.69)*(1.13-0.30*f)
		if not trailing:
			w *= 1.0+0.086*sin(f*32.0)
		var count := floori(w*1.28)
		for j in range(-count,count+1):
			var tone := lit+fold*signi(j)+0.09*f
			if j==0 and not trailing:
				tone+=0.14
			paint(mid+across*(j/1.28),clampf(tone,0.25,1.0),trailing)

func deciduous() -> void:
	# Extend branched sprays from a hidden socket. Stop the smaller twigs
	# short of the edge, leaving individual leaves on the skyline.
	var centre := Vector2(N*0.49,N*0.55)
	for k in 17:
		var angle := k*2.39996+rng.randf_range(-0.17,0.17)
		var d := Vector2.from_angle(angle)
		var length := rng.randf_range(104,158)*(1.0-0.12*d.y)
		if k>=12:
			length *= rng.randf_range(0.21,0.52)
		var socket := centre+Vector2.from_angle(1.73*k)*rng.randf_range(5.0,23.0)
		var joint := socket+d.rotated(rng.randf_range(-0.4,0.4))*length*0.52
		var end := centre+d*length
		limb(centre,socket,2.3)
		limb(socket,joint,1.45)
		limb(joint,end,1.3)
		var base_light := rng.randf_range(0.33,0.64)-0.08*d.y
		for j in 8:
			var start := joint.lerp(end,(j-2)/6.0)
			var skew := (-1.0 if j%2 else 1.0)*rng.randf_range(0.54,1.32)
			var axis := d.rotated(skew)
			var tip := start+axis*rng.randf_range(17,46)
			limb(start,tip,0.76)
			var patch_light := base_light+rng.randf_range(-0.16,0.12)+j*0.017
			for b in 12:
				var pos := start.lerp(tip,b/11.0)
				var a := (-1.0 if b%2 else 1.0)*rng.randf_range(0.31,1.64)
				var direction := axis.rotated(a)
				var size := rng.randf_range(8.4,20.5)
				var width := size*rng.randf_range(0.15,0.32)*(0.85 if tile==1 else 1.0)
				blade(pos,direction,size,width,patch_light+rng.randf_range(-0.18,0.17))

func willow() -> void:
	# Cluster the cords into uneven tassels rather than parallel stripes.
	for group in 8:
		var top := Vector2(38+group*43+rng.randf_range(-13,13),rng.randf_range(4,38))
		var reach := rng.randf_range(216,324)-absf(group-3.5)*16
		var bend := rng.randf_range(-18,18)
		for cord in rng.randi_range(3,6):
			var length := reach*rng.randf_range(0.66,1.08)
			var drift := bend+rng.randf_range(-36,36)
			var light := rng.randf_range(0.47,0.91)
			var prev := top
			var count := ceili(length/5.8)
			for i in count:
				var t := float(i+1)/count
				var at := top+Vector2(drift*sin(1.84*t)+6*sin(10*t+cord),length*t)
				limb(prev,at,0.66,true)
				var side := -1.0 if i%2 else 1.0
				var tilt := side*rng.randf_range(0.25,1.09)*(1.0-0.61*t)
				var s := rng.randf_range(12.0,30.0)*(1.0-0.36*t)
				blade(at,Vector2.DOWN.rotated(tilt),s,s*0.115,light+rng.randf_range(-0.13,0.12),true)
				prev = at
