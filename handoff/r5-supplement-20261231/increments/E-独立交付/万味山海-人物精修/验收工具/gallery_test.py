from deliver import *
from cycle import budget
from playwright.sync_api import sync_playwright
from urllib.parse import urlsplit
safe_space(20);budget(False);ensure_root(380*1024**2)
info=read(O/'实拍索引.json');path=ROOT/'03 人物对照.html';tmp=WORK/'temp';errors=[];external=[]
env=game_env(False)
for k in ['TEMP','TMP','TMPDIR']:os.environ[k]=str(tmp)
edge=Path(r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe');assert edge.exists()
files=[p for p in O.rglob('*') if p.suffix in ['.webp','.jpg']];assert len(files)==357,len(files)
with sync_playwright() as pw:
 br=pw.chromium.launch(executable_path=str(edge),headless=True,env=env,args=['--disable-background-networking','--disable-sync','--disable-default-apps','--disable-component-update','--no-default-browser-check','--no-first-run','--disable-extensions','--disable-crash-reporter','--disable-features=msEdgeFollow,msEdgeShoppingAssistant,MediaRouter','--disk-cache-dir='+str(tmp/'edge-ww-cache')]);ctx=br.new_context(viewport={'width':1440,'height':968},offline=True,locale='zh-CN',service_workers='block');page=ctx.new_page();page.on('pageerror',lambda msg:errors.append(str(msg)));page.on('console',lambda msg: errors.append(msg.text) if msg.type=='error' else None);page.on('request',lambda req:external.append(req.url) if req.url.startswith(('http:','https:')) else None)
 def finish():
  page.evaluate('''async()=>{await Promise.all(Array.from(document.images).map(im=>im.decode()))}''')
  assert page.locator('#error').inner_text()=='' and not errors,errors[:2]
 def fits():
  assert page.evaluate('document.documentElement.scrollWidth<=innerWidth+1'),page.viewport_size
 page.goto(path.as_uri());finish();fits();assert page.locator('button.face').count()==15
 a=page.locator('#stage').screenshot();page.wait_for_timeout(520);b=page.locator('#stage').screenshot();assert a!=b,'static playback';page.screenshot(path=str(tmp/'gallery-wide.jpg'),quality=92,full_page=True)
 page.locator('#angles').count();page.get_by_text('↻ 重播').click();finish();page.keyboard.press('ArrowRight');finish();assert '春' in page.locator('#title').inner_text();page.locator('.face').nth(0).click();page.keyboard.press('3');finish();assert page.locator('#stage img').count()==2
 page.get_by_text('拖动对比').click();finish();page.locator('input').focus();page.keyboard.press('End');assert page.locator('input').input_value()=='100' and page.locator('#stage').evaluate("s=>s.style.getPropertyValue('--pos')")=='100%'
 page.get_by_text('对照原版').click();finish();assert 'baseline' in page.locator('#stage img').nth(1).get_attribute('src');page.get_by_text('并排看').click();finish();page.get_by_text('对照上版').click();finish();page.get_by_text('斜侧').click();finish();page.locator('.face').nth(10).click();finish();assert 'street' in page.locator('#stage img').first.get_attribute('src');page.keyboard.press('4');page.get_by_text('编号棋盘').click();finish();page.keyboard.press('2');page.get_by_text('背面',exact=True).click();finish();page.keyboard.press('1');finish()
 for w in [1280,1024,820,480,390,320]:
  page.set_viewport_size({'width':w,'height':850});fits()
  if w==390:page.screenshot(path=str(tmp/'gallery-phone.jpg'),quality=92,full_page=True)
  for m in ['3','4','2','1']:
   page.keyboard.press(m);finish();fits()
 for j in range(0,len(files),6):
  bad=page.evaluate('''async files => (await Promise.all(files.map(async f=>{const a=new Image();a.src=f;try {await a.decode();return a.naturalWidth>0?null:f} catch(e){return f} }))).filter(Boolean)''',[p.relative_to(ROOT).as_posix() for p in files[j:j+6]])
  assert not bad,bad
 print('ALL LOADED',len(files),'errors',errors[:2],'external',external,flush=True);assert not errors and not external
 def sheet(name,selection,width,cols,kind):
  page.set_viewport_size({'width':width,'height':850});cards=''
  for i in selection:
   row=info[i];n=row['id'];current=''.join(f'<figure><img src="对照图/{folder}/{n}-front.jpg"><figcaption>{label}</figcaption></figure>' for folder,label in ([('candidate','上版精修'),('remade','本次重制')] if kind=='pair' else [('fits',row['name'])]));cards+='<section>'+current+('</section><h2>'+row['name']+'</h2>' if False else '</section>')
  title='同机位 · 收身前后' if kind=='pair' else '十四位来客 · 十五套造型'; caption='粽叶粽　　 /　　 桂花糕　　 /　　 糖葫芦' if kind=='pair' else '素景全身　·　游戏内模型';ratio='.56' if kind=='pair' else '.96';
  page.evaluate('''x=>{document.body.innerHTML='<style>body{min-height:0;background:#0a282a}main{padding:30px;width:100%;max-width:none}header{border:none;padding:0 0 22px}header b{font-size:24px}h1{font-size:33px}div.photos{display:grid;gap:11px;grid-template-columns:repeat('+x.cols+',1fr)}section{display:flex;gap:1px;background:#163c40;border-radius:9px;overflow:hidden}figure{margin:0;width:100%;flex:1;min-width:0}figure img{width:100%;display:block;aspect-ratio:'+x.ratio+';object-fit:cover}figcaption{font-size:19px;text-align:center;color:#f4ddb1;padding:8px}</style><main><header><div><b>万味山海</b><h1>'+x.title+'</h1></div><span style="font-size:18px">'+x.caption+'</span></header><div class="photos">'+x.cards+'</div></main>'}''',dict(cards=cards,cols=cols,title=title,caption=caption,ratio=ratio));page.evaluate('''async()=>{await Promise.all(Array.from(document.images).map(im=>im.decode()))}''');page.locator('main').screenshot(path=str(ROOT/name),quality=96)
 sheet('同机位收身对照.jpg',[0,1,3],1690,3,'pair');sheet('全员造型.jpg',range(15),1720,5,'cast');assert not errors and not external
 ctx.close();br.close()
store(WORK/'logs/gallery.json',dict(stage=ver,webpage=sha(path),decoded=len(files),widths=[1440,1280,1024,820,480,390,320],errors=errors,external=external,frame_difference=True,range_control=True));print('GALLERY PASS')
