extends RefCounted
# A single blended surface above the opaque riverbed. UV.x is local depth
# in metres. Both cameras and all gameplay keep the same y=0 plane.
const WATER_SHADER := """shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
uniform vec2 flow_direction = vec2(1.0, 0.0);
uniform float flow_speed = 0.65;
uniform float wind : hint_range(0.0, 1.0) = 0.35;
uniform float rain : hint_range(0.0, 1.0) = 0.0;
uniform float daylight : hint_range(0.0, 1.0) = 1.0;
uniform vec3 sun_dir = vec3(-0.5, 0.53, 0.69);
uniform vec4 deep_color : source_color = vec4(0.19, 0.34, 0.36, 1.0);
uniform vec4 sky_tint : source_color = vec4(0.56, 0.68, 0.72, 1.0);
uniform sampler2D slopes_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D mirror_tex : source_color, filter_linear, repeat_disable;
uniform bool reflections_enabled = false;
uniform mat4 reflected_view;
varying vec4 mirror_projection;
varying float gust;
uniform float clarity = 0.78;
#ifdef ROS_REFRACTION
uniform sampler2D river_buffer : hint_screen_texture, repeat_disable, filter_linear;
#endif
uniform vec4 impacts[%d];
varying vec2 water_xz;

void vertex() {
	vec4 world = MODEL_MATRIX * vec4(VERTEX,1.0);
	water_xz = world.xz;
	// Register the last mirror exposure with the current camera, including
	// frames where adaptive updates have skipped a reflection draw.
	mirror_projection = PROJECTION_MATRIX * reflected_view * world;
	gust = 1.0+0.22*sin(0.65*TIME)+0.27*sin(1.31*TIME-0.064*world.x+0.032*world.z);
}

// A stretched patch of capillary waves and a shorter, crossing wave train.
// Mip filtering removes unresolved high frequencies on the far bank.
vec2 surface_slope(vec2 p, vec2 d) {
	vec2 across = vec2(-d.y,d.x);
	vec2 q = vec2(dot(p,d),dot(p,across));
	float drift = TIME * flow_speed;
	vec2 broad = texture(slopes_tex, q * vec2(0.16,0.077)
		- fract(vec2(drift * 0.16, TIME * 0.006))).rg * 2.0 - 1.0;
#ifdef ROS_REFRACTION
	vec2 fine = texture(slopes_tex, vec2(0.78*q.x+0.63*q.y,0.78*q.y-0.63*q.x) * vec2(0.49,0.28)
		- fract(vec2(drift * 0.28, -drift * 0.12))).rg * 2.0 - 1.0;
	vec2 wave = broad * vec2(0.64,0.31) + vec2(0.78*fine.x-0.36*fine.y,0.63*fine.x+0.45*fine.y)*0.52;
	wave.x += 0.024 * cos(q.x*4.1 - drift*4.1 + sin(q.y*1.3 + TIME*0.38));
#else
	vec2 wave = broad*vec2(0.79,0.39);
#endif
	return (d*wave.x + across*wave.y) * (0.34 + wind*gust*1.29 + rain*0.22);
}

// One compact expanding ring per staggered cell. The changing centre stays
// far enough from its cell edges that the wave fades before it reaches them.
vec3 raindrop(vec2 cell) {
	vec2 id = floor(cell);
	float t = TIME * 1.86 + fract(dot(id,vec2(0.75488,0.56984)));
	vec3 h = fract(vec3(id,floor(t)) * vec3(0.1031,0.11369,0.13787));
	h += dot(h,h.yzx+33.33);
	h = fract((h.xxy+h.yzz)*h.zyx);
	vec2 off = fract(cell) - (0.34 + 0.32*h.xy);
	float r = sqrt(max(dot(off,off),0.0001));
	float age = fract(t);
	float x = (r - 0.035 - 0.24*age)*18.0;
	float crest = max(0.0,1.0 - x*x);
	float weight = (1.0-age) * smoothstep(h.z-0.12,h.z+0.12,rain);
	return vec3((off/r) * (x*crest*0.53),crest*0.19)*weight;
}

#ifdef ROS_REFRACTION
// A lee pocket behind a bank projection. Coordinates are longitudinal
// station and normalised cross-section, so no patch can drift over land.
// Opposite margins circulate in opposite senses. The envelope goes to
// zero before a new cell starts, avoiding seams in foam and normals.
vec2 backwater(vec2 st,float edge,float depth_m) {
	float bank = st.y<12.5 ? 1.0 : -1.0;
	float x = st.x+bank*2.3;
	float cell = floor(x*0.125);
	vec2 seed = fract(vec2(cell*0.61803,cell*0.41421)+bank*vec2(0.31,0.65));
	float radius = 0.65+0.64*seed.x;
	vec2 centre = vec2(3.5+seed.y,1.24+0.87*seed.x);
	vec2 offset = vec2(x-cell*8.0,edge)-centre;
	vec2 q = offset*vec2(0.71,1.0)/radius;
	float r2 = dot(q,q);
	float wake = (1.0-smoothstep(0.04,1.0,r2))*smoothstep(0.08,0.54,depth_m);
	// Sum an advected swirl with the ordinary flow. The oscillating
	// cross-current gives the eddy a small moving core.
	vec2 tangent = vec2(-q.y,q.x*bank);
	float phase = TIME*flow_speed*(0.71+seed.y*0.51);
	return (tangent*0.93+vec2(0.12*sin(phase),0.085*cos(phase)))*wake;
}
#endif
void fragment() {
	vec2 p = water_xz;
	vec2 d = flow_direction * inversesqrt(max(dot(flow_direction,flow_direction),0.0001));
	// UV.y follows each bend. Using world Z here makes foam slide
	// through the banks whenever the channel turns.
	vec2 channel = vec2(p.x,UV.y);
	float edge = min(UV.y,25.0-UV.y);
	float core = clamp(0.16*UV.y*(1.0-UV.y/25.0),0.0,1.0);
	float depth_m = max(UV.x,0.0);
	vec2 curl = vec2(0.0);
#ifdef ROS_REFRACTION
	if(edge<3.5 && CAMERA_POSITION_WORLD.y>0.0){
		curl = backwater(channel,edge,depth_m);
		channel += curl;
	}
#endif
	vec2 slope = surface_slope(channel,d);
	slope += curl*0.061;
	slope *= 0.89+0.13*gust;
	vec2 froth = texture(slopes_tex,channel*vec2(0.32,1.18)-vec2(fract(TIME*flow_speed*0.092),0.0)).rg;
#ifdef ROS_REFRACTION
	float eddy = texture(slopes_tex,channel*vec2(0.101,0.50)-vec2(fract(TIME*flow_speed*0.035),0.0)).r;
#else
	float eddy = froth.g;
#endif
	float foam = smoothstep(0.585,0.704,froth.r*0.61+froth.g*0.39+0.22*(eddy-0.5));
	foam *= smoothstep(0.025,0.21,edge)*(1.0-smoothstep(0.12,1.25,depth_m)+0.12*core);
	foam += smoothstep(0.06,0.20,dot(curl,curl))*smoothstep(0.49,0.68,froth.g)*0.34;
	// Short transverse riffles and longitudinal streaks on quicker water.
	float swell = sin(1.58*channel.y+0.45*channel.x-TIME*1.07+0.46*sin(0.88*channel.x-TIME*0.7));
	slope.y += swell*(0.007+wind*0.018)+0.011*sin(7.2*channel.y-2.11*TIME+eddy*2.0)*core;
	slope *= (0.61+0.34*core)*smoothstep(0.0,0.25,edge);
	vec2 dx = dFdx(p);
	vec2 dy = dFdy(p);
	float glint = 0.0;
	if (rain > 0.001) {
		float detail = 1.0 - smoothstep(0.02,0.105,max(length(dx),length(dy)));
		vec3 drops = raindrop(p*1.78);
		if (rain > 0.5 && detail>0.0) {
			drops += raindrop(vec2(p.x+p.y,p.y-p.x)*1.53+3.8) * (rain*2.0-1.0);
		}
		slope += drops.xy*detail;
		glint += drops.z*detail;
	}
	// The active cast and near-surface fish use world-space X/Z, age and force.
	for (int i=0; i<impacts.length(); i++) {
		vec4 wave = impacts[i];
		if (wave.w <= 0.0) { break; }
		vec2 off = p - wave.xy;
		float r2 = dot(off,off);
		float front = 0.07 + 1.28*wave.z;
		float edge = front + 0.18;
		if (r2 < edge*edge) {
			float r = sqrt(max(r2,0.0001));
			float x = r-front;
			vec2 radial = off/r;
			float footprint = max(abs(dot(radial,dx)),abs(dot(radial,dy)));
			float envelope = smoothstep(-0.52,-0.03,x)*(1.0-smoothstep(0.0,0.18,x));
			float amplitude = wave.w*envelope*(1.0-smoothstep(0.0,1.0,wave.z));
			float gradient = sin(x*24.0)*amplitude*(1.0-smoothstep(0.08,0.24,footprint));
			slope += radial*(0.23*gradient);
			glint += max(gradient,0.0)*0.15;
				foam += amplitude*smoothstep(0.39,0.61,froth.g)*0.95;
		}
	}
	vec3 n = normalize(vec3(-slope.x,1.0,-slope.y));
	vec3 eye = (INV_VIEW_MATRIX * vec4(VIEW,0.0)).xyz;
	vec3 ray = reflect(-eye,n);
	vec3 light = mix(vec3(0.10,0.17,0.26),vec3(1.0),daylight);
	vec3 horizon = mix(sky_tint.rgb,vec3(0.87,0.89,0.86),0.48);
	vec3 reflection = mix(horizon,sky_tint.rgb * vec3(0.78,0.92,1.08),sqrt(clamp(ray.y,0.0,1.0))) * light;
	if (reflections_enabled) {
		// The mirror camera reflects Y and flips local X to retain handedness.
		// A flat normal samples the exact corresponding pixel at any pitch.
		vec2 screen = mirror_projection.xy/max(mirror_projection.w,0.001);
		vec2 mirror_uv = vec2(0.5)+screen*vec2(-0.5,0.5);
		vec3 delta = ray * vec3(1.0,-1.0,1.0) + eye;
		vec2 shift = (reflected_view * vec4(delta,0.0)).xy;
		shift *= vec2(-PROJECTION_MATRIX[0][0],PROJECTION_MATRIX[1][1])*0.082;
		vec2 margin = min(mirror_uv,1.0-mirror_uv);
		// Out-of-frame samples during a quick turn fade back to the sky.
		float within = smoothstep(-0.015,0.018,min(margin.x,margin.y));
		mirror_uv += shift*smoothstep(vec2(0.0),vec2(0.038),margin);
		reflection = mix(reflection,texture(mirror_tex,mirror_uv).rgb,within);
	}
	// Freshwater absorption and a grazing reflection, combined before
	// straight-alpha blending so the riverbed is attenuated exactly once.
	float cosine = clamp(dot(n,eye),0.0,1.0);
	float grazing = 1.0-cosine;
	float fresnel = 0.064 + 0.925*grazing*grazing*(0.26+0.74*grazing);
	// A scattering layer replaces the bottom progressively with depth,
	// especially with rain and suspended solids at the strand.
	float path = depth_m * inversesqrt(0.44 + 0.56*cosine*cosine);
	float turbidity = 1.60 - 0.96*clarity + 0.62*rain + 0.28*(1.0-core)*eddy;
	float absorbed = 1.0-exp2(-turbidity*path);
	vec3 water = deep_color.rgb * mix(vec3(1.39,1.23,0.96),vec3(0.77,0.87,0.91),absorbed) * light;
	float opacity = fresnel + (1.0-fresnel)*absorbed;
	vec3 radiance = water*((1.0-fresnel)*absorbed) + reflection*fresnel;
	// Narrow flashes ride the small waves, with a broader warm halo.
	vec3 sun = sun_dir * inversesqrt(max(dot(sun_dir,sun_dir),0.0001));
	float separation = dot(ray-sun,ray-sun);
	float flash = 1.25*exp2(-890.0*separation)+0.17*exp2(-46.0*separation);
#ifdef ROS_REFRACTION
	flash += 0.52*pow(max(dot(normalize(eye+sun+vec3(0.0,0.0001,0.0)),n),0.0),360.0);
#endif
	flash *= smoothstep(-0.03,0.12,sun.y) * daylight * (1.0-0.96*rain);
	radiance += vec3(1.0,0.92,0.73)*flash + sky_tint.rgb*light*min(glint,0.42);
	ALPHA = min(1.0,opacity + flash + 0.28*glint);
	float white = clamp(foam,0.0,0.74);
	ALBEDO = mix(radiance/max(ALPHA,0.001),vec3(0.85,0.89,0.80)*light,white);
	ALPHA = mix(ALPHA,1.0,white);
#ifdef ROS_REFRACTION
	// Sample the rendered bed and actual opaque fish. The displacement
	// follows Snell's law and vanishes at shore, horizon and screen edges.
	if (CAMERA_POSITION_WORLD.y>0.0 && ALPHA<0.98) {
		vec2 margin = min(SCREEN_UV,vec2(1.0)-SCREEN_UV);
		float window = smoothstep(0.0,0.035,min(margin.x,margin.y));
		vec3 incident = refract(-eye,n,0.7502);
		vec3 flat_ray = refract(-eye,vec3(0.0,1.0,0.0),0.7502);
		vec2 offset = (mat3(VIEW_MATRIX)*(incident-flat_ray)).xy;
		offset *= vec2(PROJECTION_MATRIX[0][0],PROJECTION_MATRIX[1][1]);
		offset *= 0.44*min(1.2,depth_m)*window/max(1.0,length(VERTEX));
		vec2 warped = clamp(SCREEN_UV+offset,vec2(0.002),vec2(0.998));
		vec3 bottom = texture(river_buffer,warped).rgb;
		ALBEDO = mix(bottom,ALBEDO,ALPHA);
		ALPHA = 1.0;
	}
#endif

}
"""

