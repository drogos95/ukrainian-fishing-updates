from pathlib import Path
import sys
s=Path(sys.argv[1]).read_text()
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:120],s.count(a));s=s.replace(a,b)
edit('castKey=0,retrieval=null,castSide=0;', 'castKey=0,retrieval=null,castSide=0,retrieveQueued=false;')
edit('function begin(){retrieval=null;', '''// r196: use the actual projected reel body, not the rod tip or midpoint.
 function reelPivot(){const g=rigGeometry;if(!g?.W)return .84;const button=Tackle3D.debug().route?.button;if(Number.isFinite(button?.[0]))return clamp(button[0]/g.W,0,1);const rr=$('rodReel')?.getBoundingClientRect(),sr=$('scene').getBoundingClientRect();if(rr?.width&&sr.width)return clamp((rr.left+rr.width/2-sr.left)/sr.width,0,1);const v=rotatePoint(...g.reelExit,g.angle);return clamp((g.base[0]+v[0])/g.W,0,1);}
 function begin(){retrieval=null;retrieveQueued=false;''')
edit('const g=rigGeometry,pivot=g?.W&&g.base&&g.tip?(g.base[0]+g.tip[0])/(2*g.W):.8375;', 'const pivot=reelPivot();')
edit('function interrupt(){finish()}', 'function interrupt(){retrieveQueued=false;finish()}')
edit("function retrieve(){if(!['wait','spin'].includes(phase)||magnetMode||casting(performance.now()))return;retrieval={start:performance.now(),mode:mode(),from:[x,y],loc:s.loc,dip:mode()==='float'?floatWaterPose(s.items.float,x,y,performance.now(),'wait',false).dip:0};}", '''// A cancel tap during the cast used to discard the rig before retrieval existed.
 function retrieve(){if(!['wait','spin'].includes(phase)||magnetMode)return true;const now=performance.now();if(casting(now)){retrieveQueued=true;notice='Завершуємо закидання, потім витягуємо снасть…';setGameNotice(notice);return false;}retrieveQueued=false;retrieval={start:now,mode:mode(),from:[x,y],loc:s.loc,dip:mode()==='float'?floatWaterPose(s.items.float,x,y,now,'wait',false).dip:0};return true;}
 function consumeRetrieve(now){if(!retrieveQueued||casting(now))return false;if(!['wait','spin'].includes(phase)||magnetMode){retrieveQueued=false;return false;}return retrieve();}''')
edit('return {begin,casting,finish,interrupt,retrieve,retrieveFrame,retrieveWind,', 'return {begin,casting,finish,interrupt,retrieve,consumeRetrieve,reelPivot,retrieveFrame,retrieveWind,')
edit("LabV7.retrieve();waterMode=null;idle('Вудку витягнуто.')", "if(!LabV7.retrieve())return;waterMode=null;idle('Вудку витягнуто.')")
edit('LabV7.camera(now);updateReel(now);if(feederCastAnim', "LabV7.camera(now);updateReel(now);if(LabV7.consumeRetrieve(now)){waterMode=null;idle('Вудку витягнуто.');requestAnimationFrame(tick);return;}if(feederCastAnim")
Path(sys.argv[2]).write_text(s)
