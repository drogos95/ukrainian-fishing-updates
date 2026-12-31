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
uniform vec4 deep_color : source_color = vec4(0.115, 0.278, 0.266, 1.0);
uniform vec4 sky_tint : source_color = vec4(0.45, 0.65, 0.80, 1.0);
uniform sampler2D slopes_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D mirror_tex : source_color, filter_linear, repeat_disable;
uniform bool reflections_enabled = false;
uniform mat4 reflected_view;
varying vec4 mirror_projection;
varying float gust;
varying vec2 advection;
varying vec2 wave_train;
uniform vec3 glint_color : source_color = vec3(1.0,0.93,0.75);
uniform float direct_sun = 1.0;
uniform float clarity = 0.78;
#ifdef ROS_REFRACTION
uniform sampler2D river_buffer : hint_screen_texture, repeat_disable, filter_linear;
#endif
// Centre in world XZ, radius, strength. These are the actual stones
// at the waterline, kept independent from the four moving splash slots.
uniform vec4 riffles[12];
#ifdef ROS_REFRACTION
varying flat vec4 boulder;
#endif
uniform vec4 impacts[%d];
varying vec2 water_xz;

void vertex() {
	vec4 world = MODEL_MATRIX * vec4(VERTEX,1.0);
	water_xz = world.xz;
#ifdef ROS_REFRACTION
	// Find the nearest obstacle only at vertices of the shallow strip.
	// Flat interpolation prevents phantom rocks between two distant ones.
	boulder = vec4(0.0);
	vec2 reach = world.xz-CAMERA_POSITION_WORLD.xz;
	if (min(UV.y,25.0-UV.y)<4.2 && dot(reach,reach)<784.0) {
		float nearest = 10.24;
		for (int i=0; i<12; ++i) {
			vec4 site = riffles[i];
			vec2 to_rock = world.xz-site.xy;
			float r2 = dot(to_rock,to_rock);
			if (site.w>0.0 && r2<nearest) {
				nearest = r2;
				boulder = site;
			}
		}
	}
#endif
	// Register the last mirror exposure with the current camera, including
	// frames where adaptive updates have skipped a reflection draw.
	mirror_projection = PROJECTION_MATRIX * reflected_view * world;
	// Phase and drift live on the river grid. Long waves travel faster
	// than the surface flecks. No discontinuity at a bend or sector edge.
	float t = TIME * flow_speed;
	advection = vec2(t*0.16, TIME*0.006);
	wave_train = vec2(sin(1.46*UV.y+0.46*world.x-t*1.34),cos(1.32*world.x-0.55*UV.y-t*1.9));
	gust = 1.0+0.22*sin(0.65*TIME)+0.27*sin(1.31*TIME-0.064*world.x+0.032*world.z);
}

