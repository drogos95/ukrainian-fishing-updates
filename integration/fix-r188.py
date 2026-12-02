from pathlib import Path
import sys
s=Path(sys.argv[1]).read_text()
a='return {cast,retrieve:frames,land,T,releaseSpeed:len(ball.v),target};}'
b='''// r188: damp only small, fast visual vibrations of the retrieved line.
// Symmetric offline filter: no temporal lag, no change to float/hook/rod trajectories.
const raw=frames, radius=6, weights=[7,6,5,4,3,2,1];
const filtered=raw.map((fr,j)=>{if(j===0||j===raw.length-1)return fr;const blend=.70*S(j/radius)*S((raw.length-1-j)/radius);return {...fr,p:fr.p.map((p,i)=>{if(i===0||i===F||i===K)return p;let sum=V(),total=0;for(let k=-radius;k<=radius;k++){const other=raw[j+k];if(!other)continue;const w=weights[Math.abs(k)];sum=add(sum,mul(other.p[i],w));total+=w;}return lerp(p,mul(sum,1/total),blend);})};});
return {cast,retrieve:filtered,land,T,releaseSpeed:len(ball.v),target};}'''
assert s.count(a)==1
Path(sys.argv[2]).write_text(s.replace(a,b))
