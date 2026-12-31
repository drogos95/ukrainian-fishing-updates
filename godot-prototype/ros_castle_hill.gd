extends RefCounted
# Castle Hill, Bila Tserkva. The silhouette is based on river and facade
# photographs. The promenade and rotunda follow the game's location_0
# illustration. Distances and heights are compressed for the playable reach.
# Keep two four-unit roots for existing "church" / "bell" architecture packs.
const IVORY := Color("#c6c0af")
const LIME := Color("#ded7ca")
const RECESS := Color("#988f80")
const SHADOW := Color("#635d55")
# On the opaque architecture mesh the unused vertex alpha identifies
# glazing, ashlar, brick and roof metal. All parts share one finish.
const WINDOW := Color(Color("#263239"),0.19)
const STONE := Color(Color("#988671"),0.4)
const PORTAL := Color("#503a2d")
const BRICK := Color(Color("#9c573b"),0.51)
const COPPER := Color(Color("#3b5047"),0.74)
const METAL := Color(Color("#3c4849"),0.76)
const BRASS := Color(Color("#b99457"),0.84)
const UP := Vector3.UP
const FRONT := Vector3.BACK
const RIGHT := Vector3.RIGHT
const ID := Basis.IDENTITY
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()
var finish: Material
var layer: int

# A component may contain hundreds of mouldings. Submit it once, with
# per-face shading and a single opaque material shared across the skyline.
func _face(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tint: Color,outward: Vector3) -> void:
	var n := (c-a).cross(b-a)
	if n.length_squared()<1.0e-16:
		return
	var start := vertices.size()
	var flipped := n.dot(outward)<0.0
	n = -n.normalized() if flipped else n.normalized()
	for p: Vector3 in [a,b,c] if d==a else [a,b,c,d]:
		vertices.append(p)
		normals.append(n)
		colors.append(tint)
	indices.append(start)
	indices.append(start+(2 if flipped else 1))
	indices.append(start+(1 if flipped else 2))
	if d!=a:
		indices.append(start)
		indices.append(start+(3 if flipped else 2))
		indices.append(start+(2 if flipped else 3))

func _batch(parent: Node3D, label: String) -> MeshInstance3D:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,finish)
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	part.layers = layer
	parent.add_child(part)
	vertices = PackedVector3Array()
	normals = PackedVector3Array()
	colors = PackedColorArray()
	indices = PackedInt32Array()
	return part

func _box(at: Vector3,size: Vector3,tint: Color,axes: Basis=ID) -> void:
	var x := axes.x*size.x*0.5
	var y := axes.y*size.y*0.5
	var z := axes.z*size.z*0.5
	for side: float in [-1.0,1.0]:
		var f := at+z*side
		_face(f-x-y,f-x+y,f+x+y,f+x-y,tint,side*z)
		f = at+x*side
		_face(f-z-y,f-z+y,f+z+y,f+z-y,tint,side*x)
		f = at+y*side
		_face(f-z-x,f-z+x,f+z+x,f+z-x,tint,side*y)

func _rod(a: Vector3,b: Vector3,width: float,depth: float,tint: Color) -> void:
	var y := (b-a).normalized()
	var x := y.cross(FRONT).normalized()
	_box((a+b)*0.5,Vector3(width,a.distance_to(b),depth),tint,Basis(x,y,x.cross(y)))

static func _ray(i: float,n: int) -> Vector3:
	var a := i*TAU/n
	return Vector3(sin(a),0,cos(a))

# Frusta with optional caps. Facets centred on the four principal axes.
func _turn(at: Vector3,low: float,high: float,r1: float,r2: float,tint: Color,n: int=12,caps: bool=true) -> void:
	var a := at+UP*low
	var b := at+UP*high
	for i in range(n):
		var left := _ray(i-0.5,n)
		var right := _ray(i+0.5,n)
		var panel := tint
		if tint.a>0.68 and tint.a<0.90:
			# Standing seams follow the gores all the way up the dome.
			panel = tint.darkened(0.039+0.056*absf(sin(i*2.31)))
		elif tint==LIME and n==10 and i%2==0:
			panel = tint.darkened(0.055)
		_face(a+left*r1,b+left*r2,b+right*r2,a+right*r1,panel,left+right)
		if caps:
			_face(a,a+left*r1,a+right*r1,a,tint,-UP)
			_face(b,b+left*r2,b+right*r2,b,tint,UP)