// A stretched patch of capillary waves and a shorter, crossing wave train.
// Mip filtering removes unresolved high frequencies on the far bank.
vec2 surface_slope(vec2 p, vec2 d) {
	vec2 across = vec2(-d.y,d.x);
	vec2 q = vec2(dot(p,d),dot(p,across));
	float drift = advection.x;
	vec2 broad = texture(slopes_tex, q * vec2(0.136,0.103)
		- fract(advection)).rg * 2.0 - 1.0;
#ifdef ROS_REFRACTION
	vec2 fine = texture(slopes_tex, vec2(0.78*q.x+0.63*q.y,0.78*q.y-0.63*q.x) * vec2(0.65,0.36)
		- fract(vec2(drift * 2.03, -drift * 1.1))).rg * 2.0 - 1.0;
	vec2 wave = broad * vec2(0.54,0.41) + vec2(0.78*fine.x-0.36*fine.y,0.63*fine.x+0.45*fine.y)*0.44;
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
	// Converging surface currents form narrow calm streaks. Both drift
	// and roughness follow the cross-section of the winding channel.
	slope *= 0.82+0.19*gust;
	vec3 froth = texture(slopes_tex,channel*vec2(0.39,1.07)-vec2(fract(advection.x*0.76),0.0)).rgb;
#ifdef ROS_REFRACTION
	float eddy = texture(slopes_tex,channel*vec2(0.095,0.43)-vec2(fract(advection.x*0.24),0.0)).b;
#else
	float eddy = froth.b;
#endif
	float flecks = smoothstep(0.64,0.83,0.63*froth.b+0.37*froth.r);
	float foam = flecks*(0.12+0.40*smoothstep(0.48,0.78,eddy));
	foam *= smoothstep(0.012,0.09,edge)*(1.0-smoothstep(0.05,0.65,depth_m)+0.11*core);
	foam += smoothstep(0.06,0.20,dot(curl,curl))*smoothstep(0.51,0.72,froth.b)*0.28;
	float lanes = smoothstep(0.25,0.69,eddy);
#ifdef ROS_REFRACTION
	vec2 viewer = p-CAMERA_POSITION_WORLD.xz;
	float near_detail = 1.0-smoothstep(100.0,529.0,dot(viewer,viewer));
	// Reuse the high-frequency foam sample for short crossing wavelets.
	// Cap the amplitude so a calm surface still shows a readable float.
	slope += (froth.rg-0.5)*(0.012+0.052*wind)*near_detail*(0.34+lanes);
	if (boulder.w>0.0 && near_detail>0.0) {
		vec2 offset = p-boulder.xy;
		float radius = max(0.065,boulder.z);
		float r = sqrt(max(dot(offset,offset),0.0001));
		vec2 local = vec2(dot(offset,d),dot(offset,vec2(-d.y,d.x)));
		float along = local.x/radius;
		float shoulder = abs(local.y)/radius;
		// A thin bow wave splits into two tapering shear lines. Break
		// their edges with the moving field instead of painting a ring.
		float bow = (1.0-smoothstep(0.02,0.48,abs(r/radius-1.02)))*(1.0-smoothstep(0.0,0.95,along));
		float trailing = smoothstep(-0.16,0.64,along)*(1.0-smoothstep(1.1,5.8,along));
		float shear = shoulder-0.96-0.19*along+(froth.b-0.5)*0.94;
		float wake = trailing*(1.0-smoothstep(0.02,0.62,abs(shear)));
		float contact = near_detail*boulder.w*smoothstep(0.01,0.13,edge);
		float broken = smoothstep(0.27,0.75,froth.b*0.61+froth.r*0.39);
		foam += contact*(bow*0.69+wake*0.57)*(0.09+broken);
		slope += (offset/r)*(bow*0.11+wake*shear*0.32)*contact;
	}
#endif
	slope += wave_train.yx*(0.006+wind*0.027);
	slope *= (0.62+0.49*core)*(0.57+0.70*lanes)*smoothstep(0.0,0.24,edge);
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
		shift *= vec2(-PROJECTION_MATRIX[0][0],PROJECTION_MATRIX[1][1])
			* mix(0.128,0.043,clamp(eye.y*1.7,0.0,1.0));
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
	float grazing2 = grazing*grazing;
	float fresnel = 0.049 + 0.93*grazing2*(0.32+0.68*grazing2);
	// Resolve the narrow highlight on the smoother side of each
	// current seam. Lift the blue of open sky without tinting reeds.
	vec3 sheen = reflection*(vec3(0.84,0.94,0.99)+0.06*lanes);
	// A scattering layer replaces the bottom progressively with depth,
	// especially with rain and suspended solids at the strand.
	float path = depth_m * inversesqrt(0.44 + 0.56*cosine*cosine);
	float turbidity = 1.60 - 0.96*clarity + 0.62*rain + 0.28*(1.0-core)*eddy;
	float absorbed = 1.0-exp2(-turbidity*path);
	vec3 scatter = mix(vec3(1.83,1.21,0.85),vec3(0.67,0.84,0.93),absorbed);
	// Light reflected by suspended silt softens the transition over sandbars.
	vec3 water = deep_color.rgb * scatter * light * (0.90+0.17*eddy+0.15*rain);
	water += vec3(0.065,0.062,0.024)*light*rain*(1.0-core*0.62);
	float opacity = fresnel + (1.0-fresnel)*absorbed;
	vec3 radiance = water*((1.0-fresnel)*absorbed) + sheen*fresnel;
	// Narrow flashes ride the small waves, with a broader warm halo.
	vec3 sun = sun_dir * inversesqrt(max(dot(sun_dir,sun_dir),0.0001));
	float separation = dot(ray-sun,ray-sun);
	float flash = 1.35*exp2(-1100.0*separation)+0.19*exp2(-53.0*separation);
#ifdef ROS_REFRACTION
	// Secondary capillary sparkle. Only resolve it on the sun path.
	if (separation < 0.38) {
		vec2 facets = slope + (froth.rg-0.5)*(0.21+wind*0.5);
		vec3 halfway = normalize(eye+sun+vec3(0.0,0.0001,0.0));
		vec2 sparkle = halfway.xz+facets;
		flash += 0.87*exp2(-1050.0*dot(sparkle,sparkle));
	}
#endif
	flash *= smoothstep(-0.03,0.12,sun.y) * daylight * direct_sun;
	radiance += glint_color*flash + sky_tint.rgb*light*min(glint,0.42);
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
		// At a grazing angle the bottom is more distant. Limit lateral
		// travel before the screen lookup to avoid dragging the bank.
		vec3 water_ray = incident/max(0.60,-incident.y);
		vec3 base_ray = flat_ray/max(0.60,-flat_ray.y);
		vec2 offset = (mat3(VIEW_MATRIX)*(water_ray-base_ray)).xy;
		offset *= vec2(PROJECTION_MATRIX[0][0],PROJECTION_MATRIX[1][1]);
		offset *= 0.40*min(1.2,depth_m)*window*smoothstep(0.15,0.54,cosine)/max(1.0,length(VERTEX));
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
	var height := image.get_data()
	image.bump_map_to_normal_map(2.0)
	image.convert(Image.FORMAT_RGB8)
	# Slopes use RG. Retain the noise height in B for current streaks
	# and broken foam instead of adding a fifth colour texture lookup.
	var bytes := image.get_data()
	for i in range(height.size()):
		bytes[3*i+2] = height[i]
	image.set_data(128,128,false,Image.FORMAT_RGB8,bytes)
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
	var stones := PackedVector4Array()
	stones.resize(12)
	stones.fill(Vector4.ZERO)
	material.set_shader_parameter("riffles",stones)
	material.set_shader_parameter("slopes_tex",_wave_texture())
	# Explicit defaults are also available to the headless PCK rollback checks.
	material.set_shader_parameter("flow_speed",0.65)
	material.set_shader_parameter("flow_direction",Vector2.RIGHT)
	material.set_shader_parameter("deep_color",Color(0.115,0.278,0.266,1.0))
	material.set_shader_parameter("sky_tint",Color(0.45,0.65,0.80,1.0))
	material.set_shader_parameter("reflections_enabled",false)
	material.set_shader_parameter("reflected_view",Transform3D.IDENTITY)
	material.set_shader_parameter("glint_color",Color("#ffe8c3"))
	material.set_shader_parameter("direct_sun",1.0)
	material.set_shader_parameter("clarity",0.78)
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
			"glint_color","direct_sun","clarity","wind","rain","daylight","sun_dir","impacts","riffles","slopes_tex","mirror_tex","reflected_view"]:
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
