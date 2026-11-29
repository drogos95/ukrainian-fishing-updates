"""Prevent Safari selection and reset interrupted reel gestures without changing fishing physics."""
def patch(s):
    def edit(old,new):
        nonlocal s
        assert s.count(old)==1, ('Unexpected iOS patch anchor',old[:100],s.count(old))
        s=s.replace(old,new,1)
    # Put the CSS at the end of the head so earlier HUD styles cannot override it.
    edit('</head>', '''<style id="iosTouchGuard">
#app,#app *{-webkit-user-select:none!important;user-select:none!important;-webkit-touch-callout:none!important}
#app input,#app textarea,#app [contenteditable="true"],#app [contenteditable="true"] *{-webkit-user-select:text!important;user-select:text!important;-webkit-touch-callout:default!important}
#reel,#reel *{touch-action:none!important}
</style></head>''')
    edit("$('reel').onpointerdown=e=>{", """// Track only the pointer which started reeling; Safari may cancel or lose capture.
let reelInputPointer=null;
const reelInput=$('reel');
const clearReelInput=e=>{
  if(reelInputPointer===null)return;
  if(e&&'pointerId' in e&&e.pointerId!==reelInputPointer)return;
  reelInputPointer=null;hold=false;
};
window.addEventListener('pointerup',clearReelInput,true);
window.addEventListener('pointercancel',clearReelInput,true);
reelInput.addEventListener('lostpointercapture',clearReelInput);
window.addEventListener('blur',()=>clearReelInput());
window.addEventListener('pagehide',()=>clearReelInput());
document.addEventListener('visibilitychange',()=>{if(document.hidden)clearReelInput()});
const editableGameTarget=e=>!!e.target.closest?.('input,textarea,[contenteditable="true"]');
for(const type of ['selectstart','contextmenu','dragstart']){
  $('app').addEventListener(type,e=>{if(!editableGameTarget(e))e.preventDefault()},true);
}
$('app').addEventListener('pointerdown',e=>{
  if(editableGameTarget(e))return;
  const selection=window.getSelection();
  if(selection&&selection.rangeCount&&$('app').contains(selection.anchorNode))selection.removeAllRanges();
},true);
$('reel').onpointerdown=e=>{""")
    edit("hold=true;last=reelLast=performance.now();try{$('reel').setPointerCapture(e.pointerId)}catch(_){}",
         "reelInputPointer=e.pointerId;hold=true;last=reelLast=performance.now();try{$('reel').setPointerCapture(e.pointerId)}catch(_){}")
    return s
