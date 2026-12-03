"""r231 candidate: a dedicated minimally processed calm river recording for Ros."""
import array,base64,hashlib,html,json,math,re,subprocess,sys,wave as wave_module
from pathlib import Path
p=Path(sys.argv[1]);s=p.read_text()
assert hashlib.sha256(p.read_bytes()).hexdigest()=='ddfe7ee21cbd5cd1344fd6c93144ba00f304f46309e71f555111784ab8755e48'
out=Path('/tmp/r231-ros');out.mkdir(exist_ok=True)
page='https://freesound.org/people/lascia/sounds/647904/'
markup=subprocess.check_output(['curl','--fail','--location','--retry','2','--max-time','40','--user-agent','Mozilla/5.0',page],text=True)
matches=re.findall(r'https://cdn\.freesound\.org/previews/647/647904_[0-9]+-(?:hq|lq)\.mp3',html.unescape(markup))
assert matches,'No publicly exposed audio preview'
url=next((u for u in matches if '-hq.mp3' in u),matches[0])
src=out/'source.mp3'
subprocess.run(['curl','--fail','--location','--retry','2','--max-time','60','-o',str(src),url],check=True)
rate=24000
raw=subprocess.check_output(['ffmpeg','-v','error','-ss','2','-i',str(src),'-t','56','-ac','1','-ar',str(rate),'-af','highpass=f=45','-f','s16le','-'])
pcm=array.array('h');pcm.frombytes(raw)
assert len(pcm)>=rate*55
k=rate*3
# Natural unmodified dynamics, no noise generator, no spectral shaping beyond
# sub-bass rumble removal. A single overlap makes the long loop continuous.
vals=list(pcm[k:-k])+[round(pcm[-k+i]*(1-i/(k-1))+pcm[i]*i/(k-1)) for i in range(k)]
rms=math.sqrt(sum(v*v for v in vals)/len(vals))/32768
peak=max(abs(v) for v in vals)/32768
assert rms>.001 and peak>0
gain=min(3,.07/rms,.8/peak)
values=array.array('h',(round(v*gain) for v in vals))
data=values.tobytes()
metrics=dict(seconds=len(values)/rate,rms=math.sqrt(sum(v*v for v in values)/len(values))/32768,seam=abs(values[-1]-values[0])/32768,sha256=hashlib.sha256(data).hexdigest(),source=page,preview=url,preview_sha256=hashlib.sha256(src.read_bytes()).hexdigest())
assert metrics['seconds']>=52 and metrics['seam']<.12
m=re.search(r'const recordedSamples=(\{.*?\});\n const profiles=',s);assert m
pack=json.loads(m.group(1));assert 'ros' not in pack
pack['ros']={'rate':rate,'pcm':base64.b64encode(data).decode(),'credit':'lascia; CC0 1.0; trimmed, mono, sub-bass filtered, crossfaded, gain adjusted','page':page,'license':'https://creativecommons.org/publicdomain/zero/1.0/','loop':True}
s=s[:m.start(1)]+json.dumps(pack,separators=(',',':'))+s[m.end(1):]
a='river:[470,.8],lake:[210,.4]'
assert s.count(a)==1
s=s.replace(a,'ros:[470,.8],'+a,1)
m=re.search(r'const r229Profiles=(\[.*?\]);',s);assert m
profiles=json.loads(m.group(1))
for i,base,wave in [(0,.037,.021),(5,.026,.018),(6,.055,.025),(7,.016,.012)]:
 assert profiles[i]['name'].startswith('Рось')
 profiles[i].update(bed='ros',base=base,wave=wave)
s=s[:m.start(1)]+json.dumps(profiles,ensure_ascii=False,separators=(',',':'))+s[m.end(1):]
a='<summary>Записи водойм та погоди</summary>'
assert s.count(a)==1
s=s.replace(a,a+'<small style="display:block;white-space:normal;overflow-wrap:anywhere">Рось: lascia — <a href="'+page+'" target="_blank" rel="noopener noreferrer">fiume.wav</a> · CC0 1.0. Запис тихої річки в Італії; моно, плавний цикл.</small>',1)
p.write_text(s)
Path('/tmp/r229-profiles.json').write_text(json.dumps(profiles,ensure_ascii=False))
with wave_module.open(str(out/'ros.wav'),'wb') as w:w.setnchannels(1);w.setsampwidth(2);w.setframerate(rate);w.writeframes(data)
(out/'source.json').write_text(json.dumps(metrics,ensure_ascii=False,indent=2))
src.unlink()
print('R231_REAL_ROS',json.dumps(metrics))
