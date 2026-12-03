"""r224 field recordings: verified CC0 sources, mono PCM for offline Web Audio.
Run after stage 2 integration. No runtime downloads or new audio context.
"""
import base64,hashlib,json,subprocess,sys
from pathlib import Path
p=Path(sys.argv[1]);s=p.read_text()
out=Path('/tmp/r224-stage3-audit');out.mkdir(exist_ok=True)
sources=[
 dict(name='songbird',file='bird.flac',url='https://upload.wikimedia.org/wikipedia/commons/6/6b/Common_blackbird_singing_denoised.flac',sha1='d96cad234eacb1888658a29a85791a7edf664f7f',credit='tinga / Freesound 189522, CC0 1.0',page='https://freesound.org/people/tinga/sounds/189522/'),
 dict(name='frog',file='frog.ogv',url='https://upload.wikimedia.org/wikipedia/commons/2/20/Rana_temporaria_-_Grasfrosch_rufend.ogv',sha1='5b755166a5e9eba4947bb2a77cb43e1e63bb00ca',credit='5snake5 / Wikimedia Commons, CC0 1.0',page='https://commons.wikimedia.org/wiki/File:Rana_temporaria_-_Grasfrosch_rufend.ogv')
]
pack={}
for source in sources:
 f=out/source['file']
 subprocess.run(['curl','--fail','--location','--retry','2','--max-time','90','--user-agent','UkrainianFishingAudioBuild/1.0 (github.com/drogos95/ukrainian-fishing-updates)','-o',str(f),source['url']],check=True)
 assert hashlib.sha1(f.read_bytes()).hexdigest()==source['sha1'],source['name']
 pcm=subprocess.check_output(['ffmpeg','-v','error','-i',str(f),'-vn','-t','4.2','-ac','1','-ar','24000','-af','highpass=f=100,afade=t=in:d=0.025,afade=t=out:st=3.9:d=0.3','-f','s16le','-'])
 assert 48000<=len(pcm)<=220000 and len(pcm)%2==0
 import array,math
 samples=array.array('h');samples.frombytes(pcm)
 peak=max(abs(v) for v in samples);assert peak>250,(source['name'],peak)
 gain=min(4,18000/peak)
 samples=array.array('h',(round(v*gain) for v in samples))
 data=samples.tobytes()
 pack[source['name']]={'rate':24000,'pcm':base64.b64encode(data).decode(),'credit':source['credit'],'page':source['page']}
 source.update(bytes=len(data),duration=len(data)/48000,peak=peak,sha256=hashlib.sha256(data).hexdigest())
 f.unlink()
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:120],s.count(a))
 s=s.replace(a,b,1)
edit('const profiles={','const recordedSamples='+json.dumps(pack,separators=(',',':'))+';\n const profiles={songbird:[2100,.24],')
edit("const [freq,dur]=profiles[name],rate=ctx.sampleRate,", """if(!loop&&recordedSamples[name]){
   const sample=recordedSamples[name],raw=atob(sample.pcm),frames=raw.length/2,b=ctx.createBuffer(1,frames,sample.rate),d=b.getChannelData(0);
   for(let i=0;i<frames;i++){let v=raw.charCodeAt(i*2)|(raw.charCodeAt(i*2+1)<<8);d[i]=(v>=32768?v-65536:v)/32768;}
   buffers.set(key,b);return b;
  }
  const [freq,dur]=profiles[name],rate=ctx.sampleRate,""")
edit("const types={songbird:'bird',","const types={songbird:'songbird',")
edit("bufferCount:buffers.size,volume:{...volume}","bufferCount:buffers.size,recorded:[...buffers.keys()].filter(k=>recordedSamples[k.split(':')[0]]),volume:{...volume}")
p.write_text(s)
(out/'sources.json').write_text(json.dumps(sources,ensure_ascii=False,indent=2))
print('FIELD_AUDIO_SOURCES',json.dumps(sources,ensure_ascii=False))
