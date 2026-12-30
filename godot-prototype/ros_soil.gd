extends RefCounted
# XZ textures slip neither with camera motion nor with bank relief updates.
const LAYERS := ["sand","mud","grass","loam"]
static func build(base: Color, use_vertex_color: bool, grain: Texture2D) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode cull_disabled;
uniform vec4 terrain_tint : source_color = vec4(1.0);
uniform bool use_vertex_color = false;
uniform bool use_shore_detail = false;
uniform vec4 angler_pose = vec4(0.0);
uniform bool cast_contact = false;
uniform sampler2D shore_detail : source_color, filter_linear, repeat_enable;
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform sampler2D sand : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D mud : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D loam : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D mud_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D loam_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D shade_tex : filter_linear,repeat_disable;
uniform bool relief = true;
varying vec3 terrain_world;
varying float scarp;
void vertex() {
	terrain_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	scarp = smoothstep(0.046,0.29,1.0-NORMAL.y);
}
void fragment() {
	vec2 p = terrain_world.xz;
	float broad = texture(grit,p*0.063).r;
	vec2 grain = texture(grit,p*0.73).rg;
	float detail_fade = 1.0 - smoothstep(23.0,63.0,length(VERTEX));
	vec3 base = use_vertex_color ? COLOR.rgb : terrain_tint.rgb;
	float wet = 1.0-smoothstep(-0.08,0.11,terrain_world.y);
	ALBEDO = base * (0.53+broad*0.51+grain.r*0.26);
	if (use_vertex_color && detail_fade>0.0) {
		// UV.x is metres inland, UV.y is wear from the footpath.
		float reach = UV.x + 0.73*(broad-0.5) + 0.42*(grain.r-0.5);
		float trail = smoothstep(0.12,0.76,UV.y+(grain.r-0.51)*0.51+(grain.g-0.5)*0.18);
		float wall = scarp*smoothstep(0.0,0.19,UV.x);
		float grass_zone = smoothstep(0.32,1.55,reach)*(1.0-wall);
		float fine = smoothstep(0.47,0.87,grain.r*0.52+broad*0.62+wet*0.11+wall*0.17);
		float litter = max(trail, smoothstep(0.47,0.78,1.0-broad+0.29*(grain.g-0.5))*0.76);
		vec4 mix4 = vec4((1.0-grass_zone)*vec2(1.0-fine,fine),grass_zone*vec2(1.0-litter,litter));
		vec2 s = p*0.32+0.034*(grain-0.5);
		// Sloped cut faces expose damp horizontal layers. Feed the
		// local elevation into the texture to avoid vertical smearing.
		vec2 m = vec2(p.x-p.y,p.x+p.y)*0.29;
		m.y += wall*terrain_world.y*0.76;
		vec2 g = p*0.27+0.044*(grain-0.5);
		vec2 l = vec2(p.x+p.y,p.y-p.x)*0.31;
		vec3 grains = texture(sand,s).rgb;
		vec3 tex = grains*mix4.x+texture(mud,m).rgb*mix4.y;
		// The two dry layers have exactly zero weight on the riverbed.
		if (grass_zone>0.0) {
			tex += texture(grass,g).rgb*mix4.z*vec3(0.87,1.09,0.84)+texture(loam,l).rgb*mix4.w;
		}
		// Packed soil gives way to scattered litter at the path edges.
		// Reuse the existing sand sample, including at the fishing spots.
		vec3 path = grains*vec3(0.98,0.79,0.59);
		tex = mix(tex,path,trail*(0.48+0.33*grain.r));
		float band = sin(terrain_world.y*38.0+3.5*grain.r+6.3*broad);
		tex *= mix(vec3(1.0),vec3(0.77,0.62,0.46)*(0.97+0.13*band),wall);
		float edge = 1.0-smoothstep(0.055,0.32,abs(UV.x+0.08*(grain.r-0.5)));
		tex *= 1.0-edge*(0.24+0.14*grain.g);
		ALBEDO = mix(ALBEDO,tex*(0.90+0.23*broad)+base*0.10,detail_fade*0.94);
		if (relief) {
			vec2 dn = (texture(sand_n,s).xy-0.5)*mix4.x;
			vec2 mn = texture(mud_n,m).xy-0.5;
			dn += vec2(mn.x-mn.y,mn.x+mn.y)*0.707*mix4.y;
			if (grass_zone>0.0) {
				vec2 ln = texture(loam_n,l).xy-0.5;
				dn += (texture(grass_n,g).xy-0.5)*mix4.z+vec2(ln.x+ln.y,ln.y-ln.x)*0.707*mix4.w;
			}
			NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(dn.x,0.0,-dn.y)*(1.32*detail_fade));
		}
	}
	if (use_vertex_color) {
		vec2 shade_uv = (p+vec2(80.0,55.0))/vec2(160.0,80.0);
		float shade = texture(shade_tex,shade_uv).r;
		ALBEDO *= mix(vec3(1.0), vec3(shade,shade,0.1+0.9*shade),detail_fade);
	}
	ALBEDO *= mix(vec3(1.0),vec3(0.64,0.72,0.70),wet);
	if (wet>0.0 && detail_fade>0.0) {
		float caustic = 1.0 - smoothstep(0.0,0.065,abs(texture(grit,p*0.43-TIME*0.042).r-grain.g));
		ALBEDO *= 1.0+caustic*wet*detail_fade*0.23;
	}
	if (use_shore_detail) {
		vec3 detail = texture(shore_detail, p * 0.65).rgb;
		ALBEDO *= mix(vec3(1.0), 0.65 + detail * 0.7, detail_fade * 0.8);
	}
	// Soft boot contacts follow the same curved ground even without a
	// shadow map. The horizontal axis turns with the angler.
	if (cast_contact) {
		vec2 delta = p-angler_pose.xy;
		vec2 along = angler_pose.zw;
		vec2 local = vec2(dot(delta,along),dot(delta,vec2(-along.y,along.x)));
		vec2 sole = vec2(abs(local.x)-0.14,local.y+0.068)*vec2(9.2,5.6);
		vec2 soft = local*vec2(1.9,2.5);
		ALBEDO *= 1.0 - 0.52*exp2(-dot(sole,sole)) - 0.25*exp2(-dot(soft,soft));
	}
	ROUGHNESS = mix(0.94,0.51,wet);
	SPECULAR = 0.12+0.18*wet;
	if (CAMERA_POSITION_WORLD.y < -0.01) {
		// Light lost on the way from surface to bed. Suspended sediment
		// between bed and the lens is applied independently by the camera.
		ALBEDO *= mix(vec3(0.95,1.02,0.98),vec3(0.48,0.79,0.77),smoothstep(0.2,4.0,-terrain_world.y));
		ROUGHNESS = 0.84;
		SPECULAR = 0.085;
	}
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("grit",grain)
	if use_vertex_color:
		for key in LAYERS:
			mat.set_shader_parameter(key,load("res://materials/"+key+".jpg"))
			mat.set_shader_parameter(key+"_n",load("res://materials/"+key+"_n.jpg"))
	mat.set_shader_parameter("terrain_tint", base)
	mat.set_shader_parameter("use_vertex_color", use_vertex_color)
	mat.set_shader_parameter("use_shore_detail", false)
	return mat

# Fixed contact shading beneath the tree canopy, including on devices
# without a shadow map. One 50 KiB mask shared by all terrain sections.
static func bake_shade(scene) -> void:
	var image := Image.create(320,160,false,Image.FORMAT_L8)
	image.fill(Color.WHITE)
	var stands: MultiMesh = scene.world.get_node("TreeAndShrubCrowns").multimesh
	for i in range(stands.instance_count):
		var pose := stands.get_instance_transform(i)
		var c := Vector2(pose.origin.x+80.0,pose.origin.z+55.0)*2.0
		var radius := clampf(pose.basis.x.length()*2.3,2.1,10.0)
		for y in range(maxi(0,floori(c.y-radius)),mini(160,ceili(c.y+radius))):
			for x in range(maxi(0,floori(c.x-radius)),mini(320,ceili(c.x+radius))):
				var fall := maxf(0.0,1.0-c.distance_squared_to(Vector2(x+0.5,y+0.5))/(radius*radius))
				var luma := minf(image.get_pixel(x,y).r,1.0-0.38*fall*fall)
				image.set_pixel(x,y,Color(luma,luma,luma))
	scene.shore_material.set_shader_parameter("shade_tex",ImageTexture.create_from_image(image))
