extends RefCounted
# Constructed Ros cross-sections in world metres. +X runs downstream.
# The waterline, sounding queries and render mesh use the same functions.
# Geometry continues around two bends beyond each walking boundary.
const HALF_WIDTH_M: float = 252.0
## Dry ground used when planting the banks and publishing the default LAB pack.
## Keep it identical across both paths so activating the pack preserves roots.
const DEFAULT_BANK_RELIEF: float = 1.0
const NEAR_GRID_M := 84
const MAX_DEPTH_M: float = 5.5
const WATER_STEPS: int = 36
# Dense around the strand and footpaths. Spacing grows towards the skyline.
const DRY_ROWS = [0.16,0.36,0.61,0.91,1.26,1.63,2.0,2.35,2.70,3.05,3.40,3.75,4.10,4.50,5.0,5.6,6.3,7.15,8.2,9.4,10.8,12.5,14.5,17.0,20.0,24.0,29.0,35.0,43.0,54.0,69.0]
const WET_EARTH := Color("#645742")
const GRAVEL := Color("#847f71")
const SAND := Color("#b4a278")
const MEADOW := Color("#788145")
const GRASS := Color("#485f32")
const TRAIL := Color("#9a855e")
const SILT := Color("#504d3d")
var _near_adjust: float = 0.0
var _far_adjust: float = 0.0

func configure(points: PackedVector3Array) -> void:
	# Bound every projected edge, including the long diagonal sides. The
	# padding also covers the chord error of the sampled bank mesh.
	_near_adjust = 0.0
	_far_adjust = 0.0
	for i in range(points.size()):
		var a: Vector3 = points[i]
		var b: Vector3 = points[(i+1)%points.size()]
		var segments: int = maxi(1,ceili(absf(b.x-a.x)/0.2))
		for j in range(segments):
			var p: Vector3 = a.lerp(b,float(j)/segments)
			_near_adjust += maxf(0.0,p.z+0.14-near_z(p.x))
			_far_adjust += minf(0.0,p.z-0.14-far_z(p.x))

func _bend(x: float) -> float:
	var radius := absf(x)
	var local := (2.58*sin(x*0.092)+1.19*sin(x*0.162-0.91))*smoothstep(1.0,18.0,radius)
	# The thalweg disappears behind a wooded promontory, then doubles
	# back out of sight. The far clip plane never defines a waterline.
	var reach := radius*(1.0 if x>0 else 0.91)
	return local-41.0*smoothstep(68.0,150.0,reach)+59.0*smoothstep(152.0,224.0,reach)

func near_z(x: float) -> float:
	return _near_adjust-3.82+_bend(x)+0.68*sin(x*0.302+0.41)+0.24*cos(x*0.8-0.31)+0.093*sin(x*1.79+0.08)

func far_z(x: float) -> float:
	return _far_adjust-28.43+_bend(x)+0.92*sin(x*0.27+0.14)-0.48*cos(x*0.51+0.92)+0.15*sin(x*1.01)

# Constant fractional cross-channel position defines a streamline. The
# derivative gives the actual drift of floats, foam, leaves and schools.
func streamline(x: float, fraction: float) -> float:
	return lerpf(far_z(x),near_z(x),fraction)

func current(p: Vector2) -> Vector2:
	var far := far_z(p.x)
	var width := near_z(p.x)-far
	var fraction := (p.y-far)/width
	if fraction<=0.0 or fraction>=1.0 or absf(p.x)>HALF_WIDTH_M:
		return Vector2.ZERO
	var slope := (streamline(p.x+0.6,fraction)-streamline(p.x-0.6,fraction))/1.2
	var core := 4.0*fraction*(1.0-fraction)
	var speed := (0.058+0.205*core)*clampf(25.0/width,0.80,1.22)
	return Vector2(1.0,slope).normalized()*speed

func depth(p: Vector2) -> float:
	return _bed(p.x,near_z(p.x)-p.y,p.y-far_z(p.x))

# Distances to the two banks increase into the river. A low sandy shelf
# drops to a winding channel, with two scour pools and a downstream bar.
func _bed(x: float, near_m: float, far_m: float) -> float:
	if near_m <= 0.0 or far_m <= 0.0:
		return 0.0
	var u: float = near_m/(near_m+far_m)
	var arch: float = 4.0*u*(1.0-u)
	var axis: float = 0.54+0.082*sin(x*0.158+0.57)+0.041*cos(x*0.26)
	var cross: float = (u-axis)/0.18
	var channel: float = (1.27+0.18*sin(x*0.22))*exp(-cross*cross)
	var ledge: float = 2.25+0.91*sin(x*0.20)+0.41*cos(x*0.43)
	var shelf: float = smoothstep(ledge,ledge+3.1,near_m)*smoothstep(1.2,5.1,far_m)
	var upstream: float = exp(-0.021*(x+7.0)*(x+7.0)-0.071*(near_m-13.0)*(near_m-13.0))
	var downstream: float = exp(-0.018*(x-26.0)*(x-26.0)-0.082*(near_m-12.0)*(near_m-12.0))
	var ridge: float = near_m-(6.9+0.16*(x-12.0))
	var bar: float = exp(-0.014*(x-12.0)*(x-12.0)-0.21*ridge*ridge)
	var ripples: float = 0.061*sin(x*0.76+near_m*1.4)+0.044*cos(x*1.23-near_m*0.81)
	var profile: float = 1.58+channel+2.02*upstream+1.48*downstream-1.40*bar+ripples
	return clampf(arch*profile+1.12*shelf,0.0,MAX_DEPTH_M)

