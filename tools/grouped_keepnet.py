"""Group the presentation of catches without migrating the bag or achievement IDs."""
def patch(s):
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1, ('grouped keepnet anchor',a[:100],s.count(a))
        s=s.replace(a,b,1)
    edit('"Май 500 хробаків у запасі",500,()=>s.bait[\'Хробак\']||0',
         '"Май 50 хробаків у запасі",50,()=>s.bait[\'Хробак\']||0')
    edit("function quickKeepnetPanel(){", """// Grouped keepnet v1: keep original indices and sale semantics.
function groupedKeepnetRows(){
 const opened=previousPanelSection==='quicknet|'?new Set([...$('panel').querySelectorAll('details.netSpecies[open]')].map(e=>+e.dataset.species)):new Set();
 const groups=new Map();
 for(let i=0;i<s.bag.length;i++){
  const c=s.bag[i],f=fish[c.id];
  if(!groups.has(c.id))groups.set(c.id,{f,rows:[],weight:0,value:0});
  const g=groups.get(c.id),value=marketValue(f,c.w);
  g.rows.push({c,i,value});g.weight+=c.w;g.value+=value;
 }
 return [...groups.values()].map(g=>{
  const details=g.rows.map(({c,i,value})=>{
   const a=appraisal(g.f,c.w);
   return `<div class="netIndividual" data-catch-index="${i}"><div class="netIndividualInfo"><strong>${kg(c.w)}</strong><small>${fmt(value)}${a?' · Трофей':''}</small></div><div class="netIndividualActions">${b('Оцінка',`sellOne(${i},true)`,!a)}${b('Продати',`sellOne(${i},false)`)}</div></div>`;
  }).join('');
  return `<details class="netSpecies" data-species="${g.f.id}" ${opened.has(g.f.id)?'open':''}><summary><span class="netSpeciesArrow" aria-hidden="true">›</span>${fishRow(g.f,`${g.rows.length} шт. · ${kg(g.weight)} · ${fmt(g.value)}`)}</summary><div class="netIndividuals">${details}</div></details>`;
 }).join('');
}
function quickKeepnetPanel(){""")
    edit("s.bag.map((c,i)=>{const f=fish[c.id],a=appraisal(f,c.w);return fishRow(f,`\${kg(c.w)} · \${fmt(marketValue(f,c.w))}`,b('Оцінка',`sellOne(\${i},true)`,!a)+b('Продати',`sellOne(\${i},false)`))}).join('')".replace('\\$', '$'),"groupedKeepnetRows()")
    css="""
/* Grouped keepnet v1: native accessible disclosure; one portrait per species. */
#panel .netSpecies{margin:6px 0;border:1px solid #b1c5a238;border-radius:12px;overflow:hidden;background:rgba(20,55,42,.18)}
#panel .netSpecies>summary{display:flex;align-items:center;gap:4px;cursor:pointer;list-style:none;padding:0 8px 0 0;min-width:0}
#panel .netSpecies>summary::-webkit-details-marker{display:none}
#panel .netSpecies>summary .row{flex:1;min-width:0;margin:0;background:transparent!important;border:0;box-shadow:none}
#panel .netSpeciesArrow{order:2;font-size:26px;line-height:1;flex:none;color:#e8e9d9;transition:transform .12s}
#panel .netSpecies[open] .netSpeciesArrow{transform:rotate(90deg)}
#panel .netIndividuals{padding:0 9px 7px}
#panel .netIndividual{display:flex;align-items:center;justify-content:space-between;gap:5px;padding:8px 0;border-top:1px solid #b1c5a238}
#panel .netIndividualInfo{display:grid;gap:3px;min-width:0}
#panel .netIndividualActions{display:flex;gap:4px;flex-wrap:wrap;justify-content:flex-end}
#panel .netIndividualActions button{width:auto;min-width:0;min-height:36px;margin:0;padding:6px 8px;font-size:12px}
"""
    i=s.rfind('</style>');assert i>=0
    return s[:i]+css+s[i:]
