"""Restore eight catalog entries with empty parent-water habitats."""
import sys,re
from pathlib import Path
p=Path(sys.argv[1]);s=p.read_text()
# Existing game habitat model: 0..4 are parent waters; locations 5..19
# inherit via parentWater(). Keep every other fish field intact.
m=list(re.finditer(r'\b(?:const|let|var)\s+(?:baitPools|lurePools)\s*=',s))
assert m, 'No habitat pool declaration found'
a=min(x.start() for x in m)
js="""// r223: repair empty catalog habitat links before building fishing pools.
for(const [id,name,water] of [[52,'Бичок-цуцик',2],[57,'Судак волзький',2],[59,'Пічкур білоперий',2],[67,'Ласкир',4],[82,'Морська собачка-павич',4],[91,'Смарида',4],[92,'Морський окунь лаврак',4],[93,'Скумбрія атлантична',4]]){
 const f=fish.find(v=>v.id===id);
 if(!f||f.n!==name||!Array.isArray(f.loc)||f.loc.length!==0)throw Error('r223 habitat precondition '+id);
 f.loc=[water];
}
"""
s=s[:a]+js+s[a:]
p.write_text(s)
