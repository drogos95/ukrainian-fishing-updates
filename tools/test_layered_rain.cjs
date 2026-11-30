const assert=require('node:assert/strict');
const fs=require('node:fs');
async function verifyRain(page,locations,label,out){
 const rows=[];
 const saved=await page.evaluate(()=>{
  window.rainTestWeather=weatherState;
  return {loc:s.loc,minutes:s.minutes,clock:s.permitClock,graphics:s.graphics};
 });
 try{
  for(const loc of locations){
   const row=await page.evaluate(async loc=>{
    if(modal)closePanel();s.loc=loc;s.minutes=120;s.graphics='auto';
    weatherState=()=>({kind:'rain',w:{clear:0,cloud:0,rain:1,fog:0},label:'Дощ'});
    s.permitClock+=1;refreshScene();applyWeather();WaterFX.invalidate();await WaterFX.whenReady();
    const sleep=ms=>new Promise(r=>setTimeout(r,ms));
    for(let i=0;i<30&&WaterFX.debug().rainDepth.level<.80;i++)await sleep(120);
    const a=WaterFX.rainSnapshot();await sleep(150);const b=WaterFX.rainSnapshot(),d=WaterFX.debug().rainDepth;
    let changed=0,visible=0,wet=true;
    if(a.width===b.width&&a.height===b.height)for(let p=3;p<b.pixels.length;p+=4){
     if(b.pixels[p]>4)visible++;
     if(Math.abs(a.pixels[p]-b.pixels[p])>5)changed++;
    }
    for(const [x,y,rx,ry] of d.rings)for(const [dx,dy] of [[0,0],[-1,0],[1,0],[0,-1],[0,1]])if(!waterAt(x+dx*rx,y+dy*ry))wet=false;
    return {loc,level:d.level,counts:d.counts,rings:d.rings.length,wet,visible,changed,profile:WaterFX.debug().rainProfile};
   },loc);
   assert.ok(row.level>.75&&row.counts.every(n=>n>0)&&row.visible>40&&row.changed>20&&row.wet,JSON.stringify(row));
   if(row.profile)assert.deepEqual(row.profile,[{length:8,width:.70},{length:14,width:1.05},{length:23,width:1.50}]);
   rows.push(row);
  }
  assert.ok(rows.some(r=>r.rings>0),'No water impacts rendered');
  fs.mkdirSync(out,{recursive:true});
  await page.screenshot({path:out+'/'+label+'-rain-night.png'});
  await page.evaluate(()=>{s.minutes=720;s.permitClock+=1;applyLighting();applyWeather()});
  await page.waitForTimeout(400);
  await page.screenshot({path:out+'/'+label+'-rain-day.png'});
  await page.evaluate(()=>{weatherState=()=>({kind:'clear',w:{clear:1,cloud:0,rain:0,fog:0},label:'Ясно'});s.permitClock+=1;applyWeather()});
  await page.waitForFunction(()=>WaterFX.debug().rainDepth.level===0,undefined,{timeout:12000});
  assert.ok(await page.evaluate(()=>WaterFX.rainSnapshot().pixels.every((v,i)=>i%4!==3||v===0)),'Rain remains after clear weather');
  console.log('PASS',label,'three rain depth planes, moving pixels, wet-only impact rings and clear-weather fade',JSON.stringify(rows));
 }finally{
  await page.evaluate(saved=>{weatherState=window.rainTestWeather;delete window.rainTestWeather;s.loc=saved.loc;s.minutes=saved.minutes;s.permitClock=saved.clock;s.graphics=saved.graphics;refreshScene();applyWeather();render();WaterFX.invalidate()},saved);
 }
}
module.exports={verifyRain};
