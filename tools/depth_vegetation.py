"""Photo-reviewed plant regions and perspective-dependent wind for all 20 scenes."""
import json
from ros_night_masks import source_value

ZONES=json.loads(r'''[[["leaf","mid",0.73,0.04,1,0.27],["leaf","far",0,0.13,0.74,0.29],["leaf","mid",0.31,0.15,0.72,0.29],["reed","near",0,0.6,0.23,0.98],["grass","near",0,0.84,0.88,1]],[["leaf","near",0,0,0.69,0.29],["leaf","far",0,0.27,0.66,0.375],["grass","near",0,0.83,0.22,1]],[["leaf","near",0,0,0.69,0.32],["leaf","far",0,0.34,1,0.425],["reed","near",0,0.54,0.32,0.87],["grass","near",0,0.9,0.25,1]],[["leaf","far",0.16,0.09,0.94,0.35],["leaf","mid",0,0.04,0.26,0.4],["leaf","mid",0.62,0.18,1,0.4]],[],[["leaf","near",0,0,1,0.25],["leaf","mid",0,0.13,0.25,0.48],["leaf","far",0.26,0.18,0.9,0.34],["reed","mid",0.28,0.25,1,0.44],["reed","near",0,0.39,0.26,0.83],["grass","near",0,0.66,0.34,0.91],["reed","near",0.54,0.87,0.91,1]],[["leaf","near",0,0,0.51,0.2],["leaf","mid",0,0.08,0.29,0.34],["leaf","far",0.32,0.02,1,0.25],["grass","near",0,0.64,0.22,0.88]],[["leaf","near",0,0,1,0.27],["leaf","mid",0,0.13,0.35,0.4],["leaf","mid",0.34,0.06,1,0.4]],[["reed","near",0,0.11,0.32,0.97],["reed","mid",0.04,0.24,0.66,0.45],["leaf","far",0.6,0.35,1,0.39]],[["leaf","far",0,0.252,1,0.276]],[["leaf","far",0,0.252,1,0.305]],[["leaf","near",0,0,0.5,0.42],["leaf","far",0.15,0.27,1,0.45],["reed","near",0,0.44,0.33,1]],[["leaf","far",0,0.346,0.42,0.405],["leaf","far",0.72,0.366,1,0.405]],[["leaf","near",0,0,0.86,0.35],["leaf","mid",0,0.16,1,0.49],["reed","mid",0.58,0.4,1,0.54],["reed","near",0,0.6,0.26,1],["grass","near",0,0.84,0.3,1]],[["leaf","far",0,0.04,0.78,0.3],["leaf","mid",0,0.16,1,0.4],["grass","far",0,0.37,0.54,0.412]],[["leaf","near",0,0,0.45,0.19],["leaf","far",0.26,0.13,0.87,0.39],["leaf","mid",0,0.17,0.37,0.41],["leaf","mid",0.79,0.16,1,0.4],["grass","near",0,0.81,0.15,1]],[["leaf","mid",0,0,1,0.4],["leaf","near",0,0,0.32,0.28],["leaf","mid",0.46,0.1,0.95,0.34]],[],[["leaf","mid",0,0.115,0.14,0.235]],[]]''')

