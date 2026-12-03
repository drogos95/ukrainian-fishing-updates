"""r237 static background photo replacement only.
Use generated calm-water photographic material for six localized photo edits,
and the separately generated foam-free Odessa beach background. No new
runtime shader, no animation tricks, no gameplay changes.
"""
import base64,hashlib,json,sys
from pathlib import Path
import cv2,numpy as np
from PIL import Image,ImageDraw
p=Path(sys.argv[1]);raw=p.read_bytes();s=raw.decode()
assert hashlib.sha256(raw).hexdigest()=='58dd1514d713efdc0ce331bc1cd40715640dae396494927f99da0a550d407922'
root=Path('assets/r237');orig=root/'original';uri=Path('/tmp/r237-source');out=Path('/tmp/r237-edited');out.mkdir(exist_ok=True)
atlas=np.array(Image.open(root/'donors/calm-water.jpg').convert('RGB'),dtype=np.float32)
assert atlas.shape[:2]==(1280,768)
tiles=[atlas[i*320:(i+1)*320] for i in range(4)]
# Photo-edit polygons, separate from and never substituted for the gameplay
# masks. The full-resolution originals were individually reviewed. Preserve
# the stone, pier and vegetation silhouettes by conservative boundaries.
plans={
 1:('lake',0,[(0,.381),(1,.365),(1,.91),(.82,.88),(.60,.82),(.40,.75),(.20,.68),(0,.60)],.69,.85),
 10:('lake',0,[(0,.303),(1,.303),(1,1),(0,1)],1.01,1.02),
 12:('river',1,[(0,.414),(1,.414),(1,1),(0,1)],1.01,1.02),
 17:('sea',2,[(.32,.354),(1,.35),(1,1),(.78,1),(.60,.89),(.48,.81),(.43,.77),(.41,.72),(.25,.69),(.20,.57),(.13,.45),(.03,.37),(.32,.37)],1.01,1.02),
 18:('sea',2,[(.34,.281),(1,.278),(1,.80),(.52,.80),(.40,.74),(.32,.68),(.30,.62),(.15,.57),(.37,.48),(.40,.44),(.38,.36),(.34,.33)],.62,.78),
 19:('sea',2,[(0,.340),(1,.340),(1,1),(0,1)],1.01,1.02)
}
def smooth(v,sigma):
 return cv2.GaussianBlur(v.reshape((-1,1,3)),(1,0),sigmaX=0,sigmaY=sigma).reshape((-1,3))
def ease(x):
 x=np.clip(x,0,1);return x*x*(3-2*x)
