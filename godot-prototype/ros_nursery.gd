extends RefCounted
# Juveniles are nursery detail. Only adult population records can take bait.
# Attach schools to stable patches in the riverbed, not to the moving camera.
const FRY := """shader_type spatial;
render_mode cull_disabled;
void vertex(){
	float t = TIME * 1.32 + INSTANCE_CUSTOM.x*6.28318;
	float burst = smoothstep(0.47,0.98,sin(t*0.72));
	float swim = sin(t*6.6+VERTEX.x*4.8);
	VERTEX.z += max(0.0,VERTEX.x+0.23)*swim*(0.10+0.12*burst);
	VERTEX.x -= 1.85*sin(0.89*t)+0.84*burst;
	VERTEX.y += 0.31*sin(t*1.4+INSTANCE_CUSTOM.y);
	VERTEX.z += sin(t*0.75+INSTANCE_CUSTOM.y)*0.58;
}
void fragment(){
	ALBEDO = COLOR.rgb;
	METALLIC = 0.37;
	ROUGHNESS = 0.30;
}
"""
const GAS := """shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, depth_draw_never;
varying float visible_amount;
void vertex(){
	vec3 p=MODEL_MATRIX[3].xyz;
	float a=fract(TIME*(0.18+INSTANCE_CUSTOM.y*0.13)+INSTANCE_CUSTOM.x);
	float travel=max(-p.y-0.012,0.0);
	float spin=a*12.0+INSTANCE_CUSTOM.x*6.283;
	// Bubbles grow slightly towards the surface. Larger ones flatten
	// and wobble on the way up, small ones remain almost spherical.
	float pulse=sin(spin*2.7);
	float wobble=INSTANCE_CUSTOM.y*(0.115+0.06*pulse);
	VERTEX.xy *= vec2(1.0+wobble,1.0-wobble);
	vec2 flow=INSTANCE_CUSTOM.zw*2.0-1.0;
	vec3 lift=vec3(flow.x*travel*a + 0.019*cos(spin),travel*a,flow.y*travel*a+0.022*sin(spin));
	visible_amount=smoothstep(0.0,0.12,a)*(1.0-smoothstep(0.9,1.0,a));
	float size=(0.005+0.014*INSTANCE_CUSTOM.y)*(0.86+0.14*a);
	visible_amount *= smoothstep(0.11,0.55,distance(CAMERA_POSITION_WORLD,p+lift));
	VERTEX=lift+(INV_VIEW_MATRIX[0].xyz*VERTEX.x+INV_VIEW_MATRIX[1].xyz*VERTEX.y)*size;
}
void fragment(){
	vec2 d=UV*2.0-1.0;
	float r=length(d);
	float rim=smoothstep(0.57,0.90,r)*(1.0-smoothstep(0.89,1.0,r));
	float glint=1.0-smoothstep(0.04,0.31,length(d+vec2(0.28,0.49)));
	float arc = (1.0-smoothstep(0.05,0.19,abs(r-0.65)))*smoothstep(0.12,0.61,d.y);
	ALBEDO=mix(vec3(0.12,0.27,0.23),vec3(0.78,0.93,0.89),smoothstep(-0.1,0.65,-d.y))+glint*0.41+arc*0.63;
	ALPHA=(0.06*(1.0-step(0.9,r))+0.54*rim+glint*0.91+arc*0.46)*visible_amount;
}
"""
const WOOD := """shader_type spatial;
render_mode cull_disabled;
uniform sampler2D bark : source_color,filter_linear_mipmap,repeat_enable;
void fragment(){
	vec3 grain=texture(bark,UV*vec2(1.4,2.3)).rgb;
	ALBEDO=(grain*0.93+vec3(0.09,0.10,0.06))*COLOR.rgb;
	ROUGHNESS=0.85;
}
"""

static func _trunk(tool: SurfaceTool, start: Vector3, end: Vector3, a: float, b: float, first: int) -> void:
	var axis := (end-start).normalized()
	var side := axis.cross(Vector3.UP).normalized()
	var up := side.cross(axis)
	for j in range(2):
		for i in range(8):
			var theta := TAU*i/7.0
			var normal := side*cos(theta)+up*sin(theta)
			tool.set_normal(normal)
			tool.set_uv(Vector2(i/7.0,j))
			tool.set_color(Color("#735841").lerp(Color("#75894b"),smoothstep(-0.15,0.7,normal.y)*0.69))
			tool.add_vertex((start if j==0 else end)+normal*(a if j==0 else b))
			if j==1 and i>0:
				for k in [0,8,1,1,8,9]:
					tool.add_index(first+i-1+k)

static func snag() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# A half-buried limb with distributed forks, small broken twigs and
	# a taper towards the downstream tip. Reuse a single mesh for all logs.
	var nodes := [Vector3(-0.59,-0.065,0),Vector3(-0.26,0.066,-0.08),Vector3(0.23,0.119,0.05),Vector3(0.65,0.036,0.17)]
	for i in range(3):
		_trunk(tool,nodes[i],nodes[i+1],0.086-0.023*i,0.064-0.024*i,16*i)
	var points := [0.63,1.08,1.44,1.82,2.25]
	for j in range(points.size()):
		var at: float = points[j]
		var start: Vector3 = nodes[int(at)].lerp(nodes[int(at)+1],fmod(at,1.0))
		var sign_z := -1.0 if j%2==0 else 1.0
		var reach := 1.0-0.09*j
		var elbow := start+Vector3(0.12,0.032+0.061*cos(j*1.72),sign_z*0.18)*reach
		var tip := elbow+Vector3(0.21,0.095*sin(1.62*j),sign_z*0.11)*reach
		_trunk(tool,start,elbow,0.031*reach,0.017*reach,48+32*j)
		_trunk(tool,elbow,tip,0.018*reach,0.003*reach,64+32*j)
		if j<4:
			var twig := elbow+Vector3(0.03,0.064+0.042*sin(j),sign_z*0.16)*reach
			_trunk(tool,elbow,twig,0.012*reach,0.002,208+16*j)
	return tool.commit()

static func minnow() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(6):
		var h: float = [0.022,0.083,0.091,0.052,0.014,0.079][j]
		var x: float = [-0.48,-0.36,-0.20,0.085,0.29,0.47][j]
		for i in range(8):
			var a := TAU*i/8
			var normal := Vector3(-0.24 if j==0 else 0.0,cos(a),sin(a)).normalized()
			var c := Color("#d7d9ac").lerp(Color("#3c6755"),smoothstep(-0.24,0.82,normal.y))
			if j==1 and i in [2,6]:
				c = Color("#15221e")
			if j==5:
				c = Color("#b78a53")
			tool.set_color(c)
			tool.set_normal(normal)
			tool.add_vertex(Vector3(x,h*cos(a),h*0.55*sin(a)))
			if j>0:
				var start := (j-1)*8
				for k in [i,(i+1)%8,i+8,i+8,(i+1)%8,8+(i+1)%8]:
					tool.add_index(start+k)
	return tool.commit()
