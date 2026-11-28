"""Selective float-kit emergency recovery and suppress Android Back update fallback."""
import re

def patch(source):
    pattern=r"function rescue\(\)\s*\{[^\n]*?\}(?=\s*function\s+)"
    matches=list(re.finditer(pattern,source))
    assert len(matches)==1, 'Unexpected rescue function; inspect original before changing'
    old=matches[0].group()
    assert 'isRos(s.loc)' in old and 's.items[k]' in old and 's.wear[k]' in old, old[:1500]
    print('Original rescue:',old)
    replacement=r"""function rescue(){
  if(!isRos(s.loc))return;
  let changed=false;
  for(const k of Object.keys(gear)){
    const i=s.items[k],owned=s.owned[k],wear=s.wear[k];
    const valid=Number.isInteger(i)&&!!gear[k][i]&&owned.includes(i);
    if(valid&&Number.isFinite(wear)&&wear>0)continue;
    if(valid&&Number.isFinite(wear))s.condition[k][i]=wear;
    if(!owned.includes(0))owned.push(0);
    s.items[k]=0;s.wear[k]=100;s.condition[k][0]=100;changed=true;
  }
  if(changed){save();render();drawPanel()}
}"""
    source=source[:matches[0].start()]+replacement+source[matches[0].end():]
    # Shell 4+ evaluates fishUpdateUI.back() and opens update menu only on false.
    # Preserve the original close behavior, but consume Back when no dialog is open.
    # Install before the native shell injects its UI; do not create a placeholder.
    guard=r"""<script>
(function(){
  const wrapped=new WeakSet();
  function guard(ui){
    if(ui&&typeof ui.back==='function'&&!wrapped.has(ui)){
      const original=ui.back;
      ui.back=function(){original.apply(this,arguments);return true};
      wrapped.add(ui);
    }
    return ui;
  }
  const d=Object.getOwnPropertyDescriptor(window,'fishUpdateUI');
  if(d&&!d.configurable){guard(window.fishUpdateUI);return}
  let ui=guard(window.fishUpdateUI);
  Object.defineProperty(window,'fishUpdateUI',{configurable:true,enumerable:true,get(){return ui},set(value){ui=guard(value)}});
})();
</script>
"""
    assert source.lower().count('</body>')==1, 'Unexpected body anchor'
    i=source.lower().index('</body>')
    return source[:i]+guard+source[i:]
