"""r233: reduce distinct nearby lapping impulses only in Svitiaz ambience."""
import array,base64,hashlib,json,math,re,sys,wave
from pathlib import Path
p=Path(sys.argv[1]);s=p.read_text()
assert hashlib.sha256(p.read_bytes()).hexdigest()=='583d5b9700e874c8cf7159708b76f3c782cd90b5fded7cf7416c520c07c50143'
m=re.search(r'const recordedSamples=(\{.*?\});\n const profiles=',s);assert m
pack=json.loads(m.group(1));before={k:dict(v) for k,v in pack.items()}
lake=pack['lake'];rate=lake['rate'];pcm=base64.b64decode(lake['pcm'])
assert hashlib.sha256(pcm).hexdigest()=='9211b68542fdb640e950e462e90c147890f0a92b4f59932e6b17c6afb5947d08'
a=array.array('h');a.frombytes(pcm)
n=len(a);assert rate==24000 and n==53*rate
# Work on 40 ms RMS envelopes, circularly, so that suppression has no
# discontinuity at the loop seam. Suppress isolated near-mic slap peaks
# without creating new splashes, fake reverb, or periodic modulation.
step=rate//25;N=n//step;assert N*step==n
rms=[math.sqrt(sum(x*x for x in a[i*step:(i+1)*step])/step) for i in range(N)]
ordered=sorted(rms);quant=lambda q:ordered[int((N-1)*q)]
floor=max(1,quant(.40));cap=max(2,floor*1.45)
# Smooth bidirectional envelope (120 ms attack, 480 ms release).
raw=[min(1,cap/max(1,x)) for x in rms]
env=[min(1,min(raw[(i+j)%N]+abs(j)/(12 if j<0 else 4) for j in range(-12,5))) for i in range(N)]
# Interpolate neighboring envelope points; retain the actual field waveform.
vals=array.array('h')
for i,x in enumerate(a):
 k,f=divmod(i,step);t=f/step;g=env[k]*(1-t)+env[(k+1)%N]*t
 vals.append(round(x*g))
# Match a soft distant-water level rather than normalizing individual slaps.
old_rms=math.sqrt(sum(x*x for x in a)/n);new_rms=math.sqrt(sum(x*x for x in vals)/n)
gain=min(1.5,old_rms*.65/max(new_rms,1))
vals=array.array('h',(round(x*gain) for x in vals))
data=vals.tobytes();after=[math.sqrt(sum(x*x for x in vals[i*step:(i+1)*step])/step) for i in range(N)]
def stats(z):
 q=sorted(z);return {'p40':q[int(.4*(N-1))],'p95':q[int(.95*(N-1))],'max':max(z),'maxToMedian':max(z)/max(1,q[N//2])}
b,c=stats(rms),stats(after)
assert c['maxToMedian']<b['maxToMedian']*.85,(b,c)
assert max(abs(x) for x in vals)<max(abs(x) for x in a)
assert abs(vals[-1]-vals[0])<32768*.08
lake['pcm']=base64.b64encode(data).decode()
lake['credit']+='; transient attenuation for distant calm lake ambience'
assert all(pack[k]==v for k,v in before.items() if k!='lake')
s=s[:m.start(1)]+json.dumps(pack,separators=(',',':'))+s[m.end(1):]
m=re.search(r'const r229Profiles=(\[.*?\]);',s);assert m
profiles=json.loads(m.group(1));old=[dict(x) for x in profiles]
for i in [1,8,9,10]:
 assert profiles[i]['name'].startswith('Світязь') and profiles[i]['bed']=='lake'
 profiles[i]['base']*=.78
 profiles[i]['wave']*=.45
assert all(profiles[i]==old[i] for i in range(20) if i not in [1,8,9,10])
s=s[:m.start(1)]+json.dumps(profiles,ensure_ascii=False,separators=(',',':'))+s[m.end(1):]
# Main title screen only; all submenus and in-game panels remain silent.
old="function isHome(){return !sessionEnded&&!document.hidden&&(getComputedStyle(intro).display!=='none'||modal==='menu'||(!!homeOrigin&&!!modal))}"
new="function isHome(){return !sessionEnded&&!document.hidden&&!modal&&getComputedStyle(intro).display!=='none'}"
assert s.count(old)==1
s=s.replace(old,new,1)
p.write_text(s)
out=Path('/tmp/r233-lake');out.mkdir(exist_ok=True)
with wave.open(str(out/'lake.wav'),'wb') as w:w.setnchannels(1);w.setsampwidth(2);w.setframerate(rate);w.writeframes(data)
report={'before':b,'after':c,'seconds':n/rate,'pcmsha':hashlib.sha256(data).hexdigest(),'source':lake['page'],'profiles':profiles,'otherRecordingsUnchanged':True}
(out/'report.json').write_text(json.dumps(report,ensure_ascii=False,indent=2))
print('R233_LAKE_TRANSIENTS',json.dumps({k:v for k,v in report.items() if k!='profiles'},ensure_ascii=False))
Path('/tmp/r229-profiles.json').write_text(json.dumps(profiles,ensure_ascii=False))