JS=r"""
// Depth vegetation v5. The regions are manually reviewed in the original
// portrait photograph, not guessed from viewport height or a global hue mask.
const plantRegions=__ZONES__;
const plantDepth={near:1,mid:.43,far:.13};
let plantReview={location:-1,pixels:0,near:0,mid:0,far:0,leaf:0,reed:0,grass:0};
function nativePlants(){return photoLocation(s.loc)?.src===embeddedPhotoPack['l'+s.loc]?.src}
function plantUV(x,y){
 const k=Math.max(W/720,H/1280),dw=720*k,dh=1280*k;
 return [(x*W+(dw-W)/2)/dw,(y*H+(dh-H)/2)/dh];
}
function plantSmooth(q){q=Math.max(0,Math.min(1,q));return q*q*(3-2*q)}
function plantRegionWeight(z,x,y,pad=0){
 const [type,depth,l,t,r,b]=z;
 if(x<l-pad||x>r+pad||y<t-pad||y>b+pad)return 0;
 // A small taper avoids hard rectangular motion boundaries. Image edges
 // themselves need no mask taper; the deformation is independently pinned.
 const f=Math.min(.018,Math.max(.002,(r-l)*.22),Math.max(.002,(b-t)*.22));
 return plantSmooth(Math.min(l===0?1:(x-l+pad)/f,r===1?1:(r+pad-x)/f,t===0?1:(y-t+pad)/f,b===1?1:(b+pad-y)/f));
}
function plantPixel(x,y,r,g,b){
 let best=null,score=0;
 for(const z of plantRegions[s.loc]||[]){
  const q=plantRegionWeight(z,x,y);if(q<=0)continue;
  const [type,depth]=z;
  // A color gate within hand-reviewed plant-only regions rejects grey
  // stone, wood, sand and buildings. Far forest can appear muted or blue.
  const green=g>10&&g>=r*.94&&g>=b*1.05&&g-b>=4;
  const far=depth==='far'&&g>17&&g>=r*1.025&&g>=b*.92&&g-r>=3;
  const straw=type!=='leaf'&&g>22&&r>=g*.88&&r<=g*1.26&&g>b*1.34&&g-b>12;
  if(!green&&!far&&!straw)continue;
  const priority=q*(depth==='near'?1:depth==='mid'?.83:.68);
  if(priority>score){score=priority;best={type,depth,q}}
 }
 return best;
}
function depthPlantBend(x,y,time,weather){
 if(!nativePlants())return foliageBend(x,y,time,weather);
 const [u,v]=plantUV(x,y),edge=plantSmooth(Math.min(x*14,(1-x)*14,(1-y)*16));
 let sum=0,weights=0;
 for(const z of plantRegions[s.loc]||[]){
  const q=plantRegionWeight(z,u,v,.035);if(q<=0)continue;
  const [type,depth,l,t,r,b]=z,amp=plantDepth[depth];
  // Relative height within each region: roots of reeds/grass stay still,
  // upper ends bend farther. Canopy has slower branch and faster leaf motion.
  const height=Math.max(0,Math.min(1,(b-v)/Math.max(.025,b-t)));
  const strength=.72+.22*(weather.cloud||0)+.30*(weather.rain||0);
  const phase=time*.55-u*6.1+v*2.7+s.loc*.43;
  const gust=plantSmooth(.5+.5*Math.sin(phase));
  let d;
  if(type==='reed')d=height*height*(.32+2.75*gust+.47*Math.sin(time*1.12-u*13.2+v*4));
  else if(type==='grass')d=height*(.25+1.45*gust+.38*Math.sin(time*2.25-u*20+v*12));
  else d=1.22*Math.sin(time*.83-u*8.5+v*5)+.65*Math.sin(time*2.9-u*19.8+v*14.2);
  sum+=q*amp*d*strength;weights+=q;
 }
 return ratio*edge*sum/Math.max(1,weights);
}
"""
def patch(s):
    before={k:source_value(s,k)[1] for k in ('embeddedPhotoPack','waterVisualMasks','lightFrames','rosNightLightingMaps','reviewedWaterAnimationMasks')}
    a=s.index('function layoutGrass(){')
    b=s.index('function drawGrass(',a)
    old=s[a:b]
    # Keep legacy heuristic for user-imported photographs only. Replace the
    # native photo branch with reviewed regions and remove the centre exclusion.
    start=old.index('  const upperStart=')
    end=old.index('  g.putImageData(',start)
    new=r"""
  const upperStart=native?0:Math.floor(H*.63);
  const rawSpec=native?(s.loc===18?shallowSeaAnimationMask:reviewedWaterAnimationMasks[s.loc]):null;
  plantReview={location:s.loc,pixels:0,near:0,mid:0,far:0,leaf:0,reed:0,grass:0};
  for(let y=upperStart;y<H;y++)for(let x=0;x<W;x++){
   const xx=x/W,yy=y/H,p=(y*W+x)*4;
   if(water[p+3]>0||(leaf&&leaf[p+3]>12))continue;
   const r=rgb[p],gr=rgb[p+1],bl=rgb[p+2];
   let q=0;
   if(native){
    const pt=[(x+(dw-W)/2)/dw,(y+(dh-H)/2)/dh];
    // No reflected foliage, underwater stones, lily pads or water animation.
    if(rawSpec?.include.some(poly=>inside(pt,poly)))continue;
    const hit=plantPixel(pt[0],pt[1],r,gr,bl);
    if(!hit)continue;
    q=hit.q;plantReview[hit.type]++;plantReview[hit.depth]++;plantReview.pixels++;
   }else{
    if(xx>.28&&xx<.72)continue;
    const green=gr>12&&gr>r*.95&&gr>bl*1.22&&gr-bl>6;
    const straw=gr>18&&r>=gr*.9&&r<=gr*1.35&&gr>bl*1.30&&gr-bl>8;
    if(!green&&!straw)continue;
    q=Math.max(0,Math.min(1,Math.max(.28-xx,xx-.72)*22,(yy-.63)*12));
   }
   if(q<=0)continue;
   maskData.data[p]=maskData.data[p+1]=maskData.data[p+2]=255;
   maskData.data[p+3]=Math.round(220*q);grassPixels++;
  }
"""
    s=s[:a]+JS.replace('__ZONES__',json.dumps(ZONES,separators=(',',':')))+old[:start]+new+old[end:]+s[b:]
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1,('depth plants anchor',a[:100],s.count(a))
        s=s.replace(a,b,1)
    edit('  if((s.loc===18||s.loc===3)&&photoLocation(s.loc)?.src===embeddedPhotoPack["l"+s.loc]?.src){grassKey="";grassPixels=0;grassBands=[];grassLayer=null;grassFailed=false;return;}',
         '  // Previously excluded rocky scenes now use only their reviewed tree regions.')
    edit("field=isLeaf?leafBend:foliageBend;","field=isLeaf?leafBend:depthPlantBend;")
    # Clear cached vegetation immediately at a scene change, before decoding.
    # Audit location -1 means pending, never a successful empty mask.
    edit("syncLeaf(day);sourceKey=key;ready=false;",
         "syncLeaf(day);sourceKey=key;ready=false;grassKey='';grassBands=[];grassPixels=0;grassLayer=null;grassFailed=false;plantReview={location:-1,pixels:0,near:0,mid:0,far:0,leaf:0,reed:0,grass:0};clearFoliage();")
    # Rebuild the mask if layout failed before its audit counters were ready.
    edit("if(grassKey===key&&grassLayer)return;",
         "if(grassKey===key&&grassLayer&&plantReview.location===s.loc&&!grassFailed)return;")
    edit("leafBendAt:","plantReview:()=>({...plantReview,regions:(plantRegions[s.loc]||[]).map(z=>z.slice())}),plantDepthBendAt:(x,y,time,w)=>depthPlantBend(x,y,time,w),leafBendAt:")
    assert len(ZONES)==20 and all(source_value(s,k)[1]==v for k,v in before.items())
    print('DEPTH_PLANTS_V5_ORIGINALS_UNCHANGED',before)
    from vegetation_maintenance import patch as maintenance_patch
    return maintenance_patch(s)