func height_at(p: Vector2, relief: float = DEFAULT_BANK_RELIEF) -> float:
	var from_near: float = p.y-near_z(p.x)
	var from_far: float = far_z(p.x)-p.y
	if from_near <= 0.0 and from_far <= 0.0:
		return -_bed(p.x,-from_near,-from_far)
	var d: float = maxf(from_near,from_far)
	var opposite: bool = from_far > 0.0
	return _dry_height(p.x,d,opposite,relief,_path(p.x,d,opposite))

# A worn path with two short approaches to clearings by the water.
func path_weight(p: Vector2) -> float:
	var from_near: float = p.y-near_z(p.x)
	var from_far: float = far_z(p.x)-p.y
	return _path(p.x,maxf(from_near,from_far),from_far>0.0)

func trail_axis(x: float) -> float:
	return 3.04+0.56*sin(x*0.22)+0.22*sin(x*0.53+0.6)

func _path(x: float, d: float, opposite: bool) -> float:
	if d <= 0.0 or d > 5.6:
		return 0.0
	var axis := trail_axis(x)
	var width: float = 0.69+0.09*sin(x*0.91)
	var trail: float = 1.0-smoothstep(0.18,width,absf(d-axis))
	if opposite:
		return trail*0.68*(1.0-smoothstep(11.0,25.0,absf(x+5.0)))
	var access: float = minf(absf(x+6.3-0.57*d),absf(x-19.2+0.65*d))
	var spur: float = (1.0-smoothstep(0.14,0.75,access))*(1.0-smoothstep(axis,axis+0.55,d))
	return maxf(trail,spur)*smoothstep(0.14,0.9,d)*(1.0-smoothstep(36.0,49.0,absf(x)))

func _dry_height(x: float, d: float, opposite: bool, relief: float, path: float) -> float:
	var phase: float = 2.6 if opposite else 0.0
	var bluff: float = 0.5+0.5*sin(x*0.19+phase+0.52*cos(x*0.27))
	var rise: float = 0.075*d/(1.0+0.038*d)
	var terrace: float = (0.48+0.59*bluff)*smoothstep(5.5-3.0*bluff,17.0,d)
	var ridge: float = (2.8+1.85*sin(x*0.106+phase)+0.87*cos(x*0.28))*smoothstep(23.0,65.0,d)
	# Staggered terraces on the distant bank, outside the paths and
	# landing sites. Keep the original crest at the mesh boundary.
	if opposite and d>16.0 and d<69.0:
		var bench := smoothstep(16.0,34.0,d)*(1.0-smoothstep(54.0,69.0,d))
		ridge += bench*(0.43*sin(x*0.31+d*0.24)+0.24*cos(x*0.63-d*0.12))
		ridge -= 0.63*bench*exp(-0.009*x*x)
	var rough: float = 0.032*sin(0.81*x+0.58*d)+0.017*cos(1.87*x-1.12*d)
	# The LAB relief setting adjusts only positive, dry elevations. It
	# cannot move a shoreline, deepen the channel or lift the outer edge.
	var mound: float = (0.105+0.11*bluff+rough)*smoothstep(0.0,1.9,d)*(1.0-smoothstep(16.0,38.0,d))
	# Exposed shelves where the outside bank erodes. Taper before
	# reaching any walking path and leave the strand at exactly y=0.
	var cut := smoothstep(0.63,0.94,bluff)*(1.0 if opposite else smoothstep(49.0,61.0,absf(x)))
	# Short shelves break away in scallops. The old wet grid, soundings,
	# shore crossing and approach paths remain at their original positions.
	var wave := sin(1.17*x+phase)+0.54*cos(2.21*x-0.43*d)
	var pocket := smoothstep(0.13,1.34,wave)
	var toe := 0.039+0.24*pocket
	var shelf := smoothstep(toe,toe+0.33+rough,d)*(1.0-smoothstep(0.69,3.8,d))
	var face := cut*shelf*(0.61+1.5*rough-0.31*pocket)
	# Small slumps along the walkable side soften out before the track.
	var erosion := smoothstep(0.47,0.88,bluff)*smoothstep(1.45,2.65,absf(x))
	var lip := smoothstep(0.01+toe,0.38+toe,d)*(1.0-smoothstep(0.57,1.58,d))
	var slump := erosion*lip*(0.155-0.12*pocket+0.52*rough)*(1.0-path)
	var fan := cut*pocket*0.081*smoothstep(0.0,0.16,d)*(1.0-smoothstep(0.25,0.74,d))
	return rise+terrace+ridge+relief*(mound+face+slump+fan)-0.032*path