# A small, tileable, deterministic normal map shared by both wavelengths.
# It is generated at load time, never per frame or per cast.
static func _wave_texture() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.seed = 247
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.045
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 3
	noise.fractal_gain = 0.38
	var image := noise.get_seamless_image(128,128,false,false,0.24)
	image.bump_map_to_normal_map(2.0)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

static func create(count: int) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	var shader := Shader.new()
	var capacity: int = maxi(1,count)
	shader.code = (WATER_SHADER % capacity).replace("shader_type spatial;","shader_type spatial;\n#define ROS_REFRACTION")
	var simple := Shader.new()
	simple.code = WATER_SHADER % capacity
	material.set_meta("economy_shader",simple)
	material.set_meta("full_shader",shader)
	material.shader = shader
	var waves := PackedVector4Array()
	waves.resize(capacity)
	waves.fill(Vector4.ZERO)
	material.set_shader_parameter("impacts",waves)
	material.set_shader_parameter("slopes_tex",_wave_texture())
	# Explicit defaults are also available to the headless PCK rollback checks.
	material.set_shader_parameter("flow_speed",0.65)
	material.set_shader_parameter("flow_direction",Vector2.RIGHT)
	material.set_shader_parameter("deep_color",Color(0.19,0.34,0.36,1.0))
	material.set_shader_parameter("sky_tint",Color(0.56,0.68,0.72,1.0))
	material.set_shader_parameter("reflections_enabled",false)
	material.set_shader_parameter("reflected_view",Transform3D.IDENTITY)
	material.set_shader_parameter("wind",0.35)
	material.set_shader_parameter("rain",0.0)
	material.set_shader_parameter("daylight",1.0)
	material.set_shader_parameter("sun_dir",Vector3(-0.5,0.53,0.69).normalized())
	return material