func _cap(at: Vector3,radius: float,height: float,tint: Color,n: int) -> void:
	# Low elliptical copper roof, narrower where the lantern meets it.
	_turn(at,-0.036,0.015,radius*1.04,radius*1.04,tint.darkened(0.18),n)
	for j in range(5):
		var a := float(j)*0.28
		var b := a+0.28
		_turn(at,height*sin(a),height*sin(b),radius*cos(a),radius*cos(b),tint.lightened(j*0.018),n,false)
	_turn(at,height*0.978,height,radius*0.19,radius*0.17,tint,n)
	# Thin folded strips on the outside of alternating roof panels.
	for i in range(0,n,2):
		var ray := _ray(i+0.5,n)
		var wide := Vector3(ray.z,0.0,-ray.x)*radius*0.013
		var prior := at+ray*radius*1.006
		for j in range(1,6):
			var a := float(j)*0.28
			var next := at+UP*height*sin(a)+ray*radius*cos(a)*1.006
			_face(prior-wide,prior+wide,next+wide,next-wide,tint.lightened(0.19),ray+UP)
			prior = next

func _cross(at: Vector3,h: float) -> void:
	_box(at+UP*h*0.49,Vector3(0.027,h*1.02,0.027),BRASS)
	_box(at+UP*h*0.65,Vector3(0.62*h,0.024,0.029),BRASS)

# A semicircular fanlight. Basis Z faces out, so a single motif works
# on the portico, tower, transept walls, and curved sanctuary.
func _arch(at: Vector3,r: float,tint: Color,axes: Basis=ID) -> void:
	var prior := axes.x*r
	for i in range(1,9):
		var a := PI*i/8.0
		var next := (axes.x*cos(a)+axes.y*sin(a))*r
		_face(at,at+prior,at+next,at,tint,axes.z)
		_face(at+prior,at+prior*1.16,at+next*1.16,at+next,RECESS,axes.z)
		prior = next

# Sashes and reveals are flat on their supporting walls. Open-backed
# strips leave room for extra glazing bars without hidden box faces.
func _pane(at: Vector3,w: float,h: float,tint: Color,axes: Basis) -> void:
	var dx := axes.x*w*0.5
	var dy := axes.y*h*0.5
	_face(at-dx-dy,at-dx+dy,at+dx+dy,at+dx-dy,tint,axes.z)

func _window(at: Vector3,w: float,h: float,axes: Basis=ID) -> void:
	var upper := at+axes.y*h
	var centre := at+axes.y*h*0.5
	var glass := WINDOW
	# Stable evening occupancy, constant across every triangle of one bay.
	glass.a = 0.09+0.18*(0.5+0.5*sin(at.dot(Vector3(21.1,1.83,17.5))))
	_pane(centre+axes.z*0.011,w,h,glass,axes)
	_arch(upper+axes.z*0.011,w*0.5,glass,axes)
	_box(at+axes.z*0.012,Vector3(w*1.29,0.039,0.055),STONE,axes)
	for sign_x: float in [-1.0,1.0]:
		var frame := centre+axes.x*sign_x*w*0.528
		_pane(frame+axes.z*0.013,w*0.09,h,RECESS,axes)
	_pane(centre+axes.z*0.017,w*0.068,h,RECESS,axes)
	for fraction: float in [0.54,1.0]:
		_pane(at+axes.y*(fraction*h)+axes.z*0.019,w,0.068*w,RECESS,axes)

func _column(at: Vector3,height: float,r: float) -> void:
	_box(at+UP*r*0.43,Vector3(2.8*r,0.86*r,2.8*r),STONE)
	_turn(at,r*0.86,r*1.5,r*1.35,r,IVORY,8,false)
	_turn(at,r*1.5,height-r*1.28,r,r*0.84,LIME,10,false)
	_turn(at,height-r*1.28,height-r*0.48,r*0.84,r*1.4,RECESS,8,false)
	_box(at+UP*(height-r*0.24),Vector3(r*2.93,r*0.49,r*2.93),LIME)

