extends RefCounted
# The actual ProceduralSkyMaterial stays available for the LAB weather
# recipes. The distant shell takes its colours and reflects in the river.
var material: ShaderMaterial
const SKY := """shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, fog_disabled;
uniform sampler2D cloud_map : filter_linear_mipmap,repeat_enable;
uniform vec3 zenith : source_color;
uniform vec3 horizon : source_color;
uniform vec3 light_colour : source_color;
uniform vec3 sun;
uniform float night;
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
	vec3 sky=mix(horizon,zenith,1.0-exp(-elevation*3.8));
	float dist=length(v-sun);
	float halo=exp(-dist*6.1);
	sky+=light_colour*(halo*0.36+0.26*exp(-dist*27.0))*(1.0-overcast);
	if(night>0.02){
		vec2 grid=v.xz/(0.92+v.y)*152.0;
		float star=hash(floor(grid));
		float point=1.0-smoothstep(0.0,0.22,length(fract(grid)-0.5));
		sky+=vec3(0.9,0.94,1.0)*point*step(0.974,star)*night*smoothstep(0.02,0.23,v.y);
	}
	float disc=1.0-smoothstep(0.010+0.006*night,0.013+0.006*night,dist);
	float lunar=texture(cloud_map,v.xy*2.0).r;
	sky=mix(sky,mix(vec3(1.0,0.998,0.915),vec3(0.86,0.93,1.0)*(0.81+0.29*lunar),night),disc);
	// A slow upper front overtakes the smaller, faster moving lower
	// deck. Both move independently from the eye and the reflection.
	vec2 projection=v.xz/(elevation+0.089);
	vec2 front_uv=projection*vec2(0.024,0.053)-vec2(0.00071,-0.00027)*TIME;
	float front=texture(cloud_map,front_uv).r;
	float bank=smoothstep(0.35,0.69,front);
	vec2 q=projection*0.112-vec2(0.0024,-0.00081)*TIME;
	q+=vec2(0.0006,-0.00032)*sin(0.65*TIME);
	float a=texture(cloud_map,q).r;
	float b=texture(cloud_map,q*2.72+vec2(0.13,TIME*0.0009)).r;
	float depth=0.64*a+0.36*b+0.24*overcast+0.115*(bank-0.38);
	if(!economy){
		depth+=(texture(cloud_map,q*7.4).r-0.5)*0.16;
		depth+=(texture(cloud_map,q*16.1).r-0.5)*0.07;
	}
	float coverage=smoothstep(0.54,0.65,depth)*smoothstep(0.006,0.16,elevation);
	if(!economy){
		vec2 high=front_uv*vec2(0.87,3.96)+vec2(0.22,TIME*0.0007);
		float cirrus=smoothstep(0.48,0.76,texture(cloud_map,high).r);
		sky=mix(sky,horizon,cirrus*bank*0.21*(1.0-night));
	}
	float bright=clamp((a-texture(cloud_map,q+sun.xz*0.018).r)*1.8+0.52,0.0,1.0);
	vec3 rim=mix(vec3(1.0),light_colour,0.66);
	vec3 fill=mix(horizon,zenith,0.36)*mix(0.92,0.65,overcast);
	vec3 lit=mix(fill,rim,bright*(1.0-overcast*0.86)*(1.0-night*0.96));
	lit *= 1.0-(0.075+overcast*0.19)*bank*smoothstep(0.58,0.78,depth);
	lit += 0.19*light_colour*halo*(1.0-coverage)*(1.0-overcast)*(1.0-night);
	sky=mix(sky,lit,coverage*0.94);
	ALBEDO=mix(sky,horizon,mist*0.86);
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
	material.set_shader_parameter("zenith",sky.sky_top_color)
	material.set_shader_parameter("horizon",sky.sky_horizon_color)
	material.set_shader_parameter("light_colour",scene.river_sun.light_color)
	material.set_shader_parameter("sun",scene.river_sun.basis.z.normalized())
	material.set_shader_parameter("night",scene.weather.night)
	material.set_shader_parameter("overcast",scene.weather._rain)
	material.set_shader_parameter("mist",smoothstep(0.007,0.05,env.fog_density))