def replace_photo(i,plan):
 name,tile,points,fade0,fade1=plan
 original=Image.open(orig/f'l{i}.jpg').convert('RGB')
 a=np.array(original,dtype=np.float32);h,w=a.shape[:2]
 m=Image.new('L',(w,h));d=ImageDraw.Draw(m)
 d.polygon([(round(x*(w-1)),round(y*(h-1))) for x,y in points],fill=255)
 mask=np.array(m)>0
 start=np.where(mask.any(axis=1))[0][0]
 y=np.arange(h,dtype=np.float32)/(h-1)
 # Real photographic water from the generated reference. Scale horizontally
 # and vertically to this photo region, then color-match the original
 # depth-dependent palette. This is offline photo editing, not an animated
 # blend. No large wave texture from the original is put into the replacement.
 donor=cv2.resize(tiles[tile],(w,h-start),interpolation=cv2.INTER_CUBIC)
 donor_y=donor.mean(axis=1)
 target=np.zeros((h,3),np.float32);good=np.zeros(h,bool)
 for k in range(start,h):
  vals=a[k,mask[k]]
  if len(vals)<8:continue
  target[k]=np.median(vals,axis=0);good[k]=True
 for j in range(3):
  target[:,j]=np.interp(np.arange(h),np.flatnonzero(good),target[good,j])
 target=smooth(target,max(12,h*.028))
 donor_y=smooth(donor_y,max(8,h*.022))
 # Preserve sharp small ripples from the donor, rather than blurring the
 # original wave shapes. Soft color balance avoids identical blue across maps.
 mat=donor-donor_y[:,None,:]+target[start:,None,:]
 # The large open-water images deliberately have no static crests.
 # Their distinctive original depth gradients remain.
 if i in (10,12,19):
  mat=target[start:,None,:]+(mat-target[start:,None,:])*.80
 b=a.copy();b[start:]=np.clip(mat,0,255)
 # Existing shoreline is protected; feather only a few pixels inward. Edges
 # of the frame are not left as strips of the old waves.
 pad=12;mp=cv2.copyMakeBorder(mask.astype(np.uint8),pad,pad,pad,pad,cv2.BORDER_REPLICATE)
 distance=cv2.distanceTransform(mp,cv2.DIST_L2,5)[pad:-pad,pad:-pad]
 alpha=ease(distance/max(3,w*.012))
 # Shallows retain their real pebbles, sand and fine caustics, not the deep
 # water crests. Only the large-wave part of the surface is replaced.
 alpha*=1-ease((y-fade0)/(fade1-fade0))[:,None]
 if i==12:
  # Keep visible submerged rocks at the bottom, limiting restoration to
  # warm substrate colors rather than the blue surface-wave crests.
  warm=ease((a[:,:,0]-a[:,:,2]+5)/22)*ease((y[:,None]-.80)/.15)
  alpha*=1-.83*warm
 result=np.clip(a*(1-alpha[:,:,None])+b*alpha[:,:,None],0,255).astype(np.uint8)
 im=Image.fromarray(result)
 im.save(out/f'l{i}.jpg',quality=95,optimize=True,subsampling=0)
 # Verify unchanged land in the decoded, pre-compression result.
 assert np.max(np.abs(result[~mask].astype(np.int16)-a[~mask].astype(np.int16)))==0
 return {'id':i,'edit':name,'width':w,'height':h,'changedFraction':float(np.mean(alpha>.3)),'shoreProtected':True}
rows=[replace_photo(i,plan) for i,plan in plans.items()]
# Entire new calm beach photo, matched horizon and safe original cast area.
beach=Image.open(root/'edited/l4.jpg').convert('RGB')
assert beach.height>beach.width and abs(beach.width/beach.height-466/832)<.012
beach.save(out/'l4.jpg',quality=94,optimize=True,subsampling=0)
rows.append({'id':4,'edit':'complete new calm beach, no foam','width':beach.width,'height':beach.height})
ids=sorted([4,*plans]);assert len(ids)==7
expected=s
replacements=[]
for i in ids:
 old=(uri/f'l{i}.uri').read_text()
 assert old.startswith('data:image/'),(i,old[:40])
 assert len(old)>5000 and expected.count(old)>=1,(i,expected.count(old))
 new='data:image/jpeg;base64,'+base64.b64encode((out/f'l{i}.jpg').read_bytes()).decode()
 n=expected.count(old)
 expected=expected.replace(old,new)
 replacements.append({'id':i,'occurrences':n,'sha256':hashlib.sha256((out/f'l{i}.jpg').read_bytes()).hexdigest()})
# Byte-level proof: the only changes are source image URIs. Preserve all
# animations, weather, water masks, audio, tackle and saves from r233.
reverted=expected
for i in ids:
 old=(uri/f'l{i}.uri').read_text()
 new='data:image/jpeg;base64,'+base64.b64encode((out/f'l{i}.jpg').read_bytes()).decode()
 reverted=reverted.replace(new,old)
assert reverted==s
assert 'r235Fragment' not in expected and 'r234SurfaceWeather' not in expected
p.write_text(expected)
report={'edited':sorted(rows,key=lambda x:x['id']),'unchanged':[i for i in range(20) if i not in ids],'replacements':replacements,'runtimeUnchanged':True,'base':'r233','generatedSource':'OpenAI image generation; offline photographic composition'}
(out/'report.json').write_text(json.dumps(report,indent=2,ensure_ascii=False))
print('R237_PHOTO_REPLACEMENTS',json.dumps(report,ensure_ascii=False))
