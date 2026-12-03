from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text()
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:120],s.count(a))
 s=s.replace(a,b,1)
edit("if(window.__fishingDirectGPU!==true||window.__fishingCanvasOnly===true||r245PlantFault[kind])","if(window.__fishingDirectGPU!==true||window.__r245PlantGPU!==true||window.__fishingCanvasOnly===true||r245PlantFault[kind])")
edit("window.__fishingDirectGPU=false;\n const b=document.createElement('button');","window.__fishingDirectGPU=false;window.__r245PlantGPU=false;\n let rendererMode=0;\n const b=document.createElement('button');")
start=s.index(" function label(){const state=typeof WaterFX")
end=s.index(" document.body.appendChild(b);label();",start)
s=s[:start]+""" function label(){
  const state=typeof WaterFX!=='undefined'?WaterFX.r243GPUStatus?.():null;
  const plants=typeof WaterFX!=='undefined'?WaterFX.r245PlantStatus?.():null;
  const name=rendererMode===0?'Canvas 2D':rendererMode===1?'WebGL: вода':'WebGL: вода + рослини';
  const fault=rendererMode>0&&(state?.failed?state.reason:rendererMode===2&&(plants?.leaf.fault||plants?.grass.fault));
  const actual=rendererMode===0?'':fault?' [резерв]':!state?.active?' [очік.]':rendererMode===2?' ['+(plants?.leaf.active?'Л':'')+(plants?.grass.active?'Т':'')+']':' [GPU]';
  b.textContent=name+actual+' · '+fps+' FPS';
  b.title=fault?String(fault):'Натисніть для зміни режиму';
 }
 b.addEventListener('click',e=>{e.stopPropagation();rendererMode=(rendererMode+1)%3;window.__fishingDirectGPU=rendererMode>0;window.__r245PlantGPU=rendererMode===2;try{WaterFX.r245PlantInvalidate();WaterFX.invalidate()}catch{}label()});
"""+s[end:]
p.write_text(s)
