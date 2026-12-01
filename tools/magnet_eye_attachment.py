"""Attach the search rope to the actual upper eye in each existing model."""
import base64,io,json
from PIL import Image

def patch(s):
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1,('magnet eye anchor',a[:100],s.count(a))
        s=s.replace(a,b,1)
    start=s.index('const artifactGearModels=')+len('const artifactGearModels=')
    images=json.JSONDecoder().raw_decode(s[start:])[0]
    # Measured on the original RGBA images: first transparent pixel inside
    # each upper eye, along its vertical centre. Model 4 is the rope coil.
    eyes=[[.5,.118],[.5,.095],[.55,.083],[.5,.094],None,[.5,.094],[.52,.066]]
    for i,eye in enumerate(eyes):
        if eye is None: continue
        im=Image.open(io.BytesIO(base64.b64decode(images[i].split(',')[1]))).convert('RGBA')
        x=int(eye[0]*im.width);y=round(eye[1]*im.height)
        assert im.getpixel((x,y+2))[3]<100,(i,'eye hole')
        assert im.getpixel((x,y-4))[3]>100,(i,'metal rim')
    js="""const magnetEyeAnchors="""+json.dumps(eyes,separators=(',',':'))+""";
function magnetEyePose(model,w,h,ax,ay,px,py){
 const eye=magnetEyeAnchors[model],dx=px-ax,dy=py-ay,len=Math.hypot(dx,dy);
 const cx=(ax+px)/2,cy=(ay+py)/2+Math.min(3,len*.12);
 // The rope's terminal tangent points toward the eye; the body extends
 // away from it, not back across the incoming rope.
 const angle=len>.01?Math.atan2(-(px-cx),py-cy)*180/Math.PI:0;
 return {x:-eye[0]*w,y:-eye[1]*h,cx,cy,angle,eye};
}
function magnetDraw(){"""
    edit('function magnetDraw(){',js)
    edit('visible=p<1;/* px,py is the bottom of the airborne magnet */if(visible)py-=ih;',
         'visible=p<1;/* px,py is the attachment eye throughout the flight. */')
    edit("const d=m.stage==='cast'?"+chr(96)+"M"+chr(36)+"{ax} "+chr(36)+"{ay} Q"+chr(36)+"{(ax+px)/2} "+chr(36)+"{(ay+py)/2+3} "+chr(36)+"{px} "+chr(36)+"{py}"+chr(96),
         "const pose=magnetEyePose(model,size,ih,ax,ay,px,py);const d=m.stage==='cast'?"+chr(96)+"M"+chr(36)+"{ax} "+chr(36)+"{ay} Q"+chr(36)+"{pose.cx} "+chr(36)+"{pose.cy} "+chr(36)+"{px} "+chr(36)+"{py}"+chr(96))
    edit("pic.setAttribute('x',-size/2);pic.setAttribute('width',size);pic.setAttribute('height',ih);head.setAttribute('transform',"+chr(96)+"translate("+chr(36)+"{px} "+chr(36)+"{py})"+chr(96)+")",
         "setChangedAttr(pic,'x',pose.x);setChangedAttr(pic,'y',pose.y);setChangedAttr(pic,'width',size);setChangedAttr(pic,'height',ih);setChangedAttr(head,'transform',"+chr(96)+"translate("+chr(36)+"{px} "+chr(36)+"{py}) rotate("+chr(36)+"{pose.angle})"+chr(96)+")")
    print('MAGNET_EYES_VERIFIED',eyes)
    return s
