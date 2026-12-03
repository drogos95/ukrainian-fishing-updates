"""r236: photographic water advection, preserving the original distinct scenery.
Remove r235's synthetic color/heightfield entirely; animate the actual
photographic water texture at perspective-dependent speeds. Shore foam
uses local photo displacement, not a painted white stripe.
"""
import hashlib,sys
from pathlib import Path
p=Path(sys.argv[1]);s=p.read_text()
assert hashlib.sha256(p.read_bytes()).hexdigest()=='ce04910ad19cceeac46e9c46e7c12615d453cd2a7595249e4d4d9d9d782afbe6'
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:120],s.count(a))
 s=s.replace(a,b,1)
a=s.index(' const r235Fragment=');b=s.index(' function r235Init()',a)
s=s[:a]+r"""
 const r235Fragment=\x60
 precision highp float;
 varying vec2 uv;
 uniform sampler2D wet,shore,photo;
 uniform vec2 res;
 uniform float clock,top,bottom,kind,wind,night,cloud,dawn,dusk;
 float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
 float noise(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.,1.)),f.x),f.y);}
 float mirror(float q){return 1.-abs(mod(q,2.)-1.);}
 vec2 sourcePoint(vec2 q){return vec2(mirror(q.x),clamp(q.y,top+.002,.998));}
 vec3 sampleWet(vec2 q,vec2 fallback){
  q=sourcePoint(q);
  float safe=smoothstep(.30,.91,texture2D(wet,q).a);
  return mix(texture2D(photo,fallback).rgb,texture2D(photo,q).rgb,safe);
 }
 void main(){
  vec4 original=texture2D(photo,uv);
  float coverage=texture2D(wet,uv).a;
  float span=max(.02,bottom-top),z=clamp((uv.y-top)/span,0.,1.);
  bool beach=kind>2.5,sea=kind>1.5,river=kind>.5&&kind<1.5;
  float depth=.10+.90*z,nearWeight=smoothstep(.0,.15,z);
  // Small, nonperiodic local variation, not a synthetic wave pattern.
  float flow=river?.70:sea?.50:.34;
  float tm=clock*flow*(1.+wind*.23);
  vec2 field=vec2(uv.x*3.2,uv.y*4.7);
  float variation=noise(field+vec2(0.,tm*.075));
  float variation2=noise(field*1.9+vec2(tm*.065,-tm*.11));
  // Two continuously advected copies of the real water photo. A raised
  // cosine hides the reset of each copy while the other is fully visible.
  // Different phases by region avoid the whole photograph pulsing together.
  float phase=fract(tm*.21+variation*.21),phase2=fract(phase+.5);
  float blend=.5-.5*cos(6.2831853*phase);
  vec2 direction=river?vec2(.16,-.035):sea?vec2(.035,-.13):vec2(.065,-.065);
  direction*=depth*nearWeight;
  vec2 local=vec2((variation-.5)*.022,(variation2-.5)*.018)*depth*nearWeight;
  vec2 q1=uv+direction*(phase-.5)+local;
  vec2 q2=uv+direction*(phase2-.5)+local;
  vec3 a=sampleWet(q1,uv),b=sampleWet(q2,uv);
  // Favor the sharper active photograph; near-equal blend is brief.
  float w=smoothstep(.18,.82,blend);
  vec3 color=mix(b,a,w);
  // Fine, gentle photometric changes follow the displaced real texture.
  float shimmer=(noise(field*8.+vec2(tm*.7,-tm*.25))-.5)*.018;
  color+=vec3(shimmer)*nearWeight*(1.-night*.75);
  // Horizon and shoreline transition maintain original photographic detail.
  float blendEdge=smoothstep(.0,.035,z);
  color=mix(original.rgb,color,blendEdge);
  if(beach){
   vec4 sh=texture2D(shore,vec2(.5,uv.y));
   float bank=sh.r,hasBank=sh.g;
   float distance=uv.x-bank;
   // Warp only the narrow original surf/foam strip. Preserve real sand
   // texture, beach color and white-water shape instead of generating sand.
   float surfWidth=.055+.028*z;
   float strip=(1.-smoothstep(surfWidth*.45,surfWidth*1.8,abs(distance)))*hasBank;
   float runup=(sin(clock*.94+uv.y*11.)*.014+sin(clock*1.83+uv.y*24.)*.005)*nearWeight;
   vec2 surfUV=vec2(mirror(uv.x+runup),clamp(uv.y+(variation2-.5)*.005*nearWeight,top+.001,.999));
   vec3 surf=texture2D(photo,surfUV).rgb;
   color=mix(color,surf,strip);
   // Extend only a short distance onto wet sand so the original foam
   // is actually displaced on both sides of the waterline.
   coverage=max(coverage,strip*smoothstep(.0,.035,z));
  }
  gl_FragColor=vec4(clamp(color,0.,1.),coverage);
 }\x60;
""".replace(r'\x60','\x60')+s[b:]
edit("let r235GL=null,r235Program=null,r235Mask=null,r235Shore=null,r235Uniforms=null,r235Key='',r235Failed=false;","let r235GL=null,r235Program=null,r235Mask=null,r235Shore=null,r236Photo=null,r236PhotoKey='',r235Uniforms=null,r235Key='',r235Failed=false;")
edit("r235Mask=tex(0);r235Shore=tex(1);","r235Mask=tex(0);r235Shore=tex(1);r236Photo=tex(2);")
edit("['wet','shore','res','clock','top','bottom','kind','wind','night','cloud','dawn','dusk']","['wet','shore','photo','res','clock','top','bottom','kind','wind','night','cloud','dawn','dusk']")
edit("gl.uniform1i(r235Uniforms.wet,0);gl.uniform1i(r235Uniforms.shore,1);","gl.uniform1i(r235Uniforms.wet,0);gl.uniform1i(r235Uniforms.shore,1);gl.uniform1i(r235Uniforms.photo,2);")
edit("const w=lightState(s.minutes).w,u=r235Uniforms;","""const photoKey=[key,baseKey].join(':');
  if(r236PhotoKey!==photoKey){
   r236PhotoKey=photoKey;gl.activeTexture(gl.TEXTURE2);gl.bindTexture(gl.TEXTURE_2D,r236Photo);
   gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,gl.RGBA,gl.UNSIGNED_BYTE,base);
  }
  const w=lightState(s.minutes).w,u=r235Uniforms;""")
edit("r235Mode='perspective-water';","r235Mode='photographic-flow';")
# Keep the existing rendering and sound logic untouched. Only the flagged
# maps' overlay shader changes. Original crisp renderer remains fallback.
p.write_text(s)
