from pathlib import Path
import os,sys,json,hashlib,traceback,re
R=Path(__file__).resolve().parents[1];B=R/'build';out=R/'验收/读本';out.mkdir(parents=True,exist_ok=True)
for key in ['TMP','TEMP','TMPDIR','APPDATA','LOCALAPPDATA','XDG_CACHE_HOME']:
    os.environ[key]=str(B/('temp' if 'TMP' in key or 'TEMP' in key else 'runtime'))
from playwright.sync_api import sync_playwright
source=R/'留火渡.html';url=source.as_uri()
edge=Path('C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe')
fail=[];inspections=[];requests=[];errors=[];doc={}
def req(route):
    if route.request.url.startswith(('data:', 'file:','about:')):return route.continue_()
    requests.append(route.request.url.split(':')[0]);route.abort()
def check(ok,msg):
    if not ok:fail.append(msg)
def shot(name):p.screenshot(path=out/(name+'.png'),animations='disabled',timeout=6500)
def eval(js):return p.evaluate(js)
def step(n=87):p.wait_for_timeout(n)
def scroll(h):
    eval('location.hash="'+h+'"');step(100)
def capture_layout(stage):
    sizes=eval('''()=>({sw:document.documentElement.scrollWidth,w:innerWidth,h:innerHeight,over:[...document.querySelectorAll('button,summary,.chapter p,.about p,.rplace,figcaption,nav h1,.sectiontitle,.series,.actions,section h2')].filter(x=>x.offsetWidth>0&&(x.scrollWidth>x.clientWidth+2||x.getBoundingClientRect().left< -1||x.getBoundingClientRect().right>innerWidth+1)).map(x=>x.outerHTML.slice(0,82))})''');sizes['name']=stage;inspections.append(sizes);check(sizes['w']>=sizes['sw'] and not sizes['over'],str(sizes))
