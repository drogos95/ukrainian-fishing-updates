"""r229: restrained per-location ambience, using existing field recordings."""
import hashlib,re,json,sys
from pathlib import Path
p=Path(sys.argv[1]);s=p.read_text()
assert hashlib.sha256(p.read_bytes()).hexdigest()=='68728fbd62607c3c9e90e546bd31822c8ae8bcab043153c31150c49d8b9feded'
# Rows: exact scene id, name, recording bed, base gain, wind-wave gain,
# wind gain multiplier, reed multiplier. Artistic estimates of the depicted
# shoreline, not measured noise levels for real-world sites.
rows=[
 ('Рось · Біла Церква','lake',.028,.035,.65,.65),
 ('Світязь · Волинь','lake',.035,.075,.78,0),
 ('Дніпро','lake',.065,.090,.88,.45),
 ('Прут · Яремче','river',.145,.025,.75,0),
 ('Одеса · Чорне море','sea',.210,.140,.95,0),
 ('Рось · Очерети','lake',.019,.024,.55,1.0),
 ('Рось · Кам’янистий берег','river',.045,.015,.68,0),
 ('Рось · Глибока заводь','lake',.012,.022,.52,0),
 ('Світязь · Очеретяна затока','lake',.020,.035,.65,1.0),
 ('Світязь · Прозора мілина','lake',.030,.062,.78,0),
 ('Світязь · Озерна глибина','lake',.042,.105,.95,0),
 ('Дніпро · Затока з лататтям','lake',.026,.045,.64,.40),
 ('Дніпро · Велике русло','lake',.085,.105,1.0,0),
 ('Дніпро · Тиха заводь','lake',.017,.030,.58,.92),
 ('Прут · Галькова мілина','river',.125,.020,.75,0),
 ('Прут · Вигин річки','river',.100,.023,.64,0),
 ('Прут · Глибоке плесо','river',.065,.018,.62,0),
 ('Одеса · Біля молу','sea',.255,.130,.84,0),
 ('Одеса · Прибережна мілина','sea',.145,.115,.85,0),
 ('Одеса · Відкрите море','sea',.185,.175,1.0,0),
]
profiles=[dict(name=n,bed=bed,base=b,wave=w,wind=wi,reed=re) for n,bed,b,w,wi,re in rows]
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:150],s.count(a))
 s=s.replace(a,b,1)
# Keep parent-water classification for the existing gameplay and debug;
# the ambience source can instead be quiet shore wash for calm river reaches.
edit("let ambientState=null;\n function sync(env){",
"const r229Profiles="+json.dumps(profiles,ensure_ascii=False,separators=(',',':'))+";\n let ambientState=null;\n function sync(env){")
edit("function ambient({water='lake',wind=0,rain=0,reeds=0,active=true,gainScale=1}={})",
"function ambient({water='lake',wind=0,rain=0,reeds=0,active=true,gainScale=1,profile=null}={})")
edit("const wanted=active?{[water]:({lake:.035+.09*w,river:.11+.045*w,sea:.24+.15*w}[water]||.1)*g,wind:(.025*w+.18*w*w)*g,rain:.30*Math.pow(r,1.35)*g,reeds:.095*reed*g}:{};",
"""const bed=profile?.bed||water;
  const waterLevel=profile?profile.base+profile.wave*w:({lake:.035+.09*w,river:.11+.045*w,sea:.24+.15*w}[water]||.1);
  const wanted=active?{[bed]:waterLevel*g,wind:(.025*w+.18*w*w)*g*(profile?.wind??1),rain:.30*Math.pow(r,1.35)*g,reeds:.095*reed*g*(profile?.reed??1)}:{};""")
edit("sound.ambient({water,rain,wind,reeds:parent===1||parent===0?wind:wind*.3,active,gainScale:env.menu?.45:1});\n  ambientState={parent,water,rain,wind,active,volume:v,menu:!!env.menu};",
"""const profile=Number.isInteger(env.loc)?r229Profiles[env.loc]||null:null;
  sound.ambient({water,rain,wind,reeds:profile?wind:(parent===1||parent===0?wind:wind*.3),active,gainScale:env.menu?.45:1,profile});
  ambientState={parent,water,bed:profile?.bed||water,profile:profile?.name||null,rain,wind,active,volume:v,menu:!!env.menu};""")
edit("R224WildlifeAudio.sync({parent:parentWater(s.loc),rain:w.rain,wind,active:s.started,hidden:document.hidden,volume:s.ambientVolume,menu:!!modal})",
"R224WildlifeAudio.sync({parent:parentWater(s.loc),loc:s.loc,rain:w.rain,wind,active:s.started,hidden:document.hidden,volume:s.ambientVolume,menu:!!modal})")
# Verify exact original audio asset payload was not modified.
old=p.read_text()
def packed(t):
 return re.search(r'const recordedSamples=(\{.*?\});\n const profiles=',t).group(1)
assert packed(old)==packed(s)
p.write_text(s)
Path('/tmp/r229-profiles.json').write_text(json.dumps(profiles,ensure_ascii=False,indent=2))
print('R229_PROFILES',json.dumps(profiles,ensure_ascii=False))
