extends RefCounted
# The town beyond the wooded ridge. Distances are compressed, as on
# Castle Hill. These are original silhouettes, not a surveyed street plan.
# All masonry, glazing and lit flats use a single opaque surface.
const FACADE := """shader_type spatial;
render_mode shadows_disabled,specular_disabled;
uniform float dusk = 0.0;
void fragment() {
	// Diffuse concrete and weathered tile stay well below the sky's value.
	vec3 wall = COLOR.rgb*vec3(0.55,0.57,0.60);
	vec2 px = clamp(fwidth(UV)*0.56,vec2(0.018),vec2(0.38));
	if (COLOR.a>0.1) {
		// UV measures window bays and storeys. Fade subpixel panes into
		// the wall so a slow pan doesn't turn the distant rows into noise.
		vec2 bay = floor(UV);
		vec2 p = abs(fract(UV)-vec2(0.5,0.54));
		bool balcony = COLOR.a>0.7;
		vec2 size = balcony ? vec2(0.44,0.30) : vec2(0.24,0.24);
		vec2 pane = 1.0-smoothstep(size-px,size+px,p);
		float glass = pane.x*pane.y*(1.0-smoothstep(0.14,0.36,max(px.x,px.y)));
		float shade_id = fract(52.982*fract(dot(bay,vec2(0.06711,0.00584))+COLOR.g*7.21));
		float mullion = 1.0-smoothstep(0.0,0.04+px.x,p.x);
		glass *= 1.0-0.36*mullion;
		if (balcony) {
			wall *= 0.81+0.14*smoothstep(0.14,0.24,p.y);
			wall *= 1.0-0.19*smoothstep(0.82,0.98,fract(UV.y));
		}
		// Recessed strips and the shadow just below a sill.
		wall *= 0.89+0.11*smoothstep(0.0,0.24,fract(UV.y));
		wall = mix(wall,vec3(0.14,0.19,0.23)+shade_id*0.092,glass);
		EMISSION = vec3(0.96,0.61,0.32)*dusk*glass*smoothstep(0.71,0.84,shade_id);
	}
	ALBEDO = wall;
	ROUGHNESS = 0.94;
	SPECULAR = 0.08;
}
"""

var mesh := SurfaceTool.new()
var origin := Vector3.ZERO
var axes := Basis.IDENTITY

func _face(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tint: Color,bays := Vector2.ZERO) -> void:
	var normal := (c-a).cross(b-a).normalized()
	for i: int in [0,1,2] if d==a else [0,1,2,0,2,3]:
		mesh.set_color(tint)
		mesh.set_normal(axes*normal)
		mesh.set_uv([Vector2.ZERO,Vector2.DOWN,Vector2.ONE,Vector2.RIGHT][i]*bays)
		mesh.add_vertex(origin+axes*[a,b,c,d][i])

func _block(at: Vector3,size: Vector3,tint: Color,bays := 0,floors := 0,balcony := false) -> void:
	var x := Vector3.RIGHT*size.x*0.5
	var y := Vector3.UP*size.y*0.5
	var z := Vector3.BACK*size.z*0.5
	var plain := Color(tint,0.0)
	var front := Color(tint,0.86 if balcony else 0.45) if bays>0 else plain
	for side: float in [-1.0,1.0]:
		var p := at+z*side
		var r := x*side
		_face(p-r-y,p-r+y,p+r+y,p+r-y,front,Vector2(bays,floors))
		p = at+x*side
		r = -z*side
		_face(p-r-y,p-r+y,p+r+y,p+r-y,front.darkened(0.14) if bays>1 else plain.darkened(0.11),Vector2(2,floors))
	_face(at+y-x+z,at+y-x-z,at+y+x-z,at+y+x+z,plain)

func _flats(x: float,depth: float,yaw: float,n: int,bays: int,paint: Color) -> void:
	origin = Vector3(x,0.0,-depth)
	axes = Basis(Vector3.UP,yaw)
	var h := n*2.36
	var w := bays*2.48
	var trim := Color("#818687")
	_block(Vector3(0,h*0.5,0),Vector3(w,h,8.4),paint,bays,n)
	# Lift head, parapet and paired ventilators, set back from the eaves.
	_block(Vector3(0,h+0.16,0),Vector3(w+0.32,0.34,8.75),trim)
	_block(Vector3(-w*0.18,h+0.86,-0.54),Vector3(3.7,1.58,3.4),paint.darkened(0.13))
	for s: float in [-1.0,1.0]:
		_block(Vector3(s*w*0.39,h+0.52,1.63),Vector3(1.15,0.97,0.91),trim)
		# Projecting stacks of glazed loggias, one bay in from either end.
		var col := s*(w*0.5-3.72)
		_block(Vector3(col,h*0.5+1.18,4.62),Vector3(2.60,h-2.36,1.06),paint.lerp(trim,0.18),1,n-1,true)

