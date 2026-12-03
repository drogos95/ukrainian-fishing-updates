"""Integrate positional wildlife prototypes, preserve LakeAudio, MenuMusic and original settings."""
from pathlib import Path
import hashlib,sys,re
src,out=map(Path,sys.argv[1:3])
raw=src.read_bytes()
assert hashlib.sha256(raw).hexdigest()=='b7bb3c04034b4cb87b70a3966fac5c61da8042509e2342fc2179a45b1e6f9020'
s=raw.decode()
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:120],s.count(a))
 s=s.replace(a,b,1)
core=Path('integration/r224-soundscape.js').read_text()
adapter=Path('integration/r224-wildlife-audio.js').read_text()
# Load before game scripts. No external assets/network required.
m=re.search(r'<script(?:\s[^>]*)?>',s,re.I)
assert m
s=s[:m.start()]+'<script>\n'+core+'\n'+adapter+'\n</script>\n'+s[m.start():]
edit('ac=new C();const master=gain(ac.destination,.75);','ac=new C();R224WildlifeAudio.bind(ac);const master=gain(ac.destination,.75);')
edit('Object.assign(q,{kind,model:wildlifeModels[kind],u,v,depth,height,heading,distance,size,frame});return q;',
     'Object.assign(q,{kind,model:wildlifeModels[kind],u,v,depth,height,heading,distance,size,frame});R224WildlifeAudio.observe(p,q,{active:!!s.started,hidden:document.hidden,volume:s.ambientVolume,menu:!!modal,loc:s.loc,now:performance.now()});return q;')
edit('s[k]=next;const value=Math.round(s[k]*100);','s[k]=next;if(k===\'ambientVolume\')R224WildlifeAudio.volume(next);const value=Math.round(s[k]*100);')
edit("document.addEventListener('visibilitychange',()=>{if(document.hidden)pauseMobile();else resumeMobile()});",
     "document.addEventListener('visibilitychange',()=>{if(document.hidden){R224WildlifeAudio.mute();pauseMobile()}else resumeMobile()});")
# Probe the very same renderer hook; no lab-only feature in the normal game.
edit('return {init,onSceneChanged,draw,wildlifeCastBlocked,wildlifeDebug,',
     "return {init,onSceneChanged,draw,wildlifeCastBlocked,wildlifeDebug,r224AudioProbe:(entity,kind,u,depth)=>wildlifeLab()?wildlifePose(entity,kind,u,.5,depth,0,0,wildlifeDistance(depth),1):null,")
out.write_text(s)
