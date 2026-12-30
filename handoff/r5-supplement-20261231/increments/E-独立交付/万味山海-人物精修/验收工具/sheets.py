from stage import *
from PIL import Image,ImageDraw
ensure_root(100*1024**2)
F=WORK/'fits';S=json.loads((F/'models.json').read_text('utf-8'));print(len(S));print([p.name for p in F.glob('*.json')]);print('MEASURES',json.loads((F/'measures-proof.json').read_text('utf-8'))['errors']);
for lab in ['atelier_proof','atelier_lids','viewer_test']:
 p=WORK/'logs'/(lab+'.log');print(lab,p.read_text('utf-8').splitlines()[-1] if p.exists() else '-')
for angle in ['front','side','back','look','greet','checker']:
 im=Image.new('RGB',(1350,870),'#143233');draw=ImageDraw.Draw(im)
 for i,r in enumerate(S):
  n=r['id'];p=F/(n+'-'+angle+'.jpg');x=(i%5)*270;y=(i//5)*290
  if not p.exists(): print('absent',p);continue
  with Image.open(p) as photo:
   photo.thumbnail((270,270),Image.Resampling.LANCZOS);im.paste(photo,(x,y));draw.text((x+5,y+272),n,'#f4dec2')
 im.save(F/('atlas-'+angle+'.jpg'),quality=95)