func _cottage(scene,x: float,setback: float,yaw: float,roof: Color) -> void:
	var z: float = scene.terrain.far_z(x)-setback
	var eave: float = scene.ground_height_at(Vector2(x,z))+2.76+0.55*sin(x)
	origin = Vector3(x,0,z)
	axes = Basis(Vector3.UP,yaw)
	_block(Vector3.UP*eave*0.5,Vector3(8.1,eave,5.6),Color("#aa9c86").lerp(Color("#81877f"),0.50+0.46*sin(x*1.2)),4,3)
	var a := Vector3(-4.5,eave,3.2)
	var b := Vector3(-2.1,eave+1.97,0)
	var c := Vector3(2.1,eave+1.97,0)
	var d := Vector3(4.5,eave,3.2)
	var back := Vector3(0,0,-6.4)
	_face(a,b,c,d,Color(roof,0))
	_face(d+back,c,b,a+back,Color(roof,0))
	_face(d,c,d+back,d,Color(roof,0))
	_face(a+back,b,a,a+back,Color(roof,0))
	_block(Vector3(1.77,eave+1.22,0.8),Vector3(0.53,2.51,0.54),Color("#836859"))

func _district(scene) -> void:
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Keep a clear sightline between the two districts for the domes.
	_flats(-157,182,0.47,7,8,Color("#b6b4a7"))
	_flats(-120,202,0.71,9,6,Color("#b09887"))
	_flats(-86,151,0.13,6,9,Color("#a6adb0"))
	_flats(-64,178,0.43,8,6,Color("#bab8ac"))
	_flats(-40,153,-0.17,5,7,Color("#b7a18e"))
	_flats(34,149,0.22,6,6,Color("#b2b5ae"))
	_flats(59,184,-0.48,9,7,Color("#a9998b"))
	_flats(83,203,-0.28,8,6,Color("#a1acaf"))
	_flats(103,149,-0.62,5,9,Color("#b9af98"))
	_flats(146,186,-0.18,8,6,Color("#a8afae"))
	_flats(173,166,-0.82,6,8,Color("#b5a295"))
	for x: float in [-123,-83,-68,-41,-26,14,28,55,76,111,132]:
		var k := sin(x*2.49)
		_cottage(scene,x*1.15,56.0+k*5.5,k*0.42,Color("#635952").lerp(Color("#985e45"),0.5+k*0.44))

# Small groups of shrubs along the crest, in the two existing foliage
# batches. The low row catches gaps under the trunks from oblique views.
# Independent of the random streams for the foreground and walk obstacles.
static func ridge_gardens(scene,cores,sprays) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 901711
	for site: Vector3 in [
		Vector3(-62,42,4.0), Vector3(-47,34,3.2), Vector3(-36,48,3.9),
		Vector3(-25,35,2.6), Vector3(-16,50,4.2), Vector3(-9,43,3.5),
		Vector3(-5,55,3.0), Vector3(-1,51,2.75), Vector3(4,48,3.6),
		Vector3(10,54,3.2), Vector3(14,25,3.8), Vector3(21,34,3.2),
		Vector3(28,48,4.1), Vector3(36,34,2.8), Vector3(43,41,3.7),
		Vector3(55,29,3.0), Vector3(68,43,4.5)]:
		var hue := Color("#394f3c").lerp(Color("#6d803f"),rng.randf())
		for k in range(4):
			var x := site.x+(k-1.5)*2.1+rng.randf_range(-0.6,0.6)
			var z: float = scene.terrain.far_z(x)-site.y+rng.randf_range(-2.2,2.2)
			var y: float = scene.ground_height_at(Vector2(x,z))
			var h := site.z*rng.randf_range(0.68,1.28)
			var width := rng.randf_range(3.6,5.8)
			var size := Vector3(width,h*1.23,width*0.86)
			var center := Vector3(x,y+0.35*h,z)
			var angle := rng.randf()*TAU
			var tint := hue.lerp(Color("#9d9b51"),rng.randf()*0.23)
			cores.root_y = y
			sprays.root_y = y
			sprays.stand = Vector2(x,z)
			cores.add(center,size*0.76,tint.darkened(0.21),angle)
			sprays.crown(center,size,tint,angle+0.78)

static func build(scene) -> void:
	var district := new()
	district._district(scene)
	var town := MeshInstance3D.new()
	town.name = "RosSkyline"
	town.layers = scene.DRY_DETAIL
	town.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	town.mesh = district.mesh.commit()
	var surface := ShaderMaterial.new()
	surface.shader = Shader.new()
	surface.shader.code = FACADE
	town.material_override = surface
	scene.skyline = surface
	scene.world.add_child(town)