func _pediment(at: Vector3,w: float,h: float) -> void:
	var left := at-RIGHT*w
	var right := at+RIGHT*w
	var top := at+UP*h
	var back := FRONT*(-0.5)
	_face(left,top,right,left,IVORY,FRONT)
	_face(left+back,top+back,right+back,left+back,RECESS,-FRONT)
	_face(left,top,top+back,left+back,COPPER,UP)
	_face(right,top,top+back,right+back,COPPER,UP)
	for end: Vector3 in [left,right]:
		_rod(end,top,0.088,0.104,LIME)
		_rod(end.lerp(at,0.15)+FRONT*0.015,top-UP*0.085+FRONT*0.015,0.025,0.034,STONE)
	_box(at,Vector3(w*2.16,0.065,0.17),LIME)
	var eye := at+UP*0.41*h+FRONT*0.021
	var radius := h*0.23
	for i in range(12):
		var a := TAU*i/12
		var b := TAU*(i+1)/12
		var arch_left := Vector3(cos(a),sin(a),0)*radius
		var arch_right := Vector3(cos(b),sin(b),0)*radius
		_face(eye,eye+arch_left,eye+arch_right,eye,WINDOW,FRONT)
		_face(eye+arch_left,eye+arch_left*1.3,eye+arch_right*1.3,eye+arch_right,LIME,FRONT)

