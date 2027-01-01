extends RefCounted
# The actual ProceduralSkyMaterial stays available for the LAB weather
# recipes. The distant shell takes its colours and reflects in the river.
var material: ShaderMaterial
var stonework: ShaderMaterial
const SKY := """shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, fog_disabled;
uniform sampler2D cloud_map : filter_linear_mipmap,repeat_enable;
uniform vec3 zenith : source_color;
uniform vec3 horizon : source_color;
uniform vec3 light_colour : source_color;
uniform vec3 sun;
uniform float night;
uniform float twilight;
uniform vec3 haze_colour : source_color;
uniform float overcast;
uniform float mist;
uniform bool economy;
varying vec3 ray;
void vertex(){
	ray=VERTEX;
	POSITION=PROJECTION_MATRIX*vec4(mat3(VIEW_MATRIX)*VERTEX*532.0,1.0);
}
float hash(vec2 p){
	vec3 h=fract(vec3(p.xyx)*vec3(0.1031,0.11369,0.13787));
	h+=dot(h,h.yzx+19.19);
	return fract((h.x+h.y)*h.z);
}
void fragment(){
	vec3 v=normalize(ray);
	float elevation=max(0.0,v.y);
	float dist=length(v-sun);
	float clear=1.0-overcast;
	float sunset=twilight*(1.0-night);
	float haze=exp(-elevation*6.3);
	// The horizon facing away from a low sun stays cool. The warm band
	// is confined to the last few degrees above the water.
	float forward_light=clamp(1.0-0.64*dist,0.0,1.0);
	vec3 low=mix(horizon,haze_colour,sunset*(1.0-forward_light)*0.76);
	vec3 sky=mix(zenith,low,exp(-elevation*mix(4.3,5.7,sunset)));
	sky+=vec3(0.15,0.048,0.01)*sunset*forward_light*haze;
	vec3 glow=light_colour*(1.0-0.54*night);
	float halo=exp(-dist*mix(5.4,3.6,sunset));
	sky+=glow*(halo*0.32+0.38*exp(-dist*26.0))*clear;
	if(night>0.32){
		vec2 grid=v.xz/(0.96+v.y)*157.0;
		float star=hash(floor(grid));
		float point=1.0-smoothstep(0.02,0.23,length(fract(grid)-0.5));
		sky+=vec3(0.86,0.91,1.0)*point*smoothstep(0.964,0.998,star)*smoothstep(0.32,0.98,night)*smoothstep(0.04,0.3,v.y);
	}
	float disc=(1.0-smoothstep(0.009+0.005*night,0.012+0.005*night,dist))*clear;
	vec3 orb=mix(vec3(1.0,0.998,0.915),vec3(0.86,0.93,1.0),night);
	if(night>0.32){
		orb*=mix(1.0,0.81+0.29*texture(cloud_map,v.xy*5.0).r,night);
	}
	sky=mix(sky,orb,disc);

	// Perspective compression near the horizon. Both decks are anchored
	// to the same direction in the primary camera and the planar mirror.
	vec2 projection=v.xz/(elevation+0.064);
	vec2 front_uv=projection*vec2(0.017,0.032)-vec2(0.00057,-0.00018)*TIME;
	float front=texture(cloud_map,front_uv).r;
	float bank=smoothstep(0.28,0.72,front);
	vec2 q=projection*vec2(0.065,0.088)-vec2(0.0013,-0.00056)*TIME;
	// Rotate the higher frequency billows to break up repeating rows.
	vec2 folded=vec2(q.x+q.y,q.y-q.x)*1.85+vec2(0.13,TIME*0.00057);
	float a=texture(cloud_map,q).r;
	float b=texture(cloud_map,folded).r;
	// Two displaced slices follow the same wind. At low angles a ray
	// traverses a longer part of the cloud before leaving its top.
	float density = 0.64*a+0.36*b+0.22*overcast+0.15*(bank-0.5);
	float summit = a;
	if(!economy){
		float detail=texture(cloud_map,q*7.2).r-0.5;
		vec2 rise=v.xz*(0.037/(0.19+elevation));
		summit=texture(cloud_map,q+rise+vec2(0.14,-0.034)*detail).r;
		density += detail*0.18+0.15*(summit-a);
		// Higher, wind-sheared strands remain visible through the gaps.
		vec2 high=front_uv*vec2(0.94,6.8)+vec2(0.22,TIME*0.00053+detail*0.006);
		float cirrus=smoothstep(0.43,0.74,texture(cloud_map,high).r);
		sky=mix(sky,mix(horizon,light_colour,0.48),cirrus*bank*0.36*(1.0-night)*clear);
	}
	float mass=smoothstep(0.54,0.71,density);
	float optical=smoothstep(0.455,0.72,density);
	float coverage=(1.0-exp2(-optical*(4.6-1.5*elevation)))*smoothstep(0.006,0.135,elevation);
	// A sample along the light gives the sunward slope. Dense interiors
	// absorb more light and shade the cooler, flatter lower boundary.
	vec2 sun_step=sun.xz*(0.011+0.018*(1.0-max(sun.y,0.0)));
	float shade=texture(cloud_map,q+sun_step).r;
	float lee=clamp(0.51+1.65*(a-shade)+0.65*(summit-shade),0.0,1.0);
	float underside=mass*(1.0-0.54*lee);
	float exposed=clamp(0.30+0.92*lee-0.56*underside+0.27*(b-0.5),0.0,1.0);
	float direct=clear*(1.0-night);
	vec3 rim=mix(vec3(1.0),light_colour,0.26+0.58*sunset);
	vec3 shadow=mix(haze_colour,zenith,0.42)*(0.88-overcast*0.16);
	vec3 lit=mix(shadow,rim,exposed*direct);
	lit*=1.0-(0.16+overcast*0.24)*bank*underside;
	// Warm, narrow, forward-scattered light at thin backlit margins.
	lit+=glow*(0.09+halo*0.83)*(1.0-mass)*direct;
	lit=mix(lit,low,haze*0.56);
	sky=mix(sky,lit,coverage*(0.99-0.54*disc*(1.0-mass)));
	ALBEDO=mix(sky,haze_colour,mist*0.95);
}
"""

