extends Node3D
# Detail for the submerged Ros camera. Fixed-size instanced batches. Static
# decorations are anchored to individual bed triangles, so a moving diver
# sees the same stones and rooted leaves from both directions.
# The same drifting folds of light cross foliage, stone and fish.
# Reuse the bed's R8 caustic atlas. On low quality both reads drop out.
const FOLDS := """
uniform sampler2D caustic_tex : hint_default_black,filter_linear_mipmap,repeat_enable;
uniform vec3 sun_flecks = vec3(0.0);
varying vec3 water_position;
float dapple(vec3 point) {
	if (sun_flecks.z<=0.008) { return 1.0; }
	vec2 p = point.xz - point.y*sun_flecks.xy;
	float a = texture(caustic_tex,p*0.34+vec2(-0.045,0.014)*TIME).r;
	float b = texture(caustic_tex,vec2(p.x+p.y,p.y-p.x)*0.224-vec2(0.012,0.026)*TIME).r;
	return 1.0+sun_flecks.z*(1.0-smoothstep(0.2,5.0,-point.y)*0.66)*(0.83*a*b+0.10*(a+b)-0.08);
}
"""
const COBBLES := """shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
""" + FOLDS + """
uniform sampler2D stone : source_color,filter_linear_mipmap,repeat_enable;
void vertex(){
	water_position = VERTEX;
}
void fragment(){
	vec2 uv = water_position.xz + vec2(0.53,0.69)*water_position.y;
	vec3 rock = texture(stone,uv*1.7).rgb;
	float algae = smoothstep(0.27,0.91,rock.g+0.21*dot(NORMAL,VIEW_MATRIX[1].xyz));
	vec3 patina = mix(vec3(1.0,1.0,0.94),vec3(0.58,0.78,0.46),algae);
	ALBEDO = COLOR.rgb*(0.48+0.98*rock)*patina*dapple(water_position);
	ROUGHNESS = 0.72;
	SPECULAR = 0.20;
}
"""
const WEEDS := """shader_type spatial;
render_mode world_vertex_coords, cull_disabled;
""" + FOLDS + """
uniform vec3 watch_point;
void vertex(){
	vec2 current = 2.0*INSTANCE_CUSTOM.rg-1.0;
	float phase = TIME*1.73 - dot(VERTEX.xz,current)*4.2 + INSTANCE_CUSTOM.b*3.8;
	float reach = max(0.0,VERTEX.y-MODEL_MATRIX[3].y);
	// Water accelerates above the bed. A lateral flutter travels from
	// the fixed root to the blade tip with the local eddy.
	float tip = UV.y*UV.y;
	vec2 crossflow = vec2(-current.y,current.x);
	float wake = sin(phase-UV.y*2.6);
	vec2 bend = current*(0.76+0.30*wake)+crossflow*(0.21*sin(phase*1.51-UV.y*4.3));
	VERTEX.xz += reach*UV.y*bend;
	VERTEX.y -= reach*tip*dot(bend,bend)*0.46;
	NORMAL.xz += crossflow*tip*wake*0.37;
	// Bend only the close foreground fronds between the lens and the
	// observed fish. Preserve silhouettes behind and to either side.
	if (CAMERA_POSITION_WORLD.y < -0.01) {
		vec2 line=watch_point.xz-CAMERA_POSITION_WORLD.xz;
		vec2 root_delta=MODEL_MATRIX[3].xz-CAMERA_POSITION_WORLD.xz;
		float t=clamp(dot(line,root_delta)/max(dot(line,line),0.01),0.0,1.0);
		float away=length(root_delta-t*line);
		float strength=(1.0-smoothstep(0.12,0.46,away))*(1.0-smoothstep(0.78,1.0,t));
		VERTEX.y=mix(VERTEX.y,MODEL_MATRIX[3].y+(VERTEX.y-MODEL_MATRIX[3].y)*0.14,strength);
	}
	water_position = VERTEX;
}
void fragment(){
	float rim = abs(UV.x*2.0-1.0);
	float vein = 1.0-smoothstep(0.03,0.19,rim);
	float ridge = 0.5+0.5*cos(23.0*rim+UV.y*2.1);
	float fine = 1.0-smoothstep(0.055,0.22,fwidth(rim));
	float blade = 0.81+0.22*rim+(0.34*vein+0.12*(ridge-0.5))*fine;
	float curl = (UV.x-0.5)*2.0;
	NORMAL = normalize(NORMAL+vec3(curl*0.32,0.09*UV.y,0.0));
	ALBEDO = COLOR.rgb*blade*dapple(water_position);
	ROUGHNESS = 0.57;
	SPECULAR = 0.21;
}
"""
const DUST := """shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
varying float glimmer;
varying vec3 sediment;
void vertex(){
	vec3 origin = MODEL_MATRIX[3].xyz;
	float t = TIME*(0.58 + 0.35*INSTANCE_CUSTOM.x) + 40.0*INSTANCE_CUSTOM.y;
	float phase = fract(t*0.106);
	vec2 flow = INSTANCE_CUSTOM.zw*2.0-1.0;
	origin.xz += flow*(phase-0.5)*3.7 + vec2(0.16*cos(t),0.09*sin(t*0.85));
	float flake=step(0.74,INSTANCE_CUSTOM.x);
	origin.y += 0.084*sin(1.4*t)+(0.5-phase)*flake*0.18;
	sediment=mix(vec3(0.85,0.92,0.75),vec3(0.58,0.48,0.29),flake);
	sediment*=1.0-0.36*smoothstep(0.4,4.0,-origin.y);
	float range_m = distance(CAMERA_POSITION_WORLD,origin);
	glimmer = smoothstep(0.35,1.6,range_m)*(1.0-smoothstep(5.2,9.0,range_m));
	glimmer *= smoothstep(0.0,0.17,phase)*(1.0-smoothstep(0.83,1.0,phase));
	glimmer *= (0.13 + 0.25*INSTANCE_CUSTOM.x)*(0.79+0.21*sin(4.1*t));
	float size = (0.006+0.015*INSTANCE_CUSTOM.y)*max(1.0,range_m*0.39);
	VERTEX.x *= 1.0+flake*(0.36+0.57*cos(t));
	VERTEX = origin-MODEL_MATRIX[3].xyz +
		(INV_VIEW_MATRIX[0].xyz*VERTEX.x+INV_VIEW_MATRIX[1].xyz*VERTEX.y)*size;
}
void fragment(){
	vec2 v = UV*2.0-1.0;
	ALBEDO=sediment;
	ALPHA=glimmer*(1.0-smoothstep(0.0,1.0,dot(v,v)));
}
"""
const LIGHT := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
uniform vec3 shaft_slope;
uniform vec3 beam_color;
varying float strength;
varying float phase;
void vertex(){
	vec3 origin=MODEL_MATRIX[3].xyz;
	float t = 0.5-VERTEX.y;
	float h = INSTANCE_CUSTOM.x*5.6;
	phase = TIME*0.52 + INSTANCE_CUSTOM.z*40.0;
	vec3 end = shaft_slope*(h*t);
	vec3 across = INV_VIEW_MATRIX[0].xyz;
	across.y = 0.0;
	float width=(0.16+INSTANCE_CUSTOM.y*0.93)*(1.0+0.44*t);
	VERTEX = end+across*(width*VERTEX.x + 0.09*sin(phase+t));
	float d = distance(CAMERA_POSITION_WORLD,origin+end);
	strength = smoothstep(0.6,1.8,d)*(1.0-smoothstep(6.8,12.0,d));
	strength *= (0.054+0.104*INSTANCE_CUSTOM.w)*(1.0-0.47*t);
}
void fragment(){
	float width = abs(2.0*UV.x-1.0);
	float glow = 1.0-smoothstep(0.0,1.0,width);
	float ripple = sin(phase+26.0*UV.x);
	float shimmer = 0.74 + 0.19*ripple + 0.13*cos(phase*0.75-43.0*UV.x+ripple);
	ALBEDO=beam_color*vec3(0.82,1.0,0.90);
	ALPHA=strength*shimmer*glow*(1.0-smoothstep(0.06,1.0,UV.y));
}
"""
class Batch:
	var mm := MultiMesh.new()
	var count := 0

	func put(at: Vector3,axes: Basis,tint: Color,custom: Color=Color.WHITE) -> void:
		if count>=mm.instance_count:
			return
		mm.set_instance_transform(count,Transform3D(axes,at))
		if mm.use_colors:
			mm.set_instance_color(count,tint)
		if mm.use_custom_data:
			mm.set_instance_custom_data(count,custom)
		count += 1

var _scene: WeakRef
var _bed := PackedVector3Array()
var _xs := PackedFloat32Array()
var _rows := 0
var _last := Vector2.INF
var _tier := -1
var _plants: Batch
var _rocks: Batch
var _shells: Batch
var _motes: Batch
const Nursery = preload("res://ros_nursery.gd")
var _fries: Batch
var _bubbles: Batch
var _trunks: Batch
var _rays: Batch
var _rock_material: ShaderMaterial
var _last_light := Vector3.ZERO
var _weed_material: ShaderMaterial
var _shaft_material: ShaderMaterial

static func _shader(code: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = code
	return material

static func _ribbons() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for blade in range(7):
		var a := 2.4*blade
		var out := Vector3(sin(a),0,cos(a))
		var side := Vector3(cos(a),0,-sin(a))
		# Narrow, gently twisting centre ribbons and recurved outer leaves
		# share the same six sections. The root stays buried on a slope.
		var broad := blade==3 or blade==6
		var height := 1.0-0.079*blade
		var spread := 0.09+0.038*blade
		var base_colour := Color("#31492c") if broad else Color("#354124")
		var end_colour := Color("#91af64") if broad else Color("#a1b659")
		for row in range(6):
			var t := row*0.20
			var width := (0.016+0.006*sin(a))*(0.72+0.46*sin(t*PI))*(1.0-0.91*pow(t,5))
			if broad:
				width = 0.007+0.043*pow(maxf(0.0,sin(t*t*PI)),0.72)
			var centre := out*(0.026+spread*t*t)+Vector3.UP*(height*t*(1.0-0.047*blade*t*t))
			centre += side*0.046*t*sin(t*5.7+a)
			var twist := 0.72*t*sin(a+t*2.6)
			var across := side*cos(twist)+out*sin(twist)
			var face := out*cos(twist)-side*sin(twist)
			for hand: float in [-1.0,1.0]:
				tool.set_uv(Vector2(0.5+0.5*hand,t))
				tool.set_normal((face+Vector3.UP*(0.24+t*spread*2.7)+across*hand*0.21).normalized())
				tool.set_color(base_colour.lerp(end_colour,smoothstep(0.0,1.0,t)))
				tool.add_vertex(centre+across*(width*hand))
			if row>0:
				var base := blade*12+(row-1)*2
				for i in [0,2,1,1,2,3]:
					tool.add_index(base+i)
	return tool.commit()

# Low granite cobbles and the curved upper valve of a river mussel. The
# asymmetric bands on the latter taper to the hinge at one end.
static func _valve(shell: bool) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 12 if shell else 8
	var widths := [1.0,0.92,0.76,0.56,0.32,0.03] if shell else [1.0,0.855,0.51,0.025]
	var heights := [-0.12,0.07,0.198,0.28,0.327,0.35] if shell else [-0.29,0.33,0.71,0.81]
	for row in range(widths.size()):
		var radius := float(widths[row])
		var y := float(heights[row])
		for i in range(n):
			var a := TAU*i/n
			var p := Vector3(cos(a),0,sin(a))*radius
			if shell:
				p.z *= 0.54+0.23*p.x
				p.x -= (1.0-radius)*0.55
				p.y = y
			else:
				p.z *= 0.85+0.11*cos(3.0*a)
				p.x *= 1.0+0.13*sin(2.0*a)
				p.y = y+0.093*radius*cos(a*3.0)
			var shade := Color("#aca390").darkened(0.28-0.26*y+0.04*sin(a))
			if shell:
				shade = [Color("#4d4634"),Color("#dac184"),Color("#878161"),Color("#605843"),Color("#83755a"),Color("#c4b585")][row]
			tool.set_normal((Vector3(p.x+0.18*(1.0-radius),maxf(0.11,1.25-radius),p.z)).normalized())
			tool.set_color(shade)
			tool.add_vertex(p)
			if row>0:
				var u := (row-1)*n+i
				var v := (row-1)*n+(i+1)%n
				for k in [u,v,u+n,v,v+n,u+n]:
					tool.add_index(k)
	# Close the small crown of the last ring.
	var top := (widths.size()-1)*n
	for i in range(1,n-1):
		for k in [top,top+i,top+i+1]:
			tool.add_index(k)
	return tool.commit()

func _batch(label: String,mesh: Mesh,material: Material,limit: int,custom: bool) -> Batch:
	var group := Batch.new()
	var batch := group.mm
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.use_custom_data = custom
	batch.use_colors = label!="CurrentMotes" and label!="SurfaceRays"
	batch.instance_count = limit
	batch.visible_instance_count = 0
	var part := MultiMeshInstance3D.new()
	part.name = label
	part.layers = 1
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.multimesh = batch
	part.material_override = material
	part.extra_cull_margin = 6.0 if label in ["SurfaceRays","RiverBubbles"] else 1.1
	add_child(part)
	return group

func setup(scene) -> void:
	if _scene!=null:
		return
	_scene = weakref(scene)
	# These first rows also define the water surface. Cache only the wet
	# triangles once. No mesh reads or CPU particle updates per frame.
	var mesh: ArrayMesh = scene.banks_mesh.mesh
	var cols: int = mesh.get_meta("wet_columns")
	_rows = scene.terrain.WATER_STEPS
	# The terrain stores wet vertices first, but the index buffer starts
	# with the far dry slope. Share the original wet triangles verbatim,
	# including the shoreline vertex normals and silt coordinates. Keep
	# dry faces out of the depth prepass and the colour pass on a dive.
	var bank := mesh.surface_get_arrays(0)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	var wet_count := cols*(_rows+1)
	for attribute in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV]:
		data[attribute] = bank[attribute].slice(0,wet_count)
	var first: int = scene.terrain.DRY_ROWS.size()*(cols-1)*6
	data[Mesh.ARRAY_INDEX] = bank[Mesh.ARRAY_INDEX].slice(first,first+_rows*(cols-1)*6)
	_bed = data[Mesh.ARRAY_VERTEX]
	var wet_mesh := ArrayMesh.new()
	wet_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	wet_mesh.surface_set_material(0,scene.shore_material)
	var bottom := MeshInstance3D.new()
	bottom.name = "RosWetBed"
	bottom.mesh = wet_mesh
	bottom.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bottom)
	for i in range(cols):
		_xs.append(_bed[i].x)
	var pearl := StandardMaterial3D.new()
	pearl.vertex_color_use_as_albedo = true
	pearl.cull_mode = BaseMaterial3D.CULL_DISABLED
	pearl.roughness = 0.34
	_rock_material = _shader(COBBLES)
	_rock_material.set_shader_parameter("stone",load("res://materials/stone.jpg"))
	var folds: Texture2D = scene.shore_material.get_shader_parameter("caustic_tex")
	_rock_material.set_shader_parameter("caustic_tex",folds)
	var wood := _shader(Nursery.WOOD)
	wood.set_shader_parameter("bark",load("res://materials/bark.jpg"))
	_trunks = _batch("SunkenTimber",Nursery.snag(),wood,36,false)
	_fries = _batch("Minnows",Nursery.minnow(),_shader(Nursery.FRY),144,true)
	var particle := QuadMesh.new()
	_bubbles = _batch("RiverBubbles",particle,_shader(Nursery.GAS),160,true)
	_weed_material = _shader(WEEDS)
	_weed_material.set_shader_parameter("caustic_tex",folds)
	_plants = _batch("WaterGrass",_ribbons(),_weed_material,530,true)
	_rocks = _batch("RiverCobbles",_valve(false),_rock_material,540,false)
	_shells = _batch("MusselBeds",_valve(true),pearl,260,false)
	_motes = _batch("CurrentMotes",particle,_shader(DUST),490,true)
	_shaft_material = _shader(LIGHT)
	_rays = _batch("SurfaceRays",particle,_shaft_material,32,true)
	hide()

static func _floor_basis(normal: Vector3,yaw: float,scale: Vector3) -> Basis:
	return Basis(Quaternion(Vector3.UP,normal))*Basis(Vector3.UP,yaw)*Basis.from_scale(scale)

func _scatter(centre: Vector2,tier: int) -> void:
	var groups: Array[Batch] = [_plants,_rocks,_shells,_motes,_rays,_trunks,_fries,_bubbles]
	for batch in groups:
		batch.count = 0
	var rng := RandomNumberGenerator.new()
	var radius := 12.0-1.5*tier
	var area := radius*radius
	var width := _xs.size()
	var first := maxi(0,_xs.bsearch(centre.x-radius)-1)
	var last := mini(width-1,_xs.bsearch(centre.x+radius))
	for x in range(first,last):
		for row in range(_rows):
			var i := row*width+x
			# Alternate dense columns. Keep the coarser outer reach intact.
			if _xs[x+1]-_xs[x]<0.75 and ((x+row)&1)==0:
				continue
			var root := _bed[i]
			var right := _bed[i+1]
			var far := _bed[i+width]
			if absf(root.z-centre.y)>radius+1.0:
				continue
			# Cell identity, never the camera, selects the site and appearance.
			rng.seed = 81327+i*7159
			if rng.randf()<0.17*tier:
				continue
			var u := rng.randf()
			var v := rng.randf()
			if u+v>1.0:
				root = _bed[i+width+1]
				u = 1.0-u
				v = 1.0-v
			var p := root+(right-root)*u+(far-root)*v
			var pos := Vector2(p.x,p.z)
			var d2 := pos.distance_squared_to(centre)
			if p.y> -0.15 or d2>area:
				continue
			var up := (far-root).cross(right-root).normalized()
			if up.y<0.0:
				up = -up
			var yaw := rng.randf()*TAU
			var patch := sin(p.x*1.13+p.z*0.64)+0.72*cos(p.z*1.86-p.x*0.41)
			var value := rng.randf()
			# Wet rows follow the same streamlines as terrain.current. Use the
			# cached tangent instead of solving the bed again per instance.
			var tangent := right-_bed[i]
			var f := (float(row)+0.5)/_rows
			var drift := Vector2(tangent.x,tangent.z).normalized()*(0.084+1.19*f*(1.0-f))+Vector2.ONE*0.5
			if p.y< -0.86 and d2<45.0 and up.y>0.79 and i%23==4:
				var length := rng.randf_range(0.54,1.08)
				_trunks.put(p,_floor_basis(up,yaw,Vector3.ONE*length),Color.WHITE)
			if p.y< -0.61 and d2<31.0 and i%13==1:
				for b in range(7-tier):
					_bubbles.put(p,Basis.IDENTITY,Color.WHITE,Color(rng.randf(),rng.randf(),drift.x,drift.y))
			if patch> -0.12 and value<0.71 and up.y>0.53:
				var h := minf(-p.y*0.70,rng.randf_range(0.20,0.68)*(1.0+0.19*patch))
				var span := Vector3(0.54+h,h,0.54+h)
				var tint := Color("#9eb987").lerp(Color("#fff3ad"),rng.randf())
				_plants.put(p-Vector3.UP*0.032,Basis(Vector3.UP,yaw)*Basis.from_scale(span),tint,Color(drift.x,drift.y,rng.randf(),1.0))
				if tier<2 and d2<19.0:
					var side := up.cross(Vector3.RIGHT).normalized()
					for k in [-1,1]:
						var root_pos: Vector3 = p+side*(0.123*k)-up*0.048
						_plants.put(root_pos,Basis(Vector3.UP,yaw+k)*Basis.from_scale(span*0.81),tint,Color(drift.x,drift.y,rng.randf(),1.0))
				if d2<24.0 and p.y< -1.26 and i%9==1:
					var seed_value := rng.randf()
					for j in range(11-2*tier):
						var pos3 := p+Vector3(rng.randf_range(-0.31,0.31),h+0.14+rng.randf()*0.16,rng.randf_range(-0.18,0.18))
						var orient := Basis(Vector3.UP,rng.randf_range(-0.25,0.25)-atan2(tangent.z,tangent.x))
						_fries.put(pos3,orient.scaled(Vector3.ONE*rng.randf_range(0.052,0.106)),Color.WHITE,Color(seed_value,rng.randf(),0,1))
			elif value<0.51:
				var size := 0.027+0.145*pow(rng.randf(),2.9)
				var axes := _floor_basis(up,yaw,Vector3(size,size*rng.randf_range(0.43,0.77),size))
				var tint := Color("#92877a").lerp(Color("#e7dac2"),rng.randf())
				_rocks.put(p,axes,tint)
				# Two satellite pebbles in the same triangle, with no new
				# random samples or changes to the school's spawn sequence.
				if tier<2 and size>0.083 and d2<25.0:
					for corner: Vector3 in [right,far]:
						var gap := p.distance_to(corner)
						if gap>size*1.6:
							var spot := p.move_toward(corner,size*1.43)
							var scale := size*(0.22+0.12*absf(sin(gap*7.0)))
							_rocks.put(spot,_floor_basis(up,yaw+gap,Vector3(scale,scale*0.59,scale)),tint.darkened(0.11))
			elif value<0.65 and up.y>0.62:
				var size := rng.randf_range(0.038,0.087)
				for k in range(4 if tier<2 else 2):
					var pose := _floor_basis(up,yaw+2.4*k,Vector3.ONE*size)
					_shells.put(p+pose.z*k*0.94,pose,Color.WHITE)
			if p.y< -0.52 and d2<66.0:
				var at := Vector3(p.x,rng.randf_range(p.y+0.14,-0.14),p.z)
				_motes.put(at,Basis.IDENTITY,Color.WHITE,Color(rng.randf(),rng.randf(),drift.x,drift.y))
				if tier<3 and p.y< -1.1 and rng.randf()<0.092:
					var ray := Color(-p.y/5.6,rng.randf(),rng.randf(),rng.randf())
					_rays.put(Vector3(p.x,-0.028,p.z),Basis.IDENTITY,Color.WHITE,ray)

	# Changing visible count can invalidate the culling volume. Publish
	# once per batch rather than after every transform in the buffer.
	for batch in groups:
		batch.mm.visible_instance_count = batch.count

func refresh(p: Vector3,tier: int,beam: Vector3=Vector3.ZERO) -> void:
	if _scene==null or not p.is_finite():
		hide()
		return
	var scene = _scene.get_ref()
	if not is_instance_valid(scene):
		hide()
		return
	if _last_light!=beam:
		_last_light = beam
		_weed_material.set_shader_parameter("sun_flecks",beam)
		_rock_material.set_shader_parameter("sun_flecks",beam)
	_weed_material.set_shader_parameter("watch_point",p)
	scene.banks.weed_material.set_shader_parameter("watch_point",p)
	var focus := Vector2(p.x,p.z)
	var level := clampi(tier,0,3)
	if level!=_tier or focus.distance_squared_to(_last)>2.25:
		_tier = level
		_last = focus
		_scatter(focus,level)
	if level<3:
		# Refract the sunlight into the water (index ~1.33). Shafts
		# weaken at dusk and in rain and vanish at night.
		var sun: DirectionalLight3D = scene.river_sun
		var horizontal := Vector2(sun.basis.z.x,sun.basis.z.z)*(-0.75)
		var slope := horizontal/sqrt(1.0-horizontal.length_squared())
		var c := sun.light_color
		var power: float = clampf(sun.light_energy,0.0,1.3)*(1.0-scene.weather.night)*(1.0-0.73*scene.weather._rain)
		_shaft_material.set_shader_parameter("shaft_slope",Vector3(slope.x,-1.0,slope.y))
		_shaft_material.set_shader_parameter("beam_color",Vector3(c.r,c.g,c.b)*power)
	show()
