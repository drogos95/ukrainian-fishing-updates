"""Animate foreground plants and downstream photo motion without synthetic ripples."""
def patch(source):
    def edit(old,new):
        nonlocal source
        assert source.count(old)==1, 'Unexpected directional animation anchor: '+old[:100]
        source=source.replace(old,new,1)
    edit("let maskKey='',maskBounds=null,maskPolyRef=null;",
         "let maskKey='',maskBounds=null,maskPolyRef=null;")
    # Moving source strips reset out of view through a short crossfade.
    # Both copies travel in the same direction; neither reverses.
    edit("const shift=Math.max(-10*ratio,Math.min(10*ratio,a*intensity*wave));ctx.drawImage(base,0,y,W,h,shift,y,W,h)",
         """if(parent===0||parent===2||parent===3){
          const f=riverFlow(y,t,parent,intensity);
          ctx.drawImage(base,0,y,W,h,f.x,y,W,h);
          if(f.blend>0){ctx.globalAlpha=f.blend;ctx.drawImage(base,0,y,W,h,f.next,y,W,h);ctx.globalAlpha=1}
        }else{
          const shift=Math.max(-10*ratio,Math.min(10*ratio,a*intensity*wave));
          ctx.drawImage(base,0,y,W,h,shift,y,W,h);
        }""")
    edit(" // horizontal amplitude, travel speed, secondary wave, dominant swell, by location",
         """// Each strip advects in the same direction. Crossfade to a second
// advancing copy before the repeat boundary, instead of reversing it.
function riverFlow(y,time,parent,strength){
  const depth=.45+.55*Math.max(0,Math.min(1,y/Math.max(1,H)));
  const span=(parent===3?14:parent===2?16:13)*ratio*depth;
  const speed=(parent===3?9:parent===2?7:5.5)*ratio*depth*Math.min(1.4,Math.max(.65,strength));
  const phase=((time*speed/span+y/Math.max(1,H)*.37)%1+1)%1;
  const x=span*(phase-.5),q=Math.max(0,(phase-.76)/.24);
  return {x,next:x-span,blend:q*q*(3-2*q),speed,span};
}
// A separate, conservative foreground vegetation layer. Use the native
// photo, not the shifted water image. No whole-scene transform.
let grassKey='',grassMask=null,grassLayer=null,grassBands=[],grassPixels=0,grassFrames=0,grassLast=-Infinity,grassBase='',grassFailed=false;
function layoutGrass(){
  const light=lightState(s.minutes).w,weights=[light.day,light.dawn,light.dusk,light.night];
  const frame=images.length===1?0:weights.indexOf(Math.max(...weights));
  const key=[s.loc,W,H,maskKey,frame].join(':');
  if(grassKey===key&&grassLayer)return;
  grassKey=key;grassBands=[];grassPixels=0;grassLast=-Infinity;grassBase='';grassFailed=false;
  grassMask=document.createElement('canvas');grassMask.width=W;grassMask.height=H;
  grassLayer=document.createElement('canvas');grassLayer.width=W;grassLayer.height=H;
  const g=grassMask.getContext('2d',{willReadFrequently:true});
  const sample=document.createElement('canvas');sample.width=W;sample.height=H;
  const sc=sample.getContext('2d',{willReadFrequently:true}),im=images[frame]||images[0];
  const k=Math.max(W/im.naturalWidth,H/im.naturalHeight),dw=im.naturalWidth*k,dh=im.naturalHeight*k;
  sc.drawImage(im,(W-dw)/2,(H-dh)/2,dw,dh);
  const rgb=sc.getImageData(0,0,W,H).data,water=mc.getImageData(0,0,W,H).data;
  const leaf=leafLayout&&leafMaskCanvas?.width===W&&leafMaskCanvas?.height===H&&leafLayout.startsWith(s.loc+':')?leafMaskCanvas.getContext('2d').getImageData(0,0,W,H).data:null;
  const maskData=g.createImageData(W,H);
  // Foreground only; leave sky, buildings, distant trees, rocks and
  // the actual water polygon untouched. Color-qualified pixels only.
  for(let y=Math.floor(H*.63);y<H;y++)for(let x=0;x<W;x++){
    const xx=x/W,yy=y/H;
    if(xx>.28&&xx<.72)continue;
    const p=(y*W+x)*4;
    if(water[p+3]>0||(leaf&&leaf[p+3]>12))continue;
    const r=rgb[p],gr=rgb[p+1],bl=rgb[p+2];
    const green=gr>12&&gr>r*.95&&gr>bl*1.22&&gr-bl>6;
    const straw=gr>18&&r>=gr*.9&&r<=gr*1.35&&gr>bl*1.30&&gr-bl>8;
    if(!green&&!straw)continue;
    const edge=Math.max(0,Math.min(1,Math.max(.28-xx,xx-.72)*22,(yy-.63)*12));
    if(edge<=0)continue;
    maskData.data[p]=maskData.data[p+1]=maskData.data[p+2]=255;
    maskData.data[p+3]=Math.round(220*edge);grassPixels++;
  }
  g.putImageData(maskData,0,0);
  const step=Math.max(9,Math.round(H/42)),wide=Math.max(20,Math.round(W/6));
  for(let y=Math.floor(H*.63);y<H;y+=step)for(let x=0;x<W;x+=wide){
    const w=Math.min(wide,W-x),h=Math.min(step,H-y);
    let minX=W,maxX=0,minY=H,maxY=0,n=0;
    for(let yy=y;yy<y+h;yy++)for(let xx=x;xx<x+w;xx++)if(maskData.data[(yy*W+xx)*4+3]>12){
      minX=Math.min(minX,xx);maxX=Math.max(maxX,xx+1);minY=Math.min(minY,yy);maxY=Math.max(maxY,yy+1);n++;
    }
    if(n>=5&&maxX>minX&&maxY>minY)grassBands.push([minX,minY,maxX-minX,maxY-minY]);
  }
}
function drawGrass(weather,mode){
  try{
    layoutGrass();
    if(!grassBands.length)return;
    const hz=mode==='eco'?12:mode==='high'?24:18;
    if(t-grassLast>=1/hz||grassBase!==baseKey){
      const c=grassLayer.getContext('2d');c.clearRect(0,0,W,H);
      const strength=Math.min(1.25,.85+weather.cloud*.16+weather.rain*.25);
      for(const [x,y,w,h] of grassBands){
        const px=(x+w*.5)/W,py=(y+h*.5)/H;
        const bend=Math.max(.12,Math.min(1,(1-py)*3.8));
        const dx=ratio*strength*bend*(1.45*Math.sin(t*1.65+px*8+py*5)+.45*Math.sin(t*2.9+px*17));
        const dy=ratio*strength*bend*.45*Math.sin(t*1.4+px*13);
        c.drawImage(base,Math.max(0,Math.min(W-w,x+dx)),Math.max(0,Math.min(H-h,y+dy)),w,h,x,y,w,h);
      }
      c.globalCompositeOperation='destination-in';c.drawImage(grassMask,0,0);c.globalCompositeOperation='source-over';
      grassLast=t;grassBase=baseKey;grassFrames++;
    }
    ctx.drawImage(grassLayer,0,0);
  }catch(err){if(!grassFailed)console.warn('Foreground vegetation rendering recovery',err);grassFailed=true;grassLayer=null}
}
 // horizontal amplitude, travel speed, secondary wave, dominant swell, by location""")
    edit("ctx.restore();drawLeaf(weather,mode)}","ctx.restore();drawLeaf(weather,mode);drawGrass(weather,mode)}")
    edit("naturalMotion:true,leafLayout","naturalMotion:true,leafLayout,directionalFlow:true,grassPixels,grassBands:grassBands.length,grassFrames,grassFailed")
    edit("leafSnapshot:()=>leafLayer?.getContext('2d').getImageData(0,0,W,H).data||null,",
         "leafSnapshot:()=>leafLayer?.getContext('2d').getImageData(0,0,W,H).data||null,grassSnapshot:()=>grassLayer?.getContext('2d').getImageData(0,0,W,H).data||null,flowSample:(y,time,parent,strength)=>riverFlow(y,time,parent,strength),")
    return source
