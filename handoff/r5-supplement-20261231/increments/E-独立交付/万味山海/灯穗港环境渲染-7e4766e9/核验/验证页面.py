from pathlib import Path
import os,sys,json,shutil,hashlib,ctypes,subprocess,time
HERE=Path(__file__).resolve().parent
OUT=HERE.parent
PRE='--layout-test' in sys.argv
HTML=HERE/'页面预检.html' if PRE else OUT/'灯穗港环境对比.html'
EDGE=Path(r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe')
work=HERE/'本地页面校验缓存'

def available():
    class MEMORYSTATUSEX(ctypes.Structure):
        _fields_=[('dwLength',ctypes.c_uint32),('dwMemoryLoad',ctypes.c_uint32)]+[(s,ctypes.c_uint64) for s in ('totalPhys','availPhys','totalPageFile','availPageFile','totalVirtual','availVirtual','availExtendedVirtual')]
    m=MEMORYSTATUSEX();m.dwLength=ctypes.sizeof(m)
    assert ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(m))
    return m.availPhys//1048576,m.availPageFile//1048576

def run():
    print('Free physical and commit MiB',available())
    space=shutil.disk_usage(OUT)
    if min(available())<1360 or space.free-max(50*2**30,.15*space.total)<170*2**20:raise SystemExit('资源紧张，暂缓浏览器测试。')
    if b'godot_v' in subprocess.check_output(['tasklist','/fo','csv','/nh','/fi','IMAGENAME eq Godot*'],creationflags=0x08000000).lower():raise SystemExit('引擎在运行，避免重叠测试。')
    assert HERE.resolve()==HERE and work.resolve()==work and HTML.is_file()
    work.mkdir(exist_ok=True)
    for k in ['APPDATA','LOCALAPPDATA','TMP','TEMP','TMPDIR','XDG_CACHE_HOME','XDG_CONFIG_HOME','PLAYWRIGHT_BROWSERS_PATH']:
        os.environ[k]=str(work)
    from playwright.sync_api import sync_playwright
    expected=(OUT/'环境渲染提示词.md').read_text(encoding='utf-8')
    checks={'layout':[],'mode':'preview' if PRE else 'candidate','errors':[],'external':[]}
    with sync_playwright() as p:
        context=p.chromium.launch_persistent_context(str(work/'check'),offline=True,accept_downloads=False,service_workers='block',viewport={'width':1440,'height':900},reduced_motion='reduce',headless=True,executable_path=str(EDGE),args=['--no-first-run','--disable-background-networking','--disable-gpu','--disable-sync','--no-default-browser-check','--disable-component-update','--disable-extensions','--disable-crash-reporter','--disable-dev-shm-usage','--renderer-process-limit=1','--disk-cache-size=1','--media-cache-size=1'])
        try:
            browser=context.browser
            page=context.pages[0];page.set_default_timeout(5500)
            page.on('pageerror',lambda exc:checks['errors'].append(str(exc)))
            page.on('request',lambda req:None if req.url.startswith(('file:','data:')) else checks['external'].append(req.resource_type))
            page.on('console',lambda msg:checks['errors'].append(msg.text) if msg.type=='error' else None)
            page.add_init_script('Object.defineProperty(navigator,"clipboard",{configurable:true,value:{writeText:async t=>{window.__copied=t}}});')
            page.goto(HTML.as_uri(),wait_until='load')
            page.wait_for_function('document.querySelectorAll(".shot").length>0 && [...document.images].every(i=>i.complete && i.naturalWidth>0)')
            n=page.locator('.shot').count();checks['shots']=n
            assert page.locator('.article h3').count()==5
            assert page.locator('#raw').input_value()==expected
            assert page.locator('body').inner_text().count('__PROSE__')==0
            page.locator('.tools .copy').click();page.wait_for_function('window.__copied?.length>20');assert page.evaluate('window.__copied')==expected
            page.evaluate('document.getElementById("toast").textContent = ""')
            for width,height in [(1440,900),(1200,800),(1024,800),(900,1200),(768,1024),(430,932),(390,844),(360,800),(320,720)]:
                page.set_viewport_size({'width':width,'height':height})
                page.evaluate('window.scrollTo(0,0)')
                dims=page.evaluate('''()=>{ const rect=e=>e.getBoundingClientRect();const outside=Array.from(document.querySelectorAll('button,.shot,.photo,.range,h1,h2,.detail,.zoomrow')).filter(e=> e.offsetWidth && (rect(e).right>innerWidth+1||rect(e).left< -1)).map(e=>e.className); const box=rect(document.getElementById('photo'));return {width:innerWidth,scroll:document.documentElement.scrollWidth,photo:[Math.round(box.width),Math.round(box.height)],overflow:outside}}''')
                assert dims['width']==dims['scroll'] and not dims['overflow'],dims
                if width in [1440,390]:page.screenshot(path=str(HERE/(('预检' if PRE else '验收')+str(width)+'.png')),animations='disabled')
                checks['layout'].append(dims)
            page.set_viewport_size({'width':1280,'height':800})
            for index in range(n):
                page.locator('.shot').nth(index).click();page.wait_for_function('["before","after"].every(i=>document.getElementById(i).naturalWidth>0)')
                assert page.locator('.shot[aria-pressed=true]').count()==1
                assert page.locator('.shot').nth(index).get_attribute('aria-pressed')=='true'
                if not PRE:
                    for side,k in [('before','rawA'),('after','rawB')]:
                        add=page.locator('#'+k).get_attribute('href');assert add==page.locator('#'+side).get_attribute('src')
                        assert (OUT/add).is_file() and (OUT/add).resolve().is_relative_to(OUT/'实机画面')
            page.locator('.shot').first.click()
            for mode,value in [('after','0%'),('before','100%'),('split','50%')]:
                page.locator('[data-mode='+mode+']').click();assert page.locator('#photo').get_attribute('data-view')==mode
                assert page.locator('#photo').evaluate('i=>i.style.getPropertyValue("--cut")')==value
            page.locator('#range').focus();page.keyboard.press('ArrowRight');assert page.locator('#range').input_value()=='51'
            box=page.locator('#range').bounding_box();x=box['x'];y=box['y']+box['height']*.65
            page.mouse.move(x+box['width']*.51,y);page.mouse.down();page.mouse.move(x+box['width']*.22,y,steps=5);page.mouse.up();assert 17<=int(page.locator('#range').input_value())<=27
            page.locator('#zoom').click();assert page.locator('#zoom').get_attribute('aria-pressed')=='true'
            page.locator('#zoom').click();assert page.locator('#zoom').get_attribute('aria-pressed')=='false'
            if not PRE:
                cfg=json.loads(page.locator('#source').text_content())
                assert len(cfg['shots'])==9 and n==9
                assert len(cfg['perf'])==3 and page.locator('#tables tbody tr').count()==3
                if 'initial' in cfg:
                    page.locator('#first summary').click();assert page.locator('#firstTable tbody tr').count()==3
                    page.locator('#first summary').click()
                assert page.locator('#route').is_visible()
                if 'motion' in cfg:
                    page.locator('#motion summary').click();assert page.locator('#motionRows img').count()==10
                    assert page.locator('#motionRows img').evaluate_all('imgs=>imgs.every(i=>i.naturalWidth===1280 && i.naturalHeight===720)')
                    page.locator('#motion summary').click()
                for view_width in [1440,390,320]:
                    page.set_viewport_size({'width':view_width,'height':850});page.evaluate('window.scrollTo(0,0)')
                    assert page.evaluate('document.documentElement.scrollWidth<=innerWidth')
                    page.locator('#read').evaluate('i=>i.open=true'); page.locator('#text').wait_for(state='visible')
                    assert page.evaluate('document.documentElement.scrollWidth<=innerWidth')
                    page.locator('#read').evaluate('i=>i.open=false'); page.locator('#text').wait_for(state='hidden')
                page.set_viewport_size({'width':1280,'height':800})
            page.locator('#open').click();page.locator('#text').wait_for(state='visible');assert page.locator('#text').inner_text().count('灯穗港')>=1
            page.locator('#read summary').click();page.locator('#text').wait_for(state='hidden')
            page.evaluate('''()=>{Object.defineProperty(navigator,'clipboard',{configurable:true,value:{writeText:async()=>{throw Error('blocked')}}});document.execCommand=()=>false}''')
            page.locator('#prompt .copy').click();page.locator('#raw').wait_for(state='visible');assert page.locator('#raw').evaluate('e=>e.selectionStart===0 && e.selectionEnd===e.value.length')
            assert not checks['external'] and not checks['errors'],checks
            checks['tests']=['mode','keyboard','drag','zoom','shot-select','open-prompt','collapse-prompt','copy-text-exact-mock','manual-fallback','no-network','images-loaded']
            checks['page_sha256']=hashlib.sha256(HTML.read_bytes()).hexdigest();checks['version']=browser.version
        finally:
            context.close()
    print('PASS',n,'views',len(checks['layout']),'widths',checks['errors'],'external requests',checks['external']);
    (HERE/('预检结果.json' if PRE else '浏览器验收.json')).write_text(json.dumps(checks,ensure_ascii=False,indent=2),'utf-8')
if __name__=='__main__':run()