func _tint(x: float, z: float, d: float, height: float, path: float) -> Color:
	var fleck: float = 0.54*sin(x*1.72+z*0.91)+0.46*cos(x*0.77-z*2.41)
	var gravel: float = smoothstep(0.23,0.98,sin(x*0.48+0.33*z)+0.61*fleck)
	var strand: Color = SAND.lerp(GRAVEL,gravel)
	if d <= 0.0:
		return WET_EARTH.lerp(strand,smoothstep(0.0,0.35,-d)).lerp(SILT,smoothstep(0.25,3.6,-height))
	var edge: float = 0.97+0.48*sin(x*0.37+z*0.126)+0.26*fleck
	var grass: Color = GRASS.lerp(MEADOW,clampf(0.45+0.32*sin(x*0.44-z*0.73)+0.25*fleck,0.0,1.0))
	var bank: Color = WET_EARTH.lerp(strand,smoothstep(0.0,0.48,d))
	return bank.lerp(grass,smoothstep(edge*0.55,edge+0.45,d)).lerp(TRAIL,path)

func mesh(material: ShaderMaterial, relief: float) -> ArrayMesh:
	if material == null or not is_finite(relief) or relief < 0.0 or relief > 2.0:
		return null
	# Decimate distant geometry, preserving the same shared edge vertices.
	var columns := PackedFloat32Array()
	for i in range(-int(HALF_WIDTH_M),-NEAR_GRID_M,4):
		columns.append(float(i))
	for i in range(-NEAR_GRID_M,-48):
		columns.append(float(i))
	for i in range(-96,97):
		columns.append(0.5*i)
	for i in range(49,NEAR_GRID_M+1):
		columns.append(float(i))
	for i in range(NEAR_GRID_M+4,int(HALF_WIDTH_M)+1,4):
		columns.append(float(i))
	var cols: int = columns.size()
	var dry: int = DRY_ROWS.size()
	var rows: int = WATER_STEPS+1+2*dry
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var strand := PackedVector2Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	vertices.resize(rows*cols)
	colors.resize(rows*cols)
	strand.resize(rows*cols)
	normals.resize(rows*cols)
	indices.resize(6*(rows-1)*(cols-1))
	# Put the invariant submerged rows first, from the far to the near
	# waterline. Negative row indices wrap to the far bank at the end.
	for col in range(cols):
		var x: float = columns[col]
		var close_z: float = near_z(x)
		var distant_z: float = far_z(x)
		for row in range(-dry,WATER_STEPS+dry+1):
			var index: int = posmod(row,rows)*cols+col
			var z: float
			var h: float
			var d: float
			var path: float = 0.0
			if row < 0 or row > WATER_STEPS:
				var opposite: bool = row < 0
				d = DRY_ROWS[-row-1 if opposite else row-WATER_STEPS-1]
				z = distant_z-d if opposite else close_z+d
				path = _path(x,d,opposite)
				h = _dry_height(x,d,opposite,relief,path)
			else:
				var u: float = float(row)/WATER_STEPS
				z = lerpf(distant_z,close_z,u-0.043*sin(TAU*u))
				d = -minf(z-distant_z,close_z-z)
				h = -_bed(x,close_z-z,z-distant_z)
			vertices[index] = Vector3(x,h,z)
			colors[index] = _tint(x,z,d,h,path)
			strand[index] = Vector2(d,path)
	var cursor: int = 0
	for row in range(-dry,WATER_STEPS+dry+1):
		var offset: int = posmod(row,rows)*cols
		var above: int = posmod(maxi(-dry,row-1),rows)*cols
		var below: int = posmod(mini(WATER_STEPS+dry,row+1),rows)*cols
		for col in range(cols):
			var i: int = offset+col
			var along: Vector3 = vertices[offset+mini(cols-1,col+1)]-vertices[offset+maxi(0,col-1)]
			var across: Vector3 = vertices[below+col]-vertices[above+col]
			normals[i] = across.cross(along).normalized()
			if col+1 == cols or below == offset:
				continue
			var j: int = below+col
			indices[cursor] = i
			indices[cursor+1] = i+1
			indices[cursor+2] = j
			indices[cursor+3] = j
			indices[cursor+4] = i+1
			indices[cursor+5] = j+1
			cursor += 6
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = strand
	arrays[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	result.surface_set_material(0,material)
	result.set_meta("bank_relief",relief)
	result.set_meta("wet_columns",cols)
	return result
