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
uniform sampler2D caustic_tex : filter_linear_mipmap,repeat_enable;
uniform vec4 fish_shadow = vec4(0.0);
uniform vec2 fish_axis = vec2(1.0,0.0);
uniform float rain_wet = 0.0;
uniform vec3 sun_beam = vec3(0.0,1.0,0.0);
uniform float sun_flux = 0.0;
varying vec3 terrain_world;
varying float scarp;
void vertex() {
	terrain_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	scarp = smoothstep(0.046,0.29,1.0-NORMAL.y);
}
void fragment() {
	vec2 p = terrain_world.xz;
	float broad = texture(grit,p*0.063).r;
	vec4 grit_sample = texture(grit,p*0.73);
	vec2 grain = grit_sample.rg;
	float detail_fade = 1.0 - smoothstep(23.0,63.0,length(VERTEX));
	vec3 base = use_vertex_color ? COLOR.rgb : terrain_tint.rgb;
	float elevation = terrain_world.y;
	float tide = elevation + 0.032*(grain.r-0.5) + 0.075*(broad-0.5);
	float wet = (1.0-smoothstep(-0.045,0.095,tide));
	float damp = max(wet,rain_wet*(0.65+0.35*grain.g));
	ALBEDO = base * (0.57+broad*0.51+grain.r*0.18);
	if (use_vertex_color && detail_fade>0.0) {
		// UV.x is metres inland, UV.y is wear from the footpath.
		float reach = UV.x + 0.73*(broad-0.5) + 0.42*(grain.r-0.5);
		float trail = smoothstep(0.12,0.76,UV.y+(grain.r-0.51)*0.51+(grain.g-0.5)*0.18);
		float wall = scarp*smoothstep(0.0,0.19,UV.x);
		float grass_zone = smoothstep(0.32,1.55,reach)*(1.0-wall);
		// Clay clings to damp hollows. Bright coarse grains remain on the
		// raised crests, including the sloping exposed shoreline.
		float hollow = smoothstep(0.12,0.68,1.0-grain.g+0.17*grain.r);
		float clay = (0.39+0.61*hollow)*smoothstep(0.08,0.83,wet+0.91*wall+0.4*rain_wet);
		float fine = smoothstep(0.48,0.87,grain.r*0.52+broad*0.62+clay*0.2);
		float litter = max(trail, smoothstep(0.47,0.78,1.0-broad+0.29*(grain.g-0.5))*0.76);
		vec4 mix4 = vec4((1.0-grass_zone)*vec2(1.0-fine,fine),grass_zone*vec2(1.0-litter,litter));
		vec2 s = p*0.32+0.014*(grain-0.5);
		// Sloped cut faces expose damp horizontal layers. Feed the
		// local elevation into the texture to avoid vertical smearing.
		vec2 m = vec2(p.x-p.y,p.x+p.y)*0.29;
		m.y += wall*terrain_world.y*0.76;
		vec2 g = p*0.30+0.009*(grain-0.5);
		vec2 l = vec2(p.x+p.y,p.y-p.x)*0.31;
		vec3 grains = texture(sand,s).rgb;
		vec3 tex = grains*mix4.x;
		if (grass_zone<1.0) {
			vec3 earth = texture(mud,m).rgb;
			earth *= mix(vec3(1.0),vec3(1.13,0.86,0.69),clay);
			tex += earth*mix4.y;
		}
		// The two dry layers have exactly zero weight on the riverbed.
		if (grass_zone>0.0) {
			vec3 turf = texture(grass,g).rgb;
			// Dark roots, dry straw and walked earth share the same coverage.
			vec3 meadow = mix(vec3(0.53,0.69,0.61),vec3(0.87,0.86,0.64),smoothstep(0.31,0.68,broad));
			tex += turf*mix4.z*meadow + texture(loam,l).rgb*mix4.w*0.86;
		}
		// Packed soil gives way to scattered litter at the path edges.
		// Reuse the existing sand sample, including at the fishing spots.
		vec3 path = grains*vec3(0.84,0.76,0.64);
		tex = mix(tex,path,trail*(0.48+0.33*grain.r));
		if (wall>0.0) {
			float band = sin(terrain_world.y*38.0+3.5*grain.r+6.3*broad);
			tex *= mix(vec3(1.0),vec3(0.77,0.62,0.46)*(0.97+0.13*band),wall);
		}
		// Litter settles in pockets at the edges of the path. The mask
		// rides the existing grit lookup and remains fixed in world space.
		float cover = smoothstep(0.18,0.84,reach)*(1.0-0.82*trail)*(1.0-wall);
		float drift = smoothstep(0.22,0.61,0.62*broad+0.36*grain.g);
		vec3 dry_leaf = mix(vec3(0.20,0.13,0.045),vec3(0.67,0.46,0.15),grit_sample.a);
		tex = mix(tex,dry_leaf,grit_sample.b*cover*drift*(1.0-0.46*wet));
		float edge = 1.0-smoothstep(0.055,0.32,abs(UV.x+0.08*(grain.r-0.5)));
		tex *= 1.0-edge*(0.24+0.14*grain.g);
		ALBEDO = mix(ALBEDO,tex*(0.775+0.30*broad)+base*0.058,detail_fade*0.94);
		if (relief) {
			vec2 dn = vec2(0.0);
			if (grass_zone<1.0) {
				dn = (texture(sand_n,s).xy-0.5)*mix4.x;
				vec2 mn = texture(mud_n,m).xy-0.5;
				dn += vec2(mn.x-mn.y,mn.x+mn.y)*0.707*mix4.y;
			}
			if (grass_zone>0.0) {
				vec2 ln = texture(loam_n,l).xy-0.5;
				dn += (texture(grass_n,g).xy-0.5)*mix4.z+vec2(ln.x+ln.y,ln.y-ln.x)*0.707*mix4.w;
			}
			// Let the grassy bank read as a soft mat instead of hard ridges.
			float relief_gain = mix(0.97,0.51,grass_zone);
			NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(dn.x,0.0,-dn.y)*(relief_gain*detail_fade));
		}
	}
	if (use_vertex_color) {
		vec2 shade_uv = (p+vec2(80.0,55.0))/vec2(160.0,80.0);
		float shade = texture(shade_tex,shade_uv).r;
		// Ground contact survives an overcast sky, projected shade softens
		// in rain. Varying its edge uses the existing ground noise.
		float canopy = (1.0-shade)*(0.73+0.27*sun_flux)*(0.83+0.31*broad);
		ALBEDO *= vec3(1.0)-vec3(1.0,0.94,0.78)*canopy*detail_fade;
	}
	ALBEDO *= mix(vec3(1.0),vec3(0.62,0.71,0.68),damp);
	// Dark saturated band above the waterline. The glancing highlight
	// tracks the local slope and breaks up where the sediment dries.
	float film = (1.0-smoothstep(0.0,0.065,abs(tide-0.017)))*(0.35+0.65*grain.g);
	ALBEDO *= 1.0-0.19*film;
	if (elevation<0.0 && detail_fade>0.0 && relief) {
		// Refraction bends sunlight towards the vertical. The two wave
		// trains share their coordinates with the shoal and bottom cover.
		float depth_m = -elevation;
		float beam = sun_flux*(1.0-smoothstep(0.35,3.65,depth_m));
		if (beam>0.008) {
			vec2 q = p + sun_beam.xz*(depth_m*0.78);
			float a = texture(caustic_tex,q*0.34+vec2(-0.045,0.014)*TIME).r;
			float b = texture(caustic_tex,vec2(q.x+q.y,q.y-q.x)*0.224-vec2(0.012,0.026)*TIME).r;
			ALBEDO *= 1.0+(0.65*a*b+0.097*(a+b)-0.09)*beam*detail_fade*smoothstep(0.0,0.22,depth_m);
		}
		if (fish_shadow.w>0.0 && fish_shadow.z<1.6) {
			float gap = max(fish_shadow.z,0.0);
			vec2 d = p-fish_shadow.xy+sun_beam.xz*gap*0.53;
			vec2 body = vec2(dot(d,fish_axis),dot(d,vec2(-fish_axis.y,fish_axis.x)));
			body /= fish_shadow.w*vec2(0.52,0.16)+vec2(0.027+gap*0.21);
			float contact = max(0.0,1.0-dot(body,body)*0.61);
			ALBEDO *= 1.0-contact*contact*(0.24+0.45*sun_flux)*(1.0-smoothstep(0.0,1.6,gap));
		}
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
	ROUGHNESS = mix(0.94,0.49,damp)-0.21*film;
	SPECULAR = 0.12+0.17*damp+0.14*film;
	if (CAMERA_POSITION_WORLD.y < -0.01) {
		// Light lost on the way from surface to bed. Suspended sediment
		// between bed and the lens is applied independently by the camera.
		ALBEDO *= mix(vec3(0.95,1.02,0.98),vec3(0.48,0.79,0.77),smoothstep(0.2,4.0,-terrain_world.y));
		// Silty hollows and sand fans. Reuse the existing grit channels
		// and measured bed slope. This branch is only seen by the diver.
		float sandbar = smoothstep(0.38,0.68,broad*0.63+grain.g*0.37+0.13*scarp);
		vec3 pigment = mix(vec3(0.69,0.82,0.72),vec3(1.21,1.10,0.94),sandbar);
		ALBEDO *= pigment*(0.91+0.18*grain.r);
		ROUGHNESS = 0.84;
		SPECULAR = 0.085;
	}
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("grit",grain)
	if use_vertex_color:
		mat.set_shader_parameter("caustic_tex",caustic_field())
		for key in LAYERS:
			mat.set_shader_parameter(key,load("res://materials/"+key+".jpg"))
			mat.set_shader_parameter(key+"_n",load("res://materials/"+key+"_n.jpg"))
	mat.set_shader_parameter("terrain_tint", base)
	mat.set_shader_parameter("use_vertex_color", use_vertex_color)
	mat.set_shader_parameter("use_shore_detail", false)
	return mat

# One 128 x 128 mipped field for all sunlit underwater materials.
# The difference between the two nearest sites is zero on each fold.
static func caustic_field() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.seed = 7065
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	noise.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	noise.frequency = 0.073
	var field := noise.get_seamless_image(128,128,false,false,0.18)
	var bytes := field.get_data()
	var curve := PackedByteArray()
	for i in range(256):
		var t := float(i)/255.0
		curve.append(roundi(255.0*(1.0-smoothstep(0.0,0.34,t))))
	for i in range(bytes.size()):
		bytes[i] = curve[bytes[i]]
	var image := Image.create_from_data(128,128,false,Image.FORMAT_R8,bytes)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

# Add leaf coverage and a ribbed warm/cool pattern to the existing grain
# before its mips are built. Two spare channels avoid a thirteenth sampler.
static func add_litter(image: Image) -> void:
	image.convert(Image.FORMAT_RGBA8)
	var bytes := image.get_data()
	var w := image.get_width()
	var h := image.get_height()
	var rng := RandomNumberGenerator.new()
	rng.seed = 312089
	for i in range(11):
		var centre := Vector2(rng.randf()*w,rng.randf()*h)
		var axis := Vector2.from_angle(rng.randf()*TAU)
		var side := axis.orthogonal()
		var radius := rng.randi_range(4,9)
		var tint := rng.randf_range(0.16,0.68)
		var aspect := rng.randf_range(0.21,0.49)
		for y in range(-radius-2,radius+1):
			var u := float(y)/radius
			var width := floori(radius*aspect*maxf(0.0,1.0-pow(absf(u),1.45)))
			for x in range(-width,width+1):
				var p := Vector2i(centre+axis*y+side*(x+1.25*u*u))
				var at := 4*(posmod(p.y,h)*w+posmod(p.x,w))
				bytes[at+2] = 232 if absf(u)<1.0 else 141
				var tone := tint+(0.28 if x==0 else 0.096 if x>0 else -0.11)
				bytes[at+3] = roundi(255.0*tone)
	image.set_data(w,h,false,Image.FORMAT_RGBA8,bytes)

# Fixed contact shading beneath the tree canopy, including on devices
# without a shadow map. One 50 KiB mask shared by all terrain sections.
static func bake_shade(scene, stands: Array[Transform3D]) -> void:
	var image := Image.create(320,160,false,Image.FORMAT_L8)
	image.fill(Color.WHITE)
	# Use the generator poses directly, even on renderers with no readback.
	for pose: Transform3D in stands:
		var c := Vector2(pose.origin.x+80.0,pose.origin.z+55.0)*2.0
		var radius := clampf(pose.basis.x.length()*2.3,2.1,10.0)
		for y in range(maxi(0,floori(c.y-radius)),mini(160,ceili(c.y+radius))):
			for x in range(maxi(0,floori(c.x-radius)),mini(320,ceili(c.x+radius))):
				var fall := maxf(0.0,1.0-c.distance_squared_to(Vector2(x+0.5,y+0.5))/(radius*radius))
				var luma := minf(image.get_pixel(x,y).r,1.0-0.38*fall*fall)
				image.set_pixel(x,y,Color(luma,luma,luma))
	scene.shore_material.set_shader_parameter("shade_tex",ImageTexture.create_from_image(image))
