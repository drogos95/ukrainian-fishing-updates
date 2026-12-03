"""r225: replace stream-like lake/river loops; preserve sea and all other sounds."""
import array,base64,hashlib,json,math,random,re,sys
from pathlib import Path
p=Path(sys.argv[1]);s=p.read_text()
assert hashlib.sha256(p.read_bytes()).hexdigest()=='439b8d79bdabb09dcec315a587e7b933f3868666c2c22f2cd2df1cf18937b936'
m=re.search(r'const recordedSamples=(\{.*?\});\n const profiles=',s)
assert m
samples=json.loads(m.group(1))
before={k:hashlib.sha256(v['pcm'].encode()).hexdigest() for k,v in samples.items()}
# Use diffuse wave wash from the already licensed sea recording, not the narrow
# trickling Swale sample. Soft spectral filtering and overlapping offset layers
# remove distinct short splashes. River and lake are distinct 24-second beds.
src=array.array('h');src.frombytes(base64.b64decode(samples['sea']['pcm']))
rate=24000;assert samples['sea']['rate']==rate
n=rate*24
def rms(v):return math.sqrt(sum(x*x for x in v)/len(v))
def render(kind):
 rng=random.Random(225 if kind=='river' else 226)
 lake=kind=='lake';slow=0;fast=0;dc=0;noise=0;ndc=0
 a=1-math.exp(-2*math.pi*(480 if lake else 800)/rate)
 h=1-math.exp(-2*math.pi*105/rate)
 na=1-math.exp(-2*math.pi*(380 if lake else 560)/rate)
 nh=1-math.exp(-2*math.pi*120/rate)
 result=[]
 for i in range(n+rate):
  # Three decorrelated passes over a real recording; no repeating thin jet.
  raw=(src[i%len(src)]*.45+src[(i+43871)%len(src)]*.32+src[(i+94733)%len(src)]*.23)/32768
  fast+=a*(raw-fast);dc+=h*(fast-dc)
  w=rng.uniform(-1,1);noise+=na*(w-noise);ndc+=nh*(noise-ndc)
  t=i/rate
  if lake:
   env=.24+.25*(.5+.5*math.sin(2*math.pi*t/7.3+.7))**3+.24*(.5+.5*math.sin(2*math.pi*t/11.1+2))**4
  else:
   env=.79+.10*math.sin(2*math.pi*t/9.7)+.09*math.sin(2*math.pi*t/15.2+1.5)
  v=(fast-dc)*env*.80+(noise-ndc)*(.09 if lake else .13)*env
  # Soft saturation rejects droplets and narrow loud spikes.
  result.append(math.tanh(v*3)/3)
 # One-second continuous overlap: no fade to silence at the loop seam.
 k=rate
 vals=result[k:n]+[result[n+i]*(1-i/(k-1))+result[i]*i/(k-1) for i in range(k)]
 target=.045 if lake else .065
 gain=min(target/max(rms(vals),1e-9),4)
 pcm=array.array('h',(round(max(-.35,min(.35,v*gain))*32767) for v in vals))
 data={**samples['sea'],'rate':rate,'pcm':base64.b64encode(pcm.tobytes()).decode(),'credit':'Luftrum, Oceanwavescrushing.ogg (CC BY 3.0); adapted into diffuse '+kind+' ambience, filtered, layered, crossfaded and mixed with original generated noise','loop':True}
 metrics={'duration':len(pcm)/rate,'rms':rms(pcm)/32768,'peak':max(abs(x) for x in pcm)/32768,'seam':abs(pcm[-1]-pcm[0])/32768}
 assert metrics['duration']==24 and .01<metrics['rms']<=target+.001 and metrics['seam']<.05,metrics
 print('R225_WATER',kind,json.dumps(metrics))
 return data
samples['river']=render('river');samples['lake']=render('lake')
assert samples['river']['pcm']!=samples['lake']['pcm']
assert all(hashlib.sha256(samples[k]['pcm'].encode()).hexdigest()==v for k,v in before.items() if k not in ('lake','river'))
s=s[:m.start(1)]+json.dumps(samples,separators=(',',':'))+s[m.end(1):]
old='{lake:.24,river:.42,sea:.48}'
new='{lake:.055,river:.16,sea:.48}'
assert s.count(old)==1;s=s.replace(old,new,1)
# Keep credit correct for the adapted lake/river beds.
old='Морські хвилі: Luftrum, Oceanwavescrushing.ogg.'
assert s.count(old)==1
s=s.replace(old,'Водойми: Luftrum, Oceanwavescrushing.ogg.',1)
old='Обрізано, відфільтровано, нормалізовано, моно, плавний цикл.'
assert s.count(old)==1
s=s.replace(old,'Обрізано, відфільтровано, моно, плавний цикл; фон річок та озер адаптовано й доповнено синтезованим шумом.',1)
# Prevent an old fallback trickle from overlapping the new ambience: unchanged
# legacy gate and weather controls remain in place.
p.write_text(s)