# The organ hall has a cruciform footprint, a round apse, four columns,
# paired square belfries and one low green dome over an octagonal drum.
func _kostel(root: Node3D) -> void:
	_box(Vector3(0,1.067,-0.17),Vector3(2.14,2.134,3.04),IVORY)
	_box(Vector3(0,1.064,-0.25),Vector3(3.17,2.128,1.29),IVORY)
	var apse := Vector3(0,0,-1.52)
	_turn(apse,-0.05,2.06,1.04,1.04,IVORY,20)
	_turn(apse,2.05,2.15,1.10,1.10,LIME,20)
	_turn(apse,2.15,2.36,1.12,0.22,COPPER,20)
	for i in range(7,14):
		var axes := Basis(UP,i*TAU/20.0)
		_window(apse+axes.z*1.031+UP*1.21,0.172,0.47,axes)
	for s: float in [-1.0,1.0]:
		var axes := Basis(UP,s*PI/2.0)
		var side := Vector3(s*1.59,0,-0.25)
		for offset: float in [-0.29,0.0,0.29]:
			_window(side+axes.x*offset+UP*0.91,0.16,0.68,axes)
		_box(side+UP*2.075,Vector3(0.13,0.092,1.39),LIME)
		_box(Vector3(1.22*s,1.05,0.88),Vector3(0.80,2.10,0.95),IVORY)
		_window(Vector3(1.29*s,1.05,1.36),0.22,0.47)
		_window(Vector3(1.622*s,1.05,0.94),0.22,0.47,axes)
		for x: float in [1.53,0.98]:
			_box(Vector3(x*s,1.11,1.365),Vector3(0.085,1.81,0.08),LIME)
	_box(Vector3(0,0.095,0.885),Vector3(3.35,0.22,1.115),STONE)
	_box(Vector3(0,0.64,1.36),Vector3(0.47,0.94,0.041),PORTAL)
	_box(Vector3(0,1.10,1.394),Vector3(0.64,0.057,0.11),STONE)
	_arch(Vector3(0,1.39,1.38),0.365,WINDOW)
	for i in range(-2,3):
		var offset := i*0.123
		var h := sqrt(0.365*0.365-offset*offset)
		_box(Vector3(offset,1.39+h*0.5,1.396),Vector3(0.018,h,0.02),RECESS)
	_batch(root,"NaveAndApse")

	for i in range(5):
		var h := float(5-i)*0.048
		_box(Vector3(0,h*0.5,1.65+0.13*i),Vector3(1.96,h,0.14),STONE)
	_box(Vector3(0,0.135,1.58),Vector3(2.05,0.27,0.54),RECESS)
	for x: float in [-0.81,-0.40,0.40,0.81]:
		_column(Vector3(x,0.267,1.69),1.67,0.088)
	_box(Vector3(0,2.01,1.54),Vector3(2.015,0.16,0.65),RECESS)
	_box(Vector3(0,2.113,1.55),Vector3(2.14,0.066,0.74),LIME)
	_box(Vector3(0,2.106,0.85),Vector3(3.38,0.082,1.1),LIME)
	_box(Vector3(0,2.19,0.85),Vector3(3.26,0.086,1.0),IVORY)
	_box(Vector3(0,2.245,0.85),Vector3(3.37,0.044,1.09),SHADOW)
	_pediment(Vector3(0,2.16,1.87),1.0,0.403)
	_batch(root,"Portico")

	for sign_x: float in [-1.0,1.0]:
		var base := Vector3(sign_x*1.255,2.25,0.88)
		_box(base+UP*0.065,Vector3(0.69,0.13,0.72),IVORY)
		for dx: float in [-0.208,0.208]:
			for dz: float in [-0.21,0.21]:
				_box(base+Vector3(dx,0.43,dz),Vector3(0.213,0.66,0.213),IVORY)
		_box(base+UP*0.785,Vector3(0.68,0.105,0.68),LIME)
		_box(base+UP*0.847,Vector3(0.74,0.047,0.74),STONE)
		_turn(base,0.865,0.976,0.519,0.165,COPPER,4)
		_turn(base,0.47,0.64,0.101,0.053,SHADOW,8)
		_turn(base,0.63,0.75,0.026,0.026,SHADOW,6,false)
		for side in range(4):
			var axes := Basis(UP,side*PI/2.0)
			_arch(base+UP*0.628+axes.z*0.319,0.108,WINDOW,axes)
		if sign_x<0.0:
			var clock := base+Vector3(0,0.01,0.55)
			_box(clock-FRONT*0.061,Vector3(0.181,0.181,0.117),LIME)
			for i in range(12):
				var a := TAU*i/12
				var b := TAU*(i+1)/12
				_face(clock,clock+Vector3(cos(a),sin(a),0)*0.11,clock+Vector3(cos(b),sin(b),0)*0.11,clock,SHADOW,FRONT)
			_rod(clock+FRONT*0.01,clock+Vector3(0.041,0.067,0.01),0.017,0.01,LIME)
			_rod(clock+FRONT*0.01,clock+Vector3(-0.056,0,0.01),0.018,0.01,LIME)
		_batch(root,"WestBelfry" if sign_x<0.0 else "EastBelfry")

	_box(Vector3(0,2.145,-0.27),Vector3(2.24,0.068,3.06),COPPER)
	_box(Vector3(0,2.138,-0.25),Vector3(3.27,0.057,1.41),COPPER)
	_turn(Vector3.ZERO,2.14,2.86,1.075,1.075,IVORY,8)
	for i in range(8):
		var axes := Basis(UP,TAU*i/8.0)
		_window(axes.z*0.997+UP*2.38,0.20,0.305,axes)
	_turn(Vector3.ZERO,2.825,2.87,1.115,1.115,SHADOW,8)
	_turn(Vector3.ZERO,2.87,2.956,1.14,1.14,LIME,8)
	_cap(UP*2.965,1.038,0.54,COPPER,24)
	_turn(Vector3.ZERO,3.49,3.75,0.178,0.146,IVORY,8)
	_turn(Vector3.ZERO,3.744,3.831,0.19,0.042,COPPER,8)
	_cross(UP*3.815,0.185)
	_batch(root,"CopperDome")

