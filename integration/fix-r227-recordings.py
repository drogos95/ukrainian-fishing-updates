"""r227: replace artificial wildlife voices with distinct real field recordings."""
import array,base64,hashlib,json,math,re,subprocess,sys,urllib.parse,wave,html
from pathlib import Path
p=Path(sys.argv[1]);s=p.read_text()
assert hashlib.sha256(p.read_bytes()).hexdigest()=='9da341ee24e5f174f0f7255b3967ad1bfb7a78b06df0b5db07cbcb676e103c39'
out=Path('/tmp/r227-recordings');out.mkdir(exist_ok=True)
sources=[
 dict(name='duck',file='Ducks_snatching.ogg',sha1='352ed7cc239838ca34639fc7f416e71092335d2e',author='Bert76',license='CC0 1.0',lic='https://creativecommons.org/publicdomain/zero/1.0/',dur=2.3,hp=180),
 dict(name='frog',file='Marsh_frog_(Pelophylax_ridibundus)_call.ogg',sha1='49294b84fc88ebb3621bd9fba940354a459c6112',author='Llivermore',license='CC BY-SA 4.0',lic='https://creativecommons.org/licenses/by-sa/4.0/',dur=1.8,hp=160),
 dict(name='gull',file='XC707075_-_European_Herring_Gull_-_Larus_argentatus.mp3',sha1='ce240bd56d8930b07729d0f4324548bd10967e88',author='Sonothèque ADVL',license='CC0 1.0',lic='https://creativecommons.org/publicdomain/zero/1.0/',dur=2.5,hp=200),
 dict(name='bird',file='BarnSwallows.ogg',sha1='1c7e5e962281cd0a842fa67b41446ed5f6f32b33',author='Justin Wasack',license='CC BY 3.0',lic='https://creativecommons.org/licenses/by/3.0/',dur=2.0,hp=400),
]
m=re.search(r'const recordedSamples=(\{.*?\});\n const profiles=',s);assert m
pack=json.loads(m.group(1));before={k:v['pcm'] for k,v in pack.items()}
for a in sources:
 name=a['file'];md=hashlib.md5(name.encode()).hexdigest();encoded=urllib.parse.quote(name)
 url=f'https://upload.wikimedia.org/wikipedia/commons/{md[0]}/{md[:2]}/{encoded}'
 page='https://commons.wikimedia.org/wiki/File:'+encoded
 f=out/(a['name']+'.source')
 subprocess.run(['curl','--fail','--location','--retry','2','--max-time','90','--user-agent','UkrainianFishingAudioBuild/1.0 (github.com/drogos95/ukrainian-fishing-updates)','-o',str(f),url],check=True)
 assert hashlib.sha1(f.read_bytes()).hexdigest()==a['sha1'],name
 raw=subprocess.check_output(['ffmpeg','-v','error','-i',str(f),'-map','0:a:0','-vn','-ac','1','-ar','24000','-af',f"highpass=f={a['hp']},lowpass=f=9000",'-f','s16le','-'])
 pcm=array.array('h');pcm.frombytes(raw)
 # Select one short, clear phrase based on energy, not a whole chorus.
 # Prefer the earliest loud call; avoid cutting the first syllable.
 rate=24000;window=int(rate*a['dur']);hop=rate//10
 assert len(pcm)>=window
 prefix=[0]
 for v in pcm:prefix.append(prefix[-1]+v*v)
 candidates=[(prefix[i+window]-prefix[i],i) for i in range(0,len(pcm)-window+1,hop)]
 maxenergy=max(e for e,i in candidates)
 start=next(i for e,i in candidates if e>=maxenergy*.84)
 segment=pcm[start:start+window];peak=max(abs(v) for v in segment);assert peak>100,(name,peak)
 gain=min(5,21000/peak);fade=int(rate*.035);tail=int(rate*.12)
 values=array.array('h',(round(v*gain*min(1,i/fade,(len(segment)-1-i)/tail)) for i,v in enumerate(segment)))
 rms=math.sqrt(sum(v*v for v in values)/len(values))/32768
 assert rms>.008,(name,rms)
 pack[a['name']]={'rate':rate,'pcm':base64.b64encode(values.tobytes()).decode(),'credit':a['author']+'; '+a['license']+'; trimmed, filtered, mono and level adjusted','page':page,'license':a['lic']}
 # Individual adapted audio remains under the original license and is exported
 # separately alongside source credits; the rest of the game is unchanged.
 with wave.open(str(out/(a['name']+'.wav')),'wb') as w:w.setnchannels(1);w.setsampwidth(2);w.setframerate(rate);w.writeframes(values.tobytes())
 a.update(page=page,start=start/rate,rms=rms,pcmsha=hashlib.sha256(values.tobytes()).hexdigest());f.unlink()
 print('R227_REAL_SAMPLE',json.dumps(a,ensure_ascii=False))
