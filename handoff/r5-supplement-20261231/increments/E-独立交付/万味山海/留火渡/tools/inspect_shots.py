from PIL import Image,ImageDraw
from pathlib import Path
import sys,math
P=Path('验收')/sys.argv[1];files=sorted(e for e in P.glob(sys.argv[2] if len(sys.argv)>2 else '*') if e.suffix in ['.jpg','.png','.webp']);w=300 if len(files)>24 else 370;h=round(w*9/16);cols=5 if len(files)>24 else 4;sheet=Image.new('RGB',(cols*w,math.ceil(len(files)/cols)*(h+17)),'#161f26');pen=ImageDraw.Draw(sheet)
for n,f in enumerate(files):
 with Image.open(f) as pic:
  pic.thumbnail((w,h));x=n%cols*w;y=n//cols*(h+17);sheet.paste(pic,(x,y));pen.text((x+3,y+h+1),f.stem,fill='white')
sheet.save('build/inspection.jpg',quality=89)
print(len(files),sum(p.stat().st_size for p in files))
