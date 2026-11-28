"""Reduce hot-path allocation and repeated raster work; keep game timing and saves."""
def patch(s):
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1, 'Missing optimization anchor: '+a[:100]
        s=s.replace(a,b,1)
    edit("function drawRiverStrip(y,h,parent,strength){", """let riverColumnsKey='',riverColumns=[];
function drawRiverStrip(y,h,parent,strength){""")
    edit("""  const count=Math.max(8,Math.ceil(W/Math.max(8,13*ratio)));
  const edge=x=>Math.max(0,Math.min(W,x-riverFlow(x,y+h*.5,t,parent,strength).dx));
  let x=0,sx=edge(0);
  // Shared source and destination boundaries: no gaps or tile resets.
  for(let j=1;j<=count;j++){
    const next=j===count?W:Math.round(W*j/count),sn=edge(next);
    if(next>x&&sn>sx)ctx.drawImage(base,sx,y,sn-sx,h,x,y,next-x,h);
    x=next;sx=sn;
  }""","""  const count=Math.max(8,Math.ceil(W/Math.max(8,13*ratio)));
  const key=W+':'+count;
  if(riverColumnsKey!==key){
    riverColumnsKey=key;riverColumns=Array.from({length:count+1},(_,j)=>j===count?W:Math.round(W*j/count));
  }
  const cy=y+h*.5,depth=.45+.55*Math.max(0,Math.min(1,cy/Math.max(1,H)));
  const speed=(parent===3?23:parent===2?18:15)*ratio*depth;
  const length=(parent===3?58:parent===2?77:86)*ratio*depth;
  const amp=(parent===3?2.5:parent===2?2.9:2.25)*ratio*depth*Math.min(1.35,Math.max(.8,strength));
  const f=2*Math.PI/Math.max(1,length),offset=cy/Math.max(1,ratio)*.055-t*speed*f;
  // Same continuous harmonics; reuse row constants instead of constructing
  // a riverFlow result object and repeating all divisions for each tile.
  let x=0,phase=offset,sx=Math.max(0,Math.min(W,-amp*(.77*Math.sin(phase)+.23*Math.sin(phase*2+.7))));
  for(let j=1;j<=count;j++){
    const next=riverColumns[j];phase=next*f+offset;
    const sn=Math.max(0,Math.min(W,next-amp*(.77*Math.sin(phase)+.23*Math.sin(phase*2+.7))));
    if(next>x&&sn>sx)ctx.drawImage(base,sx,y,sn-sx,h,x,y,next-x,h);
    x=next;sx=sn;
  }""")
    edit("let wave=Math.sin(k1+a1)+secondary*Math.sin(k2-a2);if(parent===3)wave+=.10*Math.sin(k3-a3);if(parent===4)wave+=swell*Math.sin(k4-a4);if(parent===0||parent===2||parent===3){", "if(river){")
    edit("const shift=Math.max(-10*ratio,Math.min(10*ratio,a*intensity*wave));", "let wave=Math.sin(k1+a1)+secondary*Math.sin(k2-a2);if(parent===4)wave+=swell*Math.sin(k4-a4);const shift=Math.max(-10*ratio,Math.min(10*ratio,a*intensity*wave));")
    # Quality changes previously rebuilt four canvases and two pixel masks
    # after just one noisy sampling window. Require sustained load and avoid
    # full allocation while a fish is biting or being retrieved.
    edit("if(slowWindows>=1){next=Math.max(.52,qualityFactor-.12);slowWindows=fastWindows=0}else if(fastWindows>=3){next=Math.min(1,qualityFactor+.08);fastWindows=0}if(next!==qualityFactor){qualityFactor=next;waterDirty=true}", "if(slowWindows>=2){next=Math.max(.52,qualityFactor-.12);slowWindows=fastWindows=0}else if(fastWindows>=5){next=Math.min(1,qualityFactor+.08);fastWindows=0}if(next!==qualityFactor&&phase!=='bite'&&phase!=='fight'&&phase!=='spin'&&phase!=='magnet'){qualityFactor=next;waterDirty=true}")
    # Reuse the foreground buffers when a light transition changes the mask.
    edit("leafMaskCanvas=document.createElement('canvas');leafMaskCanvas.width=W;leafMaskCanvas.height=H;\n  leafLayer=document.createElement('canvas');leafLayer.width=W;leafLayer.height=H;", "leafMaskCanvas??=document.createElement('canvas');leafLayer??=document.createElement('canvas');for(const c of [leafMaskCanvas,leafLayer]){if(c.width!==W)c.width=W;if(c.height!==H)c.height=H}leafMaskCanvas.getContext('2d',{willReadFrequently:true}).clearRect(0,0,W,H);")
    edit("grassMask=document.createElement('canvas');grassMask.width=W;grassMask.height=H;\n  grassLayer=document.createElement('canvas');grassLayer.width=W;grassLayer.height=H;", "grassMask??=document.createElement('canvas');grassLayer??=document.createElement('canvas');for(const c of [grassMask,grassLayer]){if(c.width!==W)c.width=W;if(c.height!==H)c.height=H}")
    # Duplicate location thumbnails accumulated when markup was unchanged.
    edit("applyPanelMarkup(p,modal==='catch'||modal==='artifactResult'?html:", "const markupChanged=applyPanelMarkup(p,modal==='catch'||modal==='artifactResult'?html:")
    edit("if(modal==='loc'||modal==='rosSpots'){p.querySelectorAll('[data-location]')", "if(markupChanged&&(modal==='loc'||modal==='rosSpots')){p.querySelectorAll('[data-location]')")
    edit("pic.src=src;el.prepend(pic);","pic.src=menuImage(src);el.prepend(pic);")
    # Achievement progress has just been evaluated by persistAchievementUnlocks.
    # Check its recorded result, not every expensive achievement a second time.
    edit("if(s.achievementClaims.includes(i)||achievementProgress(i)>=achievementCatalog[i][2]){achievementToastSeen.add(i);", "if(claims.has(i)||unlocked.has(i)){achievementToastSeen.add(i);")
    edit("if(achievementToastSeen.size===achievementCatalog.length)return;for(let i=0;i<achievementCatalog.length;i++){", "if(achievementToastSeen.size===achievementCatalog.length)return;const claims=new Set(s.achievementClaims),unlocked=new Set(s.achievementUnlocked);for(let i=0;i<achievementCatalog.length;i++){")
    # Redundant DOM mutations in the animated rig; identical positions stay intact.
    edit("if(!active){thread.setAttribute('d',rodLinePath(rigGeometry).d);", "if(!active){setChangedAttr(thread,'d',rodLinePath(rigGeometry).d);")
    edit("line.setAttribute('viewBox',", "setChangedAttr(line,'viewBox',")
    # Marker for the benchmark and future releases.
    return s.replace("let riverColumnsKey=", "/* Frame pacing audit 0.40.60 */\nlet riverColumnsKey=",1)