# Use the public playback preview of the CC0 dragonfly recording if available.
# No login, authentication bypass, or fabricated sample URL.
try:
 page='https://freesound.org/people/antoineopeng/sounds/447319/'
 markup=subprocess.check_output(['curl','--fail','--location','--max-time','20','--user-agent','Mozilla/5.0',page],text=True)
 matches=re.findall(r'https://cdn\.freesound\.org/previews/447/447319_[0-9]+-(?:hq|lq)\.mp3',html.unescape(markup))
 if not matches:raise ValueError('No public preview URL exposed')
 url=next((u for u in matches if '-hq.mp3' in u),matches[0])
 f=out/'insect.source'
 subprocess.run(['curl','--fail','--location','--max-time','30','-o',str(f),url],check=True)
 raw=subprocess.check_output(['ffmpeg','-v','error','-i',str(f),'-vn','-ac','1','-ar','24000','-af','highpass=f=100,lowpass=f=6500','-f','s16le','-'])
 pcm=array.array('h');pcm.frombytes(raw);window=24000;hop=2400
 assert len(pcm)>=window
 start=max(range(0,len(pcm)-window+1,hop),key=lambda i:sum(v*v for v in pcm[i:i+window]))
 seg=pcm[start:start+window];peak=max(abs(v) for v in seg);assert peak>100
 gain=min(4,16000/peak)
 vals=array.array('h',(round(v*gain*min(1,i/1200,(window-1-i)/2400)) for i,v in enumerate(seg)))
 pack['insect']={'rate':24000,'pcm':base64.b64encode(vals.tobytes()).decode(),'credit':'antoineopeng; CC0 1.0; trimmed, filtered, mono and level adjusted','page':page,'license':'https://creativecommons.org/publicdomain/zero/1.0/'}
 with wave.open(str(out/'insect.wav'),'wb') as w:w.setnchannels(1);w.setsampwidth(2);w.setframerate(24000);w.writeframes(vals.tobytes())
 sources.append(dict(name='insect',author='antoineopeng',license='CC0 1.0',lic='https://creativecommons.org/publicdomain/zero/1.0/',page=page,start=start/24000,pcmsha=hashlib.sha256(vals.tobytes()).hexdigest()))
 f.unlink()
 print('R227_DRAGONFLY_REAL',url)
except (subprocess.SubprocessError,ValueError,AssertionError) as e:
 print('R227_DRAGONFLY_FALLBACK',str(e))
# Keep existing real blackbird recording, other ambient and tackle unchanged.
assert all(pack[k]['pcm']==v for k,v in before.items() if k not in ('duck','frog','gull','bird'))
assert len({pack[k]['pcm'] for k in ('duck','frog','gull','bird','songbird')})==5
# Dragonfly wings are almost inaudible at normal viewing distance. Remove the
# old artificial high-pitched tone; use short broadband flutter only at close range.
old="if(name==='bird'||name==='frog'||name==='insect'){"
assert s.count(old)==1
s=s.replace(old,"if(name==='bird'||name==='frog'){",1)
old="if(name==='gull'){"
assert s.count(old)==1
s=s.replace(old,"if(name==='insect'){x=(w-low)*(.25+.75*Math.sin(t*2*Math.PI*34)**2)*.09;}\n   "+old,1)
# Recompute span because replacement of synthesis code may change offsets.
m=re.search(r'const recordedSamples=(\{.*?\});\n const profiles=',s)
s=s[:m.start(1)]+json.dumps(pack,separators=(',',':'))+s[m.end(1):]
old='level=levels[kind];'
assert s.count(old)==1
s=s.replace(old,"level=levels[kind]*(kind==='dragonfly'?Math.max(.025,1-Math.max(0,pose.distance-2)/10):1);",1)
# Add compact expandable credits, with source + original license for each track.
credits='<details style="max-width:100%;min-width:0;white-space:normal;overflow-wrap:anywhere"><summary>Записи голосів живності</summary>'
for a in sources:
 credits+=f'<small style="display:block;white-space:normal;overflow-wrap:anywhere">{html.escape(a["author"])} — <a href="{a["page"]}" target="_blank" rel="noopener noreferrer">запис</a> · <a href="{a["lic"]}" target="_blank" rel="noopener noreferrer">{a["license"]}</a>. Обрізано, фільтровано, моно, гучність змінено.</small>'
credits+='</details>'
old='Усі звуки працюють офлайн.</small>'
assert s.count(old)==1
s=s.replace(old,old+credits,1)
p.write_text(s)
(out/'sources.json').write_text(json.dumps(sources,ensure_ascii=False,indent=2))
(out/'LICENSES.txt').write_text('\n'.join(f"{a['name']}.wav — {a['author']}; {a['page']}; {a['license']} {a['lic']}; trimmed, filtered, mono and level adjusted. Adapted audio under its indicated license." for a in sources))
