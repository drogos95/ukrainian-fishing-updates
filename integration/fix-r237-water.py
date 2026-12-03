"""r237: continuous, seamless photographic water transport, no time crossfade."""
import hashlib,sys
from pathlib import Path
p=Path(sys.argv[1]);s=p.read_text()
assert hashlib.sha256(p.read_bytes()).hexdigest()=='82927326e18b9f1dc1dbc1783bf0d99bf08d1465ca4da51ba9257e471e71f6a9'
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:130],s.count(a))
 s=s.replace(a,b,1)
a=s.index(' const r235Fragment=');b=s.index(' function r235Init()',a)
s=s[:a]+r"""
 const r235Fragment=\x60
 precision highp float;
 varying vec2 uv;
 uniform sampler2D wet,shore,photo,tile;
 uniform vec2 res,tileScale;
 uniform float clock,top,bottom,kind,wind,night,cloud,dawn,dusk;
 float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
 float noise(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.,1.)),f.x),f.y);}
 void main(){
  vec3 original=texture2D(photo,uv).rgb;
  float coverage=texture2D(wet,uv).a;
  float span=max(.02,bottom-top),z=clamp((uv.y-top)/span,0.,1.);
  bool beach=kind>2.5,sea=kind>1.5,river=kind>.5&&kind<1.5;
  float depth=.16+.84*z;
  // World-space perspective coordinates. Time is unbounded and always
  // advances in the same direction. Hardware repeat wraps a seamless tile.
  vec2 velocity=river?vec2(.135,-.024):sea?vec2(.026,-.105):vec2(.045,-.047);
  vec2 q=vec2((uv.x-.5)/depth*tileScale.x,-1./depth*tileScale.y);
  q+=velocity*clock*(1.+wind*.32);
  // Stationary world-space irregularity travels with the same water,
  // avoiding regular straight rows or per-frame image interpolation.
  vec2 warp=vec2(noise(q*.43+vec2(8.3,3.7)),noise(q*.59+vec2(2.1,9.4)))-.5;
  q+=warp*.18;
  vec3 color=texture2D(tile,q).rgb;
  // Local scale and light vary with depth; the photographic crests themselves
  // travel as a coherent texture rather than fading between two copies.
  color*=mix(1.12,.83,smoothstep(.12,1.,z));
  color=mix(color,vec3(.33,.47,.56)*(1.-night*.74),.16*(1.-smoothstep(0.,.22,z)));
  float edge=smoothstep(.0,.028,z)*smoothstep(.10,.88,coverage);
  color=mix(original,color,edge);
  if(beach){
   vec4 sh=texture2D(shore,vec2(.5,uv.y));
   float distance=uv.x-sh.r;
   float width=.045+.055*z;
   float strip=(1.-smoothstep(width*.55,width*1.6,abs(distance)))*sh.g;
   // Natural surf advances and retreats locally; do not translate the
   // landscape. One displaced photographic sample, no temporal crossfade.
   float runup=(sin(clock*.92+uv.y*10.5)*.022+sin(clock*1.71+uv.y*23.)*.006)*smoothstep(0.,.12,z);
   vec2 surfUV=vec2(clamp(uv.x+runup*strip,.001,.999),uv.y);
   vec3 surf=texture2D(photo,surfUV).rgb;
   color=mix(color,surf,strip);
   coverage=max(coverage,strip*smoothstep(0.,.028,z));
  }
  gl_FragColor=vec4(clamp(color,0.,1.),coverage);
 }\x60;
 // Bake a repeatable tile once when the scene / illumination changes.
 // The tile comes from the current original photograph, not synthetic waves.
 const r237TileCanvas=document.createElement('canvas');
 r237TileCanvas.width=512;r237TileCanvas.height=256;
 const r237TileCtx=r237TileCanvas.getContext('2d',{willReadFrequently:true});
 let r237TileTex=null,r237TileInfo=null;
 function r237BakeTile(bounds){
  const a=W,b=H,px=weatherMaskPixels(),top=bounds[0],bottom=bounds[1],span=bottom-top;
  const integral=new Uint32Array((a+1)*(b+1)),stride=a+1;
  for(let y=0;y<b;y++){let run=0;for(let x=0;x<a;x++){run+=px[(y*a+x)*4+3]>=245?1:0;integral[(y+1)*stride+x+1]=integral[y*stride+x+1]+run;}}
  const area=(x,y,w,h)=>integral[(y+h)*stride+x+w]-integral[y*stride+x+w]-integral[(y+h)*stride+x]+integral[y*stride+x];
  let best=null;
  for(const f of [.72,.60,.48,.36,.27]){
   const w=Math.max(16,Math.floor(a*f)),h=Math.max(16,Math.floor(span*.24));
   for(let y=Math.max(0,Math.floor(top+span*.16));y+h<Math.min(b,bottom);y+=Math.max(4,Math.floor(h/7))){
    for(let x=Math.floor(a*.035);x+w<a;x+=Math.max(4,Math.floor(w/9))){
     if(area(x,y,w,h)<w*h)continue;
     const z=(y+h*.5-top)/Math.max(1,span);
     // Beach sample stays away from the foam edge; otherwise choose middle depth.
     const score=f*2-Math.abs(z-(s.loc===4?.31:.49))-(s.loc===4?(1-(x+w*.5)/a)*.25:0);
     if(!best||score>best.score)best={x,y,w,h,z,score};
    }
   }
   if(best)break;
  }
  if(!best)return false;
  const c=r237TileCanvas,g=r237TileCtx,tw=c.width,th=c.height;
  g.imageSmoothingEnabled=true;g.imageSmoothingQuality='high';g.clearRect(0,0,tw,th);
  g.drawImage(base,best.x,best.y,best.w,best.h,0,0,tw,th);
  const im=g.getImageData(0,0,tw,th),d=im.data;
  // Edge matching affects only a narrow seam in the baked tile. No
  // crossfade is used in the animation. Opposite pixels are identical.
  const seam=(horizontal,n)=>{const length=horizontal?tw:th,other=horizontal?th:tw;
   for(let k=0;k<other;k++)for(let i=0;i<n;i++){
    const l=horizontal?(k*tw+i)*4:(i*tw+k)*4,r=horizontal?(k*tw+length-1-i)*4:((length-1-i)*tw+k)*4;
    const u=i/Math.max(1,n-1),f=1-u*u*(3-2*u);
    for(let j=0;j<3;j++){const v=(d[l+j]+d[r+j])*.5;d[l+j]=Math.round(d[l+j]*(1-f)+v*f);d[r+j]=Math.round(d[r+j]*(1-f)+v*f);}
   }
  };seam(true,38);seam(false,24);g.putImageData(im,0,0);
  const ref=.16+.84*best.z;
  r237TileInfo={...best,width:tw,height:th,scaleX:ref*a/best.w,scaleY:ref*ref*span/(.84*best.h)};
  const gl=r235GL;gl.activeTexture(gl.TEXTURE3);gl.bindTexture(gl.TEXTURE_2D,r237TileTex);gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,gl.RGBA,gl.UNSIGNED_BYTE,c);
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_S,gl.REPEAT);gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_T,gl.REPEAT);
  gl.uniform2f(r235Uniforms.tileScale,r237TileInfo.scaleX,r237TileInfo.scaleY);
  return true;
 }
""".replace(r'\x60','\x60')+s[b:]
edit("r236Photo=tex(2);","r236Photo=tex(2);r237TileTex=tex(3);")
edit("['wet','shore','photo','res','clock','top','bottom','kind','wind','night','cloud','dawn','dusk']","['wet','shore','photo','tile','tileScale','res','clock','top','bottom','kind','wind','night','cloud','dawn','dusk']")
edit("gl.uniform1i(r235Uniforms.photo,2);","gl.uniform1i(r235Uniforms.photo,2);gl.uniform1i(r235Uniforms.tile,3);")
edit("gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,gl.RGBA,gl.UNSIGNED_BYTE,base);\n  }","gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,gl.RGBA,gl.UNSIGNED_BYTE,base);\n   if(!r237BakeTile(bounds)){r237TileInfo=null;r235Mode='original-fallback';return;}\n  }\n  if(!r237TileInfo)return;")
edit("r235Mode='photographic-flow';","r235Mode='continuous-texture-flow';")
edit("pixels,mode:r235Mode}","pixels,mode:r235Mode,tile:r237TileInfo}")
p.write_text(s)