# The second silhouette across the street is the Church of St George.
# The historical pack key "bell" is kept even though the whole church
# now occupies it. Recessed brick arches rise into a tall striped drum.
func _george(root: Node3D) -> void:
	_box(Vector3(0,0.08,0),Vector3(2.23,0.20,2.07),STONE)
	_box(Vector3(0,0.79,0),Vector3(2.13,1.30,1.97),IVORY)
	_box(Vector3(0,1.57,0),Vector3(2.0,0.42,1.89),RECESS)
	for x: float in [-0.69,0.0,0.69]:
		var at := Vector3(x,0,-0.88)
		var r := 0.39 if x!=0.0 else 0.5
		_turn(at,0.0,1.37,r,r,IVORY)
		_cap(at+UP*1.38,r,0.36,METAL,12)
		_window(at+UP*0.57-FRONT*r,0.115,0.43,Basis(UP,PI))
	_box(Vector3(0,0.53,1.001),Vector3(0.311,0.71,0.059),PORTAL)
	_arch(Vector3(0,0.88,1.04),0.157,PORTAL)
	_batch(root,"Sanctuary")

	for side in range(4):
		var axes := Basis(UP,side*PI/2.0)
		var axis := axes.z*(1.08 if side%2 else 1.0)
		for k: float in [-1.0,1.0]:
			_box(axis+axes.x*k*0.495+UP*0.97,Vector3(0.112,1.66,0.129),LIME,axes)
			_window(axis+axes.x*k*0.795+UP*0.61,0.084,0.32,axes)
		_box(axis+UP*1.47,Vector3(0.91,0.54,0.088),BRICK,axes)
		_arch(axis+UP*1.73+axes.z*0.052,0.445,BRICK,axes)
		for k: float in [-1.0,0.0,1.0]:
			_window(axis+axes.x*k*0.18+UP*1.37+axes.z*0.063,0.091,0.36,axes)
		# Rounded vault and narrow pale archivolt framing the brick.
		for j in range(12):
			var a := PI*j/12
			var b := PI*(j+1)/12
			var c := axis+UP*1.73+axes.z*0.078
			var v := axes.x*cos(a)+UP*sin(a)
			var w := axes.x*cos(b)+UP*sin(b)
			_face(c+v*0.438,c+w*0.438,c+w*0.531,c+v*0.531,LIME,axes.z)
			_face(c+v*0.53,c+w*0.53,c+w*0.53-axes.z*0.82,c+v*0.53-axes.z*0.82,METAL,v+w)
	_batch(root,"BrickArches")

	_turn(Vector3.ZERO,1.70,1.81,1.29,1.29,LIME,8)
	_turn(Vector3.ZERO,1.81,2.057,1.33,0.94,METAL,8)
	_turn(Vector3.ZERO,2.04,2.19,0.89,0.82,IVORY,12)
	_turn(Vector3.ZERO,2.18,2.37,0.89,0.557,METAL,12)
	_batch(root,"SteppedVault")
	_turn(Vector3.ZERO,2.35,3.38,0.562,0.562,BRICK,12)
	for i in range(12):
		var axes := Basis(UP,i*TAU/12.0)
		_window(axes.z*0.548+UP*2.457,0.097,0.708,axes)
		_box(axes.z*0.54+axes.x*0.139+UP*2.87,Vector3(0.048,0.96,0.071),RECESS,axes)
	_turn(Vector3.ZERO,3.36,3.44,0.614,0.614,STONE,12)
	_batch(root,"BrickDrum")
	_cap(UP*3.454,0.575,0.30,BRASS,20)
	_cross(UP*3.74,0.258)
	_batch(root,"Lantern")

func _hill(centre: Vector3) -> void:
	# The crest supports both footprints. The skirt falls below the land
	# surface on every side, including the two side views along the river.
	for i in range(48):
		var a := _ray(i,48)
		var b := _ray(i+1,48)
		var p := centre+a*Vector3(11.8,0,6.95)
		var q := centre+b*Vector3(11.8,0,6.95)
		var toe_a := centre+a*Vector3(18.5,0,14.5)-UP*(centre.y+0.25)
		var toe_b := centre+b*Vector3(18.5,0,14.5)-UP*(centre.y+0.25)
		_face(centre,p,q,centre,Color("#6a773f"),UP)
		var m := p.lerp(toe_a,0.44)+UP*(0.32+0.16*sin(i*0.93))
		var n := q.lerp(toe_b,0.44)+UP*(0.32+0.16*sin(((i+1)%48)*0.93))
		_face(p,q,n,m,Color("#697842").darkened(0.043*absf(sin(i*0.82))),UP)
		_face(m,n,toe_b,toe_a,Color("#526538"),UP)