func setup(scene) -> void:
	material = ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = SKY
	material.set_shader_parameter("cloud_map",scene.reaches.grain())
	var dome := MeshInstance3D.new()
	dome.name = "SkyAndClouds"
	var sphere := SphereMesh.new()
	sphere.radial_segments = 32
	sphere.rings = 16
	dome.mesh = sphere
	dome.custom_aabb = AABB(-Vector3.ONE*512.0,Vector3.ONE*1024.0)
	dome.layers = scene.MIRROR_LAYER
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome.material_override = material
	scene.world.add_child(dome)
	sync(scene)

func sync(scene) -> void:
	var env: Environment = scene.river_environment
	var sky: ProceduralSkyMaterial = env.sky.sky_material
	# Dimming the direct shadow as the diffuse sky takes over makes the
	# atlas cutoff at heavy rain / night inconspicuous. Keep a single
	# orthographic shadow map and the configured platform filter.
	var sun: DirectionalLight3D = scene.river_sun
	var haze := env.fog_density if env.fog_enabled else 0.0
	var direct: float = (1.0-smoothstep(0.05,0.76,scene.weather._rain))*(1.0-smoothstep(0.21,0.83,scene.weather.night))
	direct *= 1.0-smoothstep(0.009,0.041,haze)
	sun.shadow_opacity = direct*lerpf(0.39,0.56,smoothstep(0.02,0.61,sun.basis.z.y))
	sun.shadow_blur = lerpf(2.65,1.84,direct*smoothstep(0.02,0.58,sun.basis.z.y))
	# Haze scatters more warm light along the line of sight at sunrise.
	env.fog_sun_scatter = (0.024+0.083*scene.weather.twilight)*direct
	env.fog_light_energy = lerpf(0.64,1.0,float(scene.water_material.get_shader_parameter("daylight")))
	var dusk: float = smoothstep(0.06,0.84,scene.weather.night)+0.096*scene.weather.twilight
	if stonework:
		stonework.set_shader_parameter("dusk",dusk)
	if scene.skyline:
		scene.skyline.set_shader_parameter("dusk",dusk)
	material.set_shader_parameter("zenith",sky.sky_top_color)
	material.set_shader_parameter("horizon",sky.sky_horizon_color)
	material.set_shader_parameter("light_colour",scene.river_sun.light_color)
	material.set_shader_parameter("sun",scene.river_sun.basis.z.normalized())
	material.set_shader_parameter("night",scene.weather.night)
	material.set_shader_parameter("twilight",scene.weather.twilight)
	material.set_shader_parameter("haze_colour",env.fog_light_color)
	material.set_shader_parameter("overcast",scene.weather._rain)
	material.set_shader_parameter("mist",smoothstep(0.007,0.05,env.fog_density) if env.fog_enabled else 0.0)
