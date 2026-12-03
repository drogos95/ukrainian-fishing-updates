"""r235: replace the four failed water treatments with a dedicated perspective surface.
The original landscape and gameplay masks remain; no blur or baked wave texture
is sampled inside the replaced surface. Beach foam is generated at runtime.
"""
import hashlib,sys
from pathlib import Path
p=Path(sys.argv[1]);s=p.read_text()
assert hashlib.sha256(p.read_bytes()).hexdigest()=='0bc6e60e736143153a97a4dd99103d004f77d65bcf275784a0be04684e16146f'
a=s.index(' const r234WaterMaps=new Set(')
b=s.index(' function r234OriginalDraw(',a)
s=s[:a]+r"""
 const r234WaterMaps=new Set([4,10,12,19]);
 const r234WaveCanvas=document.createElement('canvas');
 const r235GLCanvas=document.createElement('canvas');
 let r235GL=null,r235Program=null,r235Mask=null,r235Shore=null,r235Uniforms=null,r235Key='',r235Failed=false;
 let r234Frames=0,r234LastMap=-1,r234Cost=0,r235Mode='uninitialized',r235AuditCtx=null;
 const r235Vertex='attribute vec2 p; varying vec2 uv; void main(){gl_Position=vec4(p,0.,1.);uv=vec2(p.x*.5+.5,.5-p.y*.5);}';
 const r235Fragment=\x60
 precision highp float;
 varying vec2 uv;
 uniform sampler2D wet,shore;
 uniform vec2 res;
 uniform float clock,top,bottom,kind,wind,night,cloud,dawn,dusk;
 float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
 float noise(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.,1.)),f.x),f.y);}
 float wave(vec2 p,float t){
  float a=sin(p.x*1.4+p.y*2.7-t*1.05);
  float b=sin(-p.x*2.1+p.y*4.3-t*1.37+noise(p*.24)*3.);
  float c=sin(p.x*3.6+p.y*7.9-t*1.95+noise(p*.44)*2.);
  float d=sin(-p.x*6.2+p.y*10.8-t*2.3);
  return a*.50+b*.27+c*.15+d*.08;
 }
 void main(){
  float z=clamp((uv.y-top)/max(.01,bottom-top),0.,1.);
  float coverage=texture2D(wet,uv).a;
  bool sea=kind>1.5;
  bool beach=kind>2.5;
  // Inverse perspective: small distant ripples, broad foreground waves.
  float depth=.085+z;
  vec2 p=vec2((uv.x-.5)*3.4/depth,3.0/depth);
  float tm=clock*(sea?1.20:.78)*(1.+wind*.28);
  if(kind>.5&&kind<1.5)p.x+=tm*.20;
  float h=wave(p,tm),e=.045;
  float dx=(wave(p+vec2(e,0.),tm)-wave(p-vec2(e,0.),tm))/(2.*e);
  float dy=(wave(p+vec2(0.,e),tm)-wave(p-vec2(0.,e),tm))/(2.*e);
  float strength=(sea?.20:.14)*(1.+wind*.35);
  vec3 n=normalize(vec3(-dx*strength,-dy*strength,1.));
  float fres=pow(1.-clamp(n.z*(.32+.68*z),0.,1.),3.);
  vec3 farC=kind<.5?vec3(.27,.49,.66):kind<1.5?vec3(.29,.48,.62):vec3(.10,.38,.56);
  vec3 nearC=kind<.5?vec3(.06,.17,.20):kind<1.5?vec3(.10,.21,.22):vec3(.025,.19,.25);
  vec3 sky=vec3(.43,.64,.80);
  vec3 color=mix(farC,nearC,pow(z,.60));
  color=mix(color,sky,fres*.57);
  float lit=dot(n,normalize(vec3(-.42,-.56,.70)));
  float spec=pow(max(0.,dot(n,normalize(vec3(-.40,-.39,.83)))),22.);
  float micro=noise(p*vec2(11.,19.)+vec2(0.,tm*.23))-.5;
  color+=vec3(.19,.24,.25)*(lit-.66)+vec3(.13,.17,.17)*h;
  color+=vec3(.45,.47,.43)*spec*(.18+.15*z)*(1.-cloud*.55);
  color+=micro*.025*(.3+.7*z);
  if(beach){
   // The bank comes from the actual water mask, not a guessed screen line.
   vec4 sh=texture2D(shore,vec2(.5,uv.y));
   float bank=sh.r,hasBank=sh.g;
   float distance=(uv.x-bank)*res.x/res.y;
   float runup=.012*sin(clock*1.23+uv.y*15.)+.004*sin(clock*2.8+uv.y*38.);
   float foamEdge=distance-runup;
   float shallowness=1.-smoothstep(.005,.21,max(0.,distance));
   color=mix(color,vec3(.25,.40,.36),shallowness*.66);
   vec3 sand=mix(vec3(.54,.46,.34),vec3(.35,.31,.24),smoothstep(-.15,.0,distance));
   sand+=(noise(uv*res*.24)-.5)*.07+(noise(uv*res*.7)-.5)*.028;
   float water=smoothstep(-.012,.014,foamEdge);
   float foam=exp(-pow(foamEdge/(.009+.008*z),2.))*(.48+.52*noise(p*12.+tm*.3));
   float lace=exp(-pow((foamEdge-.027)/.012,2.))*smoothstep(.55,.78,noise(p*18.+vec2(tm*.24,0.)))*.55;
   color=mix(sand,color,water);color=mix(color,vec3(.87,.90,.86),clamp(foam+lace,0.,.86));
   // Replace the full sand/water transition below the original horizon.
   // Where no shore is present keep the exact existing mask.
   coverage=mix(coverage,1.,hasBank*smoothstep(0.,.012,uv.y-top));
  }
  color*=1.-night*.76;
  color=mix(color,color*vec3(1.18,.94,.74),clamp(dawn+dusk,0.,1.)*.6);
  color=mix(color,color*.86+vec3(.025),cloud*.35);
  gl_FragColor=vec4(clamp(color,0.,1.),coverage);
 }\x60;
 function r235Init(){
  if(r235GL)return true;if(r235Failed)return false;
  try{
   const gl=r235GLCanvas.getContext('webgl',{alpha:true,premultipliedAlpha:false,antialias:false,preserveDrawingBuffer:true});
   if(!gl)throw Error('WebGL unavailable');
   const shader=(type,source)=>{const sh=gl.createShader(type);gl.shaderSource(sh,source);gl.compileShader(sh);if(!gl.getShaderParameter(sh,gl.COMPILE_STATUS))throw Error(gl.getShaderInfoLog(sh));return sh;};
   const program=gl.createProgram();gl.attachShader(program,shader(gl.VERTEX_SHADER,r235Vertex));gl.attachShader(program,shader(gl.FRAGMENT_SHADER,r235Fragment));gl.linkProgram(program);if(!gl.getProgramParameter(program,gl.LINK_STATUS))throw Error(gl.getProgramInfoLog(program));
   gl.useProgram(program);const b=gl.createBuffer();gl.bindBuffer(gl.ARRAY_BUFFER,b);gl.bufferData(gl.ARRAY_BUFFER,new Float32Array([-1,-1,1,-1,-1,1,1,1]),gl.STATIC_DRAW);
   const attr=gl.getAttribLocation(program,'p');gl.enableVertexAttribArray(attr);gl.vertexAttribPointer(attr,2,gl.FLOAT,false,0,0);
   function tex(unit){const t=gl.createTexture();gl.activeTexture(gl.TEXTURE0+unit);gl.bindTexture(gl.TEXTURE_2D,t);gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.LINEAR);gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MAG_FILTER,gl.LINEAR);gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE);gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE);return t;}
   r235Mask=tex(0);r235Shore=tex(1);
   r235Uniforms=Object.fromEntries(['wet','shore','res','clock','top','bottom','kind','wind','night','cloud','dawn','dusk'].map(k=>[k,gl.getUniformLocation(program,k)]));
   gl.uniform1i(r235Uniforms.wet,0);gl.uniform1i(r235Uniforms.shore,1);
   r235GL=gl;r235Program=program;r235GLCanvas.addEventListener('webglcontextlost',e=>{e.preventDefault();r235GL=null;r235Failed=true;r235Mode='original-fallback';});
   return true;
  }catch(e){r235Failed=true;r235Mode='original-fallback';return false;}
 }
 function r234SurfaceWeather(weather){
  if(!r234WaterMaps.has(s.loc)||!ready||photoLocation(s.loc)?.src!==embeddedPhotoPack['l'+s.loc]?.src)return;
  if(!r235Init())return; // sharp original renderer on devices without WebGL
  const start=performance.now(),gl=r235GL,bounds=visualMask();if(!bounds)return;
  const a=W,b=H,key=[s.loc,a,b,maskRevision].join(':');
  if(r235Key!==key){
   r235Key=key;r235GLCanvas.width=a;r235GLCanvas.height=b;gl.viewport(0,0,a,b);gl.useProgram(r235Program);
   gl.activeTexture(gl.TEXTURE0);gl.bindTexture(gl.TEXTURE_2D,r235Mask);gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,gl.RGBA,gl.UNSIGNED_BYTE,mask);
   // A one-pixel texture encodes the mask's first water pixel per row.
   const pixels=weatherMaskPixels(),line=new Uint8Array(b*4);
   let last=0;
   for(let y=0;y<b;y++){let x=0;while(x<a&&pixels[(y*a+x)*4+3]<128)x++;const bank=x>0&&x<a*.97&&y>=bounds[0];last=bank?x/a:0;line[y*4]=Math.round(last*255);line[y*4+1]=bank?255:0;line[y*4+3]=255;}
   gl.activeTexture(gl.TEXTURE1);gl.bindTexture(gl.TEXTURE_2D,r235Shore);gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,1,b,0,gl.RGBA,gl.UNSIGNED_BYTE,line);
   gl.uniform2f(r235Uniforms.res,a,b);gl.uniform1f(r235Uniforms.top,bounds[0]/b);gl.uniform1f(r235Uniforms.bottom,bounds[1]/b);
  }
  const w=lightState(s.minutes).w,u=r235Uniforms;
  gl.uniform1f(u.clock,t);gl.uniform1f(u.kind,s.loc===10?0:s.loc===12?1:s.loc===19?2:3);
  for(const [k,v] of Object.entries({wind:weather.wind||0,night:w.night||0,cloud:weather.cloud||0,dawn:w.dawn||0,dusk:w.dusk||0}))gl.uniform1f(u[k],v);
  gl.drawArrays(gl.TRIANGLE_STRIP,0,4);
  ctx.save();ctx.globalAlpha=1;ctx.globalCompositeOperation='source-over';ctx.drawImage(r235GLCanvas,0,0);ctx.restore();
  r234Frames++;r234LastMap=s.loc;r234Cost=performance.now()-start;r235Mode='perspective-water';
 }
 function draw(dt=.04,withPlants=true){
  r234OriginalDraw(dt,withPlants);
  if(!document.hidden)r234SurfaceWeather(weatherState().w);
 }
""" .replace(r'\x60','\x60')+s[b:]
# Keep the test readback off the actual animation path.
old="r234SurfaceAudit:()=>wildlifeLab()?{map:r234LastMap,frames:r234Frames,cost:r234Cost,maps:[...r234WaterMaps],width:r234WaveCanvas.width,height:r234WaveCanvas.height,pixels:r234WaveCtx.getImageData(0,0,r234WaveCanvas.width,r234WaveCanvas.height).data}:null,"
new="r234SurfaceAudit:()=>{if(!wildlifeLab())return null;const width=r235GLCanvas.width,height=r235GLCanvas.height;const pixels=new Uint8Array(width*height*4);if(r235GL)r235GL.readPixels(0,0,width,height,r235GL.RGBA,r235GL.UNSIGNED_BYTE,pixels);return {map:r234LastMap,frames:r234Frames,cost:r234Cost,maps:[...r234WaterMaps],width,height,pixels,mode:r235Mode}},"
assert s.count(old)==1;s=s.replace(old,new,1)
p.write_text(s)