func _promenade(scene) -> void:
	var x := 5.90
	var edge: float = scene.terrain.far_z(x)
	var at := Vector3(x,0,edge-2.93)
	var radius := 1.165
	# Masonry ledge below the colonnade. Keep the opening to the stairs.
	_box(at+UP*0.32,Vector3(3.86,0.86,3.33),STONE)
	_box(at+UP*0.768,Vector3(3.91,0.085,3.46),LIME)
	_turn(at,0.81,0.888,1.29,1.29,RECESS,24)
	_turn(at,0.888,0.936,1.23,1.23,LIME,24)
	for i in range(8):
		var radial := _ray(i+0.5,8)
		var foot := at+radial*1.005
		_column(foot+UP*0.936,1.73,0.065)
		_box(foot+UP*1.032,Vector3(0.20,0.20,0.20),LIME)
	_turn(at,2.647,2.704,radius,radius,SHADOW,24)
	# Recessed frieze, lower bead and projecting white cornice.
	_turn(at,2.704,2.738,radius*1.02,radius*1.02,LIME,24,false)
	_turn(at,2.738,2.840,radius,radius,IVORY,24,false)
	_turn(at,2.840,2.87,radius,1.195,RECESS,24,false)
	_turn(at,2.87,2.912,1.195,1.221,LIME,24,false)
	_cap(at+UP*2.943,1.136,0.59,METAL,24)
	_turn(at,3.528,3.62,0.123,0.092,STONE,10)
	_turn(at,3.62,3.754,0.064,0.016,BRASS,8)
	for s: float in [-1.0,1.0]:
		var post := at+RIGHT*1.82*s+FRONT*1.55
		_box(post+UP*1.053,Vector3(0.161,0.493,0.16),LIME)
		_box(post+UP*1.313,Vector3(0.215,0.051,0.213),IVORY)
		for i in range(8):
			var stem := post-RIGHT*s*(0.14+i*0.12)
			_turn(stem,0.79,1.198,0.04,0.025,LIME,6,false)
		_box(post-RIGHT*s*0.536+UP*1.21,Vector3(1.036,0.081,0.092),LIME)
		_box(post-RIGHT*s*1.044+UP*1.047,Vector3(0.135,0.48,0.146),LIME)
		_box(post-FRONT*1.48+UP*1.21,Vector3(0.10,0.081,2.98),LIME)
		for j in range(1,16):
			_turn(post-FRONT*0.189*j,0.804,1.18,0.037,0.026,LIME,6,false)
		_box(post-FRONT*2.969+UP*1.034,Vector3(0.136,0.488,0.137),LIME)
		# Retaining wall follows the waterline rather than a flat strip.
		for i in range(8):
			var xx := x+s*(0.933+0.455*i)
			var z: float = scene.terrain.far_z(xx)
			var depth := maxf(0.83,z-at.z-1.56)
			var top := 0.46-0.04*i
			var mid := Vector3(xx,0,z-depth*0.5-0.055)
			_box(mid+UP*(top*0.5-0.13),Vector3(0.465,top+0.26,depth),STONE.darkened(0.07*(i%3)))
			_box(mid+UP*top,Vector3(0.466,0.066,depth+0.05),RECESS)
	for i in range(9):
		var top := 0.811*(9-i)/9.0
		var step := at+FRONT*(1.75+0.15*i)
		_box(step+UP*(top*0.5-0.07),Vector3(1.419,top+0.14,0.154),STONE)
		_box(step+UP*top,Vector3(1.44,0.025,0.168),RECESS)
		for s: float in [-1.0,1.0]:
			_box(step+RIGHT*s*0.781+UP*(top*0.5+0.033),Vector3(0.13,top+0.245,0.155),IVORY)

func _root(scene,label: String,base: Vector3,unit: float) -> Node3D:
	var root := Node3D.new()
	root.name = label
	root.position = base
	root.scale = Vector3.ONE*unit
	scene.world.add_child(root)
	return root