static func set_detail(material: ShaderMaterial, full: bool) -> void:
	var variant: Shader = material.get_meta("full_shader" if full else "economy_shader")
	if variant==material.shader:
		return
	var saved := {}
	for key in ["flow_speed","flow_direction","deep_color","sky_tint","reflections_enabled",
			"wind","rain","daylight","sun_dir","impacts","slopes_tex","mirror_tex","reflected_view"]:
		saved[key] = material.get_shader_parameter(key)
	material.shader = variant
	for key in saved:
		material.set_shader_parameter(key,saved[key])

# From below the surface there is no need for a screen colour copy,
# reflected-scene lookup, specular highlight or bank-foam evaluation.
const UNDERSIDE := """shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
uniform sampler2D slopes_tex : filter_linear_mipmap, repeat_enable;
uniform float flow_speed=0.65;
uniform float daylight=1.0;
uniform float wind=0.35;
uniform float rain=0.0;
uniform vec4 sky_tint : source_color;
varying vec2 channel;
void vertex() {
	channel = vec2((MODEL_MATRIX*vec4(VERTEX,1.0)).x,UV.y);
}
void fragment() {
	float t = TIME*flow_speed;
	vec2 a = texture(slopes_tex,channel*vec2(0.16,0.077)-fract(vec2(t*0.16,TIME*0.006))).rg-0.5;
	vec2 b = texture(slopes_tex,channel*vec2(0.32,1.18)-vec2(fract(t*0.092),0.0)).rg-0.5;
	vec2 slope = (a*vec2(1.26,0.64)+b*0.35)*(0.34+wind*1.29+rain*0.22);
	float rise = -(mat3(INV_VIEW_MATRIX)*VIEW).y;
	float sky_window = smoothstep(0.52,0.86,rise+slope.y*0.7);
	float crest = smoothstep(0.31,0.68,rise+dot(slope,vec2(1.9,1.1)));
	float band = 0.056*b.r+0.028*sin(3.5*channel.x+19.0*channel.y-2.3*TIME);
	vec3 underside = vec3(0.12,0.32,0.31)+vec3(0.19,0.31,0.24)*(crest+band);
	ALBEDO = mix(underside,sky_tint.rgb,sky_window)*mix(vec3(0.10,0.17,0.26),vec3(1.0),daylight);
	ALPHA = 0.94;
}
"""

static func underside(surface: ShaderMaterial, cached: ShaderMaterial) -> ShaderMaterial:
	if cached==null:
		cached = ShaderMaterial.new()
		cached.shader = Shader.new()
		cached.shader.code = UNDERSIDE
	for key in ["slopes_tex","flow_speed","daylight","wind","rain","sky_tint"]:
		cached.set_shader_parameter(key,surface.get_shader_parameter(key))
	return cached
