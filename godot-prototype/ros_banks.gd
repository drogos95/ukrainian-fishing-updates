extends RefCounted
# Fine detail follows the analytic riverbanks, independently of the legacy
# photo mask and the fishing simulation. All placements are made once.
const SEED := 480219
const WATER_LAYER := 1
const RIPARIAN := """shader_type spatial;
render_mode cull_disabled,world_vertex_coords;
uniform vec3 watch_point;
void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float height = max(VERTEX.y-root.y,0.0);
	// The blades are pinned at their submerged bases. A slow push
	// downstream gives way to a faster breeze above the water.
	float ripple = sin(dot(root.xz,vec2(1.2,-0.7))-TIME*1.5);
	float gust = sin(root.x*0.91-TIME*2.9);
	VERTEX.x += height*height*mix(0.24+0.17*ripple,0.13*gust,smoothstep(-0.12,0.19,VERTEX.y));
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
}
void fragment() {
	ALBEDO = COLOR.rgb;
	SPECULAR = 0.21;
	ROUGHNESS = 0.84;
}
"""

class Group:
	var poses: Array[Transform3D] = []
	var tints: Array[Color] = []

	func add(p: Vector3, size: Vector3, yaw: float, tint: Color) -> void:
		poses.append(Transform3D(Basis(Vector3.UP,yaw)*Basis.from_scale(size),p))
		tints.append(tint)

	func segment(a: Vector3, b: Vector3, width: float, tint: Color) -> void:
		var span := b-a
		var length := span.length()
		if length<0.005:
			return
		var axis := span/length
		var side := axis.cross(Vector3.UP if absf(axis.y)<0.96 else Vector3.RIGHT).normalized()
		# Small overlap hides the end rings where two root segments meet.
		var basis := Basis(side*width,axis*(length+width*0.43),side.cross(axis)*width)
		poses.append(Transform3D(basis,(a+b)*0.5))
		tints.append(tint)

var _nodes: Array[MultiMeshInstance3D] = []
var weed_material: ShaderMaterial
var cover := PackedVector2Array()
var _thin: Array[MultiMesh] = []

func setup(scene) -> void:
	for node in _nodes:
		if is_instance_valid(node):
			node.free()
	_nodes.clear()
	_thin.clear()
	cover.clear()
	var dry := Group.new()
	var submerged := Group.new()
	var pads := Group.new()
	var blooms := Group.new()
	var weeds := Group.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	_timber(scene.terrain,rng,dry,submerged)
	_beds(scene.terrain,rng,pads,blooms,weeds)
	var wood := CylinderMesh.new()
	wood.radial_segments = 6
	wood.rings = 0
	wood.height = 1.0
	wood.top_radius = 0.35
	wood.bottom_radius = 0.5
	var bark: Material = scene.world.get_node("TreeTrunks").material_override
	_publish(scene.world,"RosExposedRoots",dry,wood,bark,scene.MIRROR_LAYER)
	_publish(scene.world,"RosDriftwood",submerged,wood,bark,WATER_LAYER)
	var wax: StandardMaterial3D = scene.material_for(Color.WHITE,true)
	wax.roughness = 0.47
	_publish(scene.world,"RosWaterLilies",pads,_lily(false),wax,WATER_LAYER,true)
	_publish(scene.world,"RosFloweringLilies",blooms,_lily(true),wax,WATER_LAYER,true)
	var flexible := ShaderMaterial.new()
	flexible.shader = Shader.new()
	flexible.shader.code = RIPARIAN
	weed_material = flexible
	_publish(scene.world,"RosPondweed",weeds,_blades(),flexible,WATER_LAYER,true)
	set_tier(scene.render_budget.tier)

