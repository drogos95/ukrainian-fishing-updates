"""Hide free starting gear from shop listings only; keep ownership and rescue."""
def patch(source):
    a=source.index("else if(modal==='shop'){")
    z=source.index("else if(modal==='gear'){",a)
    shop=source[a:z]
    old="gear[shopTab].map(([n,c,p],i)=>(shopGroup==='spin'||shopGroup==='feeder')&&shopTab==='reel'&&i===0?'':gearRow("
    new="gear[shopTab].map(([n,c,p],i)=>c===0?'':gearRow("
    assert shop.count(old)==1, 'Unexpected shop listing anchor'
    shop=shop.replace(old,new,1)
    return source[:a]+shop+source[z:]