# Two small opaque finishes. World-space coordinates keep the grass
# fixed to the hill and limewash streaks vertical on curved walls.
const SLOPE := """shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
uniform sampler2D meadow : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
varying vec3 slope_pos;
void vertex(){
	slope_pos = VERTEX;
}
void fragment(){
	vec2 p = slope_pos.xz + vec2(0.16,0.62)*slope_pos.y;
	vec2 meadow_light = texture(grain,p*vec2(0.048,0.056)).rg;
	vec3 grass = texture(meadow,p*0.195+meadow_light.r*0.052).rgb;
	vec3 pigment = mix(COLOR.rgb,grass,0.48);
	ALBEDO = pigment * vec3(0.72,0.84,0.76) * (0.62+0.49*meadow_light.r+0.21*meadow_light.g);
	SPECULAR = 0.08;
	ROUGHNESS = 0.97;
}
"""
const MASONRY := """shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
varying vec3 masonry_pos;
varying float base_ao;
varying vec2 wall;
uniform float dusk;
void vertex(){
	masonry_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	base_ao = mix(0.64,1.0,smoothstep(0.05,0.85,VERTEX.y)) * (1.0+min(0.0,NORMAL.y)*0.31);
	// Preserve metric bond on both side walls and on curved apses.
	wall = vec2(abs(NORMAL.x)>abs(NORMAL.z) ? masonry_pos.z : masonry_pos.x,masonry_pos.y);
}
void fragment(){
	vec2 uv = vec2(masonry_pos.x+0.79*masonry_pos.z,masonry_pos.y);
	vec2 patina = texture(grain,uv*vec2(0.31,0.084)).rg;
	float kind = COLOR.a;
	float trim = smoothstep(0.50,0.91,COLOR.r);
	float copper = (kind>0.69 && kind<0.90) ? 1.0 : 0.0;
	vec3 tint = COLOR.rgb*(0.81+0.22*patina.r+0.083*patina.g)*base_ao*(1.0-0.20*trim);
	float ground = 1.0-smoothstep(0.0,0.45,masonry_pos.y+0.11*patina.r);
	tint *= mix(vec3(1.0),vec3(0.47,0.56,0.42),ground);
	if(kind>0.32 && kind<0.60){
		// Staggered river stone and narrower brick courses. Filter the
		// mortar, then drop it entirely at subpixel sizes in the mirror.
		vec2 coord=wall*(kind<0.46 ? vec2(1.93,4.8) : vec2(3.84,9.3));
		vec2 pixel=max(fwidth(coord),vec2(0.008));
		coord.x+=0.5*mod(floor(coord.y),2.0);
		vec2 edge=abs(fract(coord+0.5)-0.5);
		vec2 seam=1.0-smoothstep(vec2(0.0),vec2(0.035,0.062)+pixel*0.55,edge);
		tint*=1.0-0.34*max(seam.x,seam.y)*(1.0-smoothstep(0.28,0.91,max(pixel.x,pixel.y)));
	}
	ALBEDO=tint;
	ROUGHNESS=mix(0.92,0.39,copper);
	METALLIC=0.42*copper;
	SPECULAR=0.14+0.27*copper;
	if(kind<0.31){
		float facing=clamp(abs(dot(NORMAL,VIEW)),0.0,1.0);
		float warm=smoothstep(0.155,0.24,kind)*dusk;
		ALBEDO=COLOR.rgb*vec3(0.64,0.79,0.96);
		EMISSION=vec3(1.0,0.61,0.28)*warm+vec3(0.042,0.061,0.087)*(1.0-facing);
		ROUGHNESS=0.26;
		SPECULAR=0.38;
	}
}
"""
func _finish(scene, slope: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = SLOPE if slope else MASONRY
	mat.set_shader_parameter("grain",scene.reaches.grain())
	if slope:
		mat.set_shader_parameter("meadow",load("res://materials/grass.jpg"))
	return mat

func build(scene) -> void:
	var far_z := 0.0
	for point: Vector3 in scene.water_points:
		far_z = minf(far_z,point.z)
	var z := far_z-19.0
	var church: Vector3 = scene.landmark_point(Vector2(0.29,0.18),z)
	var george: Vector3 = scene.landmark_point(Vector2(0.61,0.18),z)
	var unit: float = (scene.landmark_point(Vector2(0.29,0.075),z).y-church.y)/4.0
	layer = scene.MIRROR_LAYER
	finish = _finish(scene,true)
	_hill((church+george)*0.5)
	scene.landmark_hill = _batch(scene.world,"ChurchHill")
	finish = _finish(scene,false)
	scene.atmosphere.stonework = finish
	_promenade(scene)
	_batch(scene.world,"RiversideRotunda")
	scene.church_landmark = _root(scene,"RosChurch",church,unit)
	scene.bell_landmark = _root(scene,"RosBellTower",george,unit)
	_kostel(scene.church_landmark)
	_george(scene.bell_landmark)
	scene.landmark_tips = PackedVector3Array([church+UP*unit*4.0,george+UP*unit*4.0])
