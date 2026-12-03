from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text()
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:100],s.count(a))
 s=s.replace(a,b,1)
edit("r243GPUKey='';\nfunction r243Begin()", "r243GPUKey='',r245GPUReason='not-started';\nfunction r243Begin()")
edit("if(r243GPUFailed||graphicsMode()!=='high'||window.__fishingDirectGPU!==true||window.__fishingCanvasOnly===true||riverFullReference){if(r243GPU)r243GPU.c.style.display='none';return;}","if(r243GPUFailed||window.__fishingDirectGPU!==true||window.__fishingCanvasOnly===true||riverFullReference){if(!r243GPUFailed)r245GPUReason=window.__fishingDirectGPU!==true?'disabled':window.__fishingCanvasOnly===true?'canvas-only':'reference';if(r243GPU)r243GPU.c.style.display='none';return;}")
edit("if(!g){r243GPUFailed=true;return}","if(!g){r243GPUFailed=true;r245GPUReason='context-unavailable';return}")
edit("r243GPUFailed=true;r243Batch=null;c.style.display='none';waterDirty=true","r243GPUFailed=true;r245GPUReason='context-lost';r243Batch=null;c.style.display='none';waterDirty=true")
edit("}catch(e){r243GPUFailed=true;r243Batch=null;","}catch(e){r245GPUReason=String(e?.message||e);r243GPUFailed=true;r243Batch=null;")
edit("c.style.display='block';\n }catch(e){","c.style.display='block';r245GPUReason='active';\n }catch(e){r245GPUReason=String(e?.message||e);")
edit("failed:r243GPUFailed}),init", "failed:r243GPUFailed,reason:r245GPUReason,mode:graphicsMode(),ready,maskReady:!!maskKey}),init")
edit("state?.failed?'Canvas (збій GPU)':'WebGL (очікування)'","state?.failed?'Canvas: '+state.reason:state?.reason==='canvas-only'?'Canvas: примусовий режим':state?.reason==='reference'?'Canvas: тест маски':!state?.ready?'GPU: завантаження':!state?.maskReady?'GPU: маска':'GPU: '+(state?.reason||'очікування')")
p.write_text(s)