with sync_playwright() as pw:
    br=pw.chromium.launch(executable_path=str(edge),headless=True,args=['--disable-background-networking','--disable-component-update','--disable-sync','--no-first-run','--no-default-browser-check','--disable-gpu','--disable-features=OptimizationHints,msEdgeSidebarV2,ShoppingList','--disk-cache-dir='+str(B/'reader-cache')],downloads_path=str(B/'temp'))
    c=br.new_context(viewport={'width':1440,'height':900},locale='zh-CN',offline=True,service_workers='block',accept_downloads=False)
    c.route('**/*',req);p=c.new_page();p.set_default_timeout(3300)
    p.on('pageerror',lambda e:errors.append(str(e)[:270]));p.on('console',lambda e: errors.append(e.text[:230]) if e.type=='error' else None)
    try:
        p.goto(url,wait_until='load');eval('document.fonts.ready');step(200)
        doc.update(eval('''()=>({chapters:document.querySelectorAll('.chapter').length,people:document.querySelectorAll('.person').length,letters:document.querySelectorAll('.letter').length,notes:document.querySelectorAll('.place').length,links:document.querySelectorAll('.sources a').length,portrait:document.querySelectorAll('.portrait:not([hidden])').length,font:document.fonts.check('32px 渡口'),images:document.images.length})'''))
        check(all(doc[k]==v for k,v in dict(chapters=10,people=23,letters=8,notes=8,portrait=1,font=True,images=66).items()),'数量有误 '+str(doc));shot('封面')
        decoded=eval('''async()=>{let n=0;for(let img of document.images){img.loading='eager';await img.decode();if((img.naturalWidth===1280&&img.naturalHeight===720)||(img.naturalWidth===960&&img.naturalHeight===540))n++}return n}''');check(decoded==66,'66 张插图解码')
        doc['decoded']=decoded;capture_layout('desktop');p.click('#directory');step();shot('目录');p.click('#drawer a[href="#ch5"]');step(176)
        check(eval('location.hash==="#ch5"&&document.querySelector("#drawer").hidden'),'目录跳转');p.click('[data-chime]');step(120)
        audio=[]
        for tick in range(44):
            audio.append(eval("()=>{const t=document.querySelector('#taps');return [t.currentTime,t.readyState,t.paused,t.ended,t.error?.code||0]}"))
            if audio[-1][3] or audio[-1][4]:break
            step(137)
        print('Audio state',audio[::7],audio[-1]);doc['audio_state']=audio[-1];check(any(x[0]>.05 for x in audio) and audio[-1][3] and not audio[-1][4],"音频完整播放");doc['sound_duration']=eval('document.querySelector("#taps").duration');check(doc['sound_duration']>3,'三声时长');shot('第五章')
        p.click('#ch5 [data-person="5"]');step(155);check(p.locator('#person5').is_visible(),'从章节进入林双喜');shot('人物');p.click('#person5 .letter summary');check(p.locator('#person5 .letter p').is_visible(),'家书');p.click('#personBack');step();check(eval('location.hash==="#ch5"'),'回到原章节')
        p.click('#night');step();shot('夜读');p.click('#night');p.click('#larger');p.click('#smaller');scroll('ch8');p.click('#ch8 .fork a:nth-child(2)');step();check(eval('location.hash==="#ch10"'),'另一夜');scroll('meet');step();shot('名册')
        for i in range(23):
            p.locator('#p%d'%i).click();step(28);check(eval(f'document.querySelector("#person{i}").hidden===false && document.querySelectorAll(".portrait:not([hidden])").length===1'),f'人物 {i}')
            if i<8:
                tabs=p.locator(f'#person{i} details.letter');
                if not tabs.evaluate('x=>x.open'):tabs.locator('summary').click()
                check(tabs.locator('p').is_visible(),'信 '+str(i));p.locator(f'#person{i} a.who-link').click();step(61);check(eval(f'document.querySelector("#source{i}").open===true'),'出处 '+str(i))
        p.click('#next');step();check(p.locator('#person8').is_visible(),'名册循环');p.click('#prev');step();check(p.locator('#person22').is_visible(),'名册倒序')
        scroll('source0');shot('风物')
        scroll('post');shot('信匣');check(p.locator('.postmarks a.seen').count()==8,'八封已读盖印')
        p.click('a[data-post="0"]');step(160)
        for j in range(8):
            m=p.locator('#mail%d'%j)
            check(m.is_visible() and m.evaluate('x=>x.open') and m.locator('img').is_visible(),'八次连读 '+str(j))
            if j==0:shot('家书')
            m.locator('.letterlinks a:last-child').click();step(100)
        check(p.locator('#ninth').evaluate('x=>x.open') and p.locator('#ninth p').count()==4,'第九封的四页');check(p.locator('#ninth .receipt svg').is_visible(),'月牙与鱼尾');shot('第九封')
        for j in [0,4,5]:
            scroll('person%d'%j);part=p.locator('#person%d .steps'%j);part.locator('summary').click();step()
            part.evaluate('d=>d.scrollIntoView({block:"center"})')
            for n in range(7):
                check(part.locator('figure:visible').count()==1 and part.locator('figure').nth(n).is_visible() and part.locator('output').inner_text().strip()==f'{n+1} / 7','灶前动作 '+str((j,n)))
                if j==0 and n==2:shot('看手艺')
                part.locator('[data-step="1"]').click()
            part.locator('[data-step="-1"]').click();check(part.locator('figure').nth(6).is_visible(),'倒看手艺 '+str(j));part.locator('summary').click()
        doc['hands']=p.locator('.frames img').count();doc['mail']=p.locator('.postmarks a.seen').count();doc['ninth']=p.locator('#ninth p').count();scroll('top')
        for w,h in [(1280,720),(1000,760),(921,850),(820,1120),(681,810),(600,930),(430,882),(390,844),(360,780),(320,688)]:
            p.set_viewport_size(dict(width=w,height=h));step(80);capture_layout('normal');
            if w==390:
                shot('窄屏封面');p.click('#directory');step();p.click('#drawer a[href="#ch1"]');step();shot('窄屏正文');scroll('meet');shot('窄屏名册');p.click('#p0');step();shot('窄屏人物');p.click('#person0 a.who-link');step();shot('窄屏风物');scroll('post');shot('窄屏信匣');scroll('ninth');shot('窄屏回信');scroll('mail6');shot('窄屏家书');scroll('top')
            if w in [320,390,681,921]:
                eval('for(let i=0;i<9;i++)document.querySelector("#larger").click()');step(100);capture_layout('large');eval('for(let i=0;i<4;i++)document.querySelector("#smaller").click()');step()
        scroll('ch7');step(300);p.goto(url,wait_until='load');p.reload(wait_until='load');step(140);check(eval('document.querySelector("#resume").hash==="#ch7"'),'阅读记忆');check(p.locator('.postmarks a.seen').count()==8,'已读记忆');
        p.emulate_media(media='print');step(160);check(eval('document.querySelectorAll(".portrait").length===23&&[...document.querySelectorAll(".portrait")].every(x=>x.offsetWidth>0)'),'打印人物可见');
    except Exception as exc:
        fail.append(str(exc)[:450]);shot('需核对');traceback.print_exc(limit=2)
    finally:c.close();br.close()
result={'passed':not (fail or requests or errors),'file':source.name,'sha256':hashlib.sha256(source.read_bytes()).hexdigest(),'document':doc,'widths':inspections,'fail':fail,'network_attempts':requests,'console_errors':errors}
(out/'离线核验.json').write_text(json.dumps(result,ensure_ascii=False,indent=2),encoding='utf8');print('OFFLINE','PASS' if result['passed'] else 'FAIL',doc,'layouts',len(inspections),'errors',errors,'net',requests,str(fail)[:1050]);sys.exit(0 if result['passed'] else 1)
