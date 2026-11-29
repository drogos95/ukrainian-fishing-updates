"""0.41 maintenance: lazy catch detail rendering, no rule, save or art changes."""
import base64, collections, hashlib, io, json, re
from PIL import Image
from full_revision import inventory

def patch(s):
    start=s.index('function groupedKeepnetRows(){')
    end=s.index('function quickKeepnetPanel(){',start)
    old=s[start:end]
    assert 'g.rows.map' in old and 'details.netSpecies[open]' in old
    s=s[:start]+"""// Maintenance 0.41: generate detailed DOM only when the species is expanded.
function netIndividualMarkup(f,indices){
 return indices.map(i=>{
  const c=s.bag[i],value=marketValue(f,c.w),a=appraisal(f,c.w);
  return `<div class="netIndividual" data-catch-index="${i}"><div class="netIndividualInfo"><strong>${kg(c.w)}</strong><small>${fmt(value)}${a?' · Трофей':''}</small></div><div class="netIndividualActions">${b('Оцінка',`sellOne(${i},true)`,!a)}${b('Продати',`sellOne(${i},false)`)}</div></div>`;
 }).join('');
}
function groupedKeepnetRows(){
 const opened=previousPanelSection==='quicknet|'?new Set([...$('panel').querySelectorAll('details.netSpecies[open]')].map(e=>+e.dataset.species)):new Set();
 const groups=new Map();
 for(let i=0;i<s.bag.length;i++){
  const c=s.bag[i],f=fish[c.id];
  if(!groups.has(c.id))groups.set(c.id,{f,indices:[],weight:0,value:0});
  const g=groups.get(c.id);g.indices.push(i);g.weight+=c.w;g.value+=marketValue(f,c.w);
 }
 return [...groups.values()].map(g=>{
  const open=opened.has(g.f.id);
  return `<details class="netSpecies" data-species="${g.f.id}" ${open?'open':''}><summary><span class="netSpeciesArrow" aria-hidden="true">›</span>${fishRow(g.f,`${g.indices.length} шт. · ${kg(g.weight)} · ${fmt(g.value)}`)}</summary><div class="netIndividuals">${open?netIndividualMarkup(g.f,g.indices):''}</div></details>`;
 }).join('');
}
$('panel').addEventListener('toggle',event=>{
 const d=event.target;
 if(modal!=='quicknet'||!d.isConnected||!d.matches?.('details.netSpecies'))return;
 const body=d.querySelector('.netIndividuals');if(!body)return;
 if(!d.open){body.replaceChildren();return}
 if(body.childElementCount)return;
 const id=+d.dataset.species,indices=[];
 for(let i=0;i<s.bag.length;i++)if(s.bag[i].id===id)indices.push(i);
 if(fish[id])body.innerHTML=netIndividualMarkup(fish[id],indices);
},true);
"""+s[end:]
    return s

def audit(before,after,path):
    a,pa,ia=inventory(before)
    b,pb,ib=inventory(after)
    assert a==b,'Embedded media changed'
    assert pa.ids==pb.ids and not ib['duplicate_static_ids']
    assert ia['script_blocks']==ib['script_blocks'] and ia['style_blocks']==ib['style_blocks']
    pattern=re.compile(r'data:(image|audio|font)/([A-Za-z0-9.+-]+);base64,([A-Za-z0-9+/=]+)')
    seen=set();formats=collections.Counter();types=collections.Counter()
    raster={'webp','jpeg','jpg','png','gif','bmp','x-icon','vnd.microsoft.icon','avif'}
    for m in pattern.finditer(after):
        category,mime,encoded=m.groups();raw=base64.b64decode(encoded,validate=True)
        assert raw
        key=(category,mime,hashlib.sha256(raw).hexdigest())
        if key in seen:continue
        seen.add(key);types[category+'/'+mime]+=1
        if category=='image' and mime.lower() in raster:
            with Image.open(io.BytesIO(raw)) as im:
                im.load();assert im.width>0 and im.height>0;formats[im.format]+=1
    report={'before':ia,'after':ib,'embedded_assets_identical':True,'static_dom_identical':True,'unique_media_base64_validated':len(seen),'media_types':dict(types),'raster_images_decoded':sum(formats.values()),'raster_formats':dict(formats),'runtime_change':'Only expanded keepnet groups allocate individual catch DOM; closed groups release it.','limitations':['No image recompression or gameplay changes','Audio/font payloads validated as base64, not codec playback','Physical phone performance and appearance not measured']}
    path.write_text(json.dumps(report,indent=2,ensure_ascii=False))
    print('MAINTENANCE_041_AUDIT',json.dumps(report,ensure_ascii=False))