func _publish(world: Node3D, label: String, group: Group, mesh: Mesh, material: Material, layer: int, thin := false) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	batch.instance_count = group.poses.size()
	for i in range(batch.instance_count):
		batch.set_instance_transform(i,group.poses[i])
		batch.set_instance_color(i,group.tints[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	node.name = label
	node.layers = layer
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 0.25
	world.add_child(node)
	_nodes.append(node)
	if thin:
		_thin.append(batch)

func set_tier(tier: int) -> void:
	# Keep the contours and the jointed wood intact. The clusters are
	# interleaved along the river so reduced counts still cover both ends.
	var density: float = [1.0,0.82,0.57,0.35][clampi(tier,0,3)]
	for batch in _thin:
		batch.visible_instance_count = ceili(batch.instance_count*density)

# Positive offset is inland for both sides. Negative means in the water.
static func _ground(terrain, x: float, d: float, far: bool) -> Vector3:
	var z: float = terrain.far_z(x)-d if far else terrain.near_z(x)+d
	return Vector3(x,terrain.height_at(Vector2(x,z)),z)

static func _reserved(x: float, far: bool) -> bool:
	if far:
		return x>3.8 and x<11.9
	return absf(x)<1.08 or absf(x+6.1)<1.1 or absf(x-19.1)<1.15

func _timber(terrain, rng: RandomNumberGenerator, dry: Group, wet: Group) -> void:
	# Natural root fans at the foot of the willows and eroded banks.
	# The central fishing approaches remain clear, even at water level.
	for far: bool in [true,false]:
		var stands := [-60.5,-35.2,-14.3,-8.2,-0.8,15.2,23.5,48.4] if far else [-46.0,-34.9,-21.3,-9.7,3.4,14.1,28.7,40.4]
		for x: float in stands:
			var centre := _ground(terrain,x,1.26,far)
			var tint := Color("#68503a").darkened(rng.randf_range(0.0,0.20))
			for arm in range(4):
				var dx := (arm-1.5)*rng.randf_range(0.35,0.89)
				var start := centre-Vector3.UP*0.06
				var radius := rng.randf_range(0.071,0.146)
				for k in range(1,6):
					var t := k*0.2
					var p := _ground(terrain,x+dx*t+0.11*sin(8.0*t+arm),1.26-1.49*t,far)
					p.y += radius*(0.24+0.68*sin(PI*t))-0.047*t
					var wood := wet if p.y<=0.0 or start.y<=0.0 else dry
					wood.segment(start,p,radius*(1.0-0.7*t),tint)
					if k==3:
						var tip := _ground(terrain,p.x+signf(dx)*0.36,0.19,far)
						dry.segment(p,tip,radius*0.29,tint)
					start = p
		# Fallen trunks aligned with the current, partially buried in silt.
		var logs := [-51.9,-25.4,-10.7,1.4,19.3,32.6,55.4] if far else [-39.6,-25.2,-14.1,6.8,25.5,36.1,49.5]
		for x: float in logs:
			var width := rng.randf_range(0.12,0.26)
			var length := rng.randf_range(1.53,3.16)
			var tint := Color("#695442").darkened(rng.randf()*0.24)
			var start := _ground(terrain,x-0.5*length,0.27,far)
			start.y += width*0.26
			for k in range(1,4):
				var p := _ground(terrain,x+length*(k/3.0-0.5),0.27-0.42*k,far)
				p.y += width*(0.24+0.19*k)
				wet.segment(start,p,width,tint)
				if k<3:
					var twig := start.lerp(p,0.62)
					var end := twig+Vector3(0.29,rng.randf_range(0.11,0.31),0.31*cos(k+x))
					wet.segment(twig,end,width*0.38,tint.lightened(0.09))
				width *= 0.83
				start = p

func _beds(terrain, rng: RandomNumberGenerator, pads: Group, blooms: Group, weeds: Group) -> void:
	# Pads group in sheltered margins. Deeper ribbons of aquatic grass
	# are rooted on the bed and stay below the surface.
	for i in range(48):
		var far := i%2==1
		var x := -69.0+((i*17)%48)*2.92+rng.randf_range(-0.7,0.7)
		if i==0:
			x = -1.75
		if _reserved(x,far):
			continue
		var offset := rng.randf_range(0.73,1.56)
		if i==0:
			offset = 1.61
		for k in range(9):
			var a := k*2.4
			var px := x+cos(a)*0.38*sqrt(k)
			var d := offset+sin(a)*0.17*sqrt(k)
			if _reserved(px,far):
				continue
			var p := _ground(terrain,px,-d,far)
			if p.y> -0.047:
				continue
			if i%3!=1:
				var bloom := k==0 and (i==0 or rng.randf()<0.34)
				var patch := blooms if bloom else pads
				var r := rng.randf_range(0.085,0.166)
				var hue := Color.WHITE if bloom else Color("#96aa77").lerp(Color.WHITE,rng.randf())
				var surface := Vector3(p.x,rng.randf_range(0.009,0.016),p.z)
				patch.add(surface,Vector3.ONE*r,rng.randf_range(0,TAU),hue)
			# Downstream-leaning submerged leaves, plus shorter stands of
			# emergent reeds which poke out in the shallows.
			for n in range(2):
				var inset := rng.randf_range(1.35,3.45) if n==0 else rng.randf_range(0.14,0.43)
				var base := _ground(terrain,px+rng.randf_range(-0.08,0.08),-inset,far)
				if n==0 and -base.y>0.7 and not far:
					cover.append(Vector2(base.x,base.z))
				var h := minf(-base.y*rng.randf_range(0.56,0.93),0.65) if n==0 else rng.randf_range(0.28,0.74)
				var color := Color("#577446") if n==0 else Color("#8a9a4a")
				var size := Vector3(0.14,h,0.14)
				weeds.add(base-Vector3.UP*0.024,size,a,color.darkened(rng.randf()*0.27))

# Leaf sectors stop short of a full circle, leaving the characteristic
# cleft. Raised green rims and two whorls of petals catch grazing light.
static func _lily(flower: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	st.set_color(Color("#788e42"))
	st.add_vertex(Vector3.ZERO)
	for i in range(17):
		var angle := 0.19+i*(TAU-0.38)/16.0
		var radial := Vector3(cos(angle),0,sin(angle))
		var height := 0.027+0.018*cos(i*2.1)
		st.set_normal((Vector3.UP-0.11*radial).normalized())
		st.set_color(Color("#3c6a3a") if i%2==0 else Color("#4f783d"))
		st.add_vertex(radial*(0.96+0.053*sin(i*1.86))+Vector3.UP*height)
		if i>0:
			st.add_index(0)
			st.add_index(i)
			st.add_index(i+1)
	if flower:
		for j in range(2):
			for i in range(8):
				var a := TAU*i/8.0+0.4*j
				var out := Vector3(cos(a),0,sin(a))
				var foot := Vector3.UP*0.075
				var centre := foot+out*(0.23-0.09*j)+Vector3.UP*(0.13+0.06*j)
				var side := out.cross(Vector3.UP)*0.116
				var tip := foot+out*(0.44-0.22*j)+Vector3.UP*(0.32+0.10*j)
				st.set_normal((Vector3.UP-out*0.4).normalized())
				st.set_color(Color("#e7ac2e"))
				st.add_vertex(foot)
				st.set_color(Color("#fcf4d7"))
				st.add_vertex(centre+side)
				st.add_vertex(centre-side)
				st.set_color(Color.WHITE)
				st.add_vertex(tip)
				var first := 18+4*(i+8*j)
				for index in [0,2,1,1,2,3]:
					st.add_index(first+index)
	return st.commit()

static func _blades() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(5):
		var a := i*2.4
		var direction := Vector3(cos(a),0,sin(a))
		var side := direction.cross(Vector3.UP)
		var foot := direction*0.23
		var bend := direction*(0.31+0.13*sin(i))+Vector3.UP*(0.33+0.05*i)
		var tip := direction*(0.71+0.22*cos(i))+Vector3.UP*(0.52+0.114*i)
		st.set_normal((direction+Vector3.UP*0.62).normalized())
		st.set_color(Color("#686639"))
		st.add_vertex(foot-side*0.05)
		st.add_vertex(foot+side*0.05)
		st.set_color(Color("#dfeb93"))
		st.add_vertex(bend-side*0.08)
		st.add_vertex(bend+side*0.08)
		st.set_color(Color.WHITE)
		st.add_vertex(tip)
		for index in [0,1,2,2,1,3,2,3,4]:
			st.add_index(5*i+index)
	return st.commit()
