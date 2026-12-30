"""只读验收。无需旧项目、编辑器、浏览器或网络。可将结果与验收/交付核验.json 对照。"""
from pathlib import Path
import hashlib,json,re,struct,sys,html
from collections import Counter
BASE=Path(__file__).resolve().parents[1]
P=BASE/'play'
V=BASE/'验收'
S=BASE/'jobs/01_assembly/project'

def need(value,what):
    if not value: raise ValueError(what)

def read(p):return p.read_text(encoding='utf-8-sig')
def load(p):return json.loads(read(p))
def sha(p):
    with p.open('rb') as f:
        h=hashlib.sha256()
        for data in iter(lambda:f.read(1024*1024),b''):h.update(data)
        return h.hexdigest()

def check_cast(p):
    with p.open('rb') as fp:
        sig,ver,length,size,chunk=struct.unpack('<4sIII4s',fp.read(20))
        need(sig==b'glTF' and ver==2 and length==p.stat().st_size and chunk==b'JSON',p.name)
        desc=json.loads(fp.read(size))
    clips={a['name']:a for a in desc['animations']}
    need({'idle','greet','cook'}<=clips.keys() and desc['skins'],p.name+' tracks')
    a=clips['cook']; seconds=max(desc['accessors'][s['input']]['max'][0] for s in a['samplers'])
    need(abs(seconds-4)<.002,p.name+' cook length')
    return {'seconds':seconds,'channels':len(a['channels']),'joints':len(desc['skins'][0]['joints'])}

def audit(recording=False):
    ready=load(P/'ready.json');rows=ready['files'];files={r['path']:r for r in rows}
    need(ready['edition']=='liuhuo' and len(files)==len(rows)==1299,'game manifest')
    need({p.relative_to(P).as_posix() for p in P.rglob('*') if p.is_file() and '.godot' not in p.parts and p!=P/'ready.json'}==set(files),'unlisted game files')
    imported=set();overlay=0
    for rel,e in files.items():
        p=P/rel
        need(p.resolve().is_relative_to(P) and p.is_file() and p.stat().st_size==e['bytes'] and sha(p)==e['sha256'],rel)
        if p.suffix=='.import':
            refs=re.findall(r'(?m)^path(?:\.\w+)?="res://(\.godot/imported/[^"\n]+)"',read(p))
            for ref in refs:
                dest=P/ref
                need(dest.resolve().is_relative_to(P) and dest.is_file() and dest.stat().st_size>0,ref)
                imported.add(ref)
    need(len(imported)>30,'game imported assets')
    for src in S.rglob('*'):
        if not src.is_file():continue
        rel=src.relative_to(S).as_posix();need(rel in files and files[rel]['sha256']==sha(src),rel);overlay+=1
    need(overlay==80,'overlay')
    names=read(P/'voyage/neighbors.gd');data=load(P/'voyage/liuhuo/tales.json');c=data['cooks'];l=data['locals'];actors=c+l
    for const,key in [('IDS','id'),('NAMES','food')]:
        need([r[key] for r in l]==json.loads(re.search(r'const '+const+r' := (\[.*?\])',names,re.S)[1]),'neighbors '+const)
    book=read(BASE/'留火渡.html');main=read(BASE/'留火渡.md');people=read(BASE/'初来人间那一天.md');sources=read(BASE/'风物考据.md')
    need(len(c)==9 and len(l)==14 and main.count('\n## ')==10,'chapter structure')
    for key in ['id','food','who','origin']:
        need(len({r[key] for r in actors})==23,'unique '+key)
    for r in actors:
        need(r['who'] in main and r['who'] in people and r['origin'] in people and html.escape(r['origin']) in book and r['answer'],r['who'])
    for r in c[:8]:
        need(r['sender'].startswith(r['port']) and r['letter'] in people and html.escape(r['letter']) in book,r['port'])
    for line in data['reply']:need(line in people and html.escape(line) in book,'last letter')
    prose=book.split('<article id="story"',1)[1].split('</article>',1)[0].replace('<strong>','').replace('</strong>','')
    for fragment in re.split(r'\n\s*\n',main):
        line=fragment.strip().replace('**','')
        if line and not line.startswith('#') and line!='---':need(html.escape(line) in prose,line[:21])
    refs=re.findall(r'\]\((https://[^)]+)\)',sources)
    need(len(refs)==19 and all(html.escape(url) in book for url in refs),'reading references')
    progress=load(V/'读本/离线核验.json');launch=load(V/'启动核验.json');shortcuts=load(V/'入口核验.json')
    need(progress['passed'] and progress['sha256']==sha(BASE/'留火渡.html') and progress['document']['decoded']==66,'reader validation')
    need(launch['gameManifest']==sha(P/'ready.json') and launch['launcherHash']==sha(BASE/'开始游戏.cmd') and launch['exitCode']==0,'launch validation')
    for link in shortcuts:need(sha(BASE/Path(link['target']).name)==link['fileSHA256'],'entry validation')
    logs={'whole_story-final':'LIUHUO COMPLETE PASS','check-final':'VOYAGE PASS','liuhuo-story_test-final':'LIUHUO STORY PASS','liuhuo-street_test-final':'LIUHUO STREET PASS','liuhuo-archive_test-final':'LIUHUO ARCHIVE PASS','liuhuo-technique_test-final':'KITCHEN VIEWS PASS','liuhuo-letter_test-reply':'LIUHUO LETTERS PASS','liuhuo-pointer_test-final':'LIUHUO POINTER PASS','liuhuo-pointer_test-wide':'LIUHUO POINTER PASS','liuhuo-site_check-dock':'LIUHUO DECK PASS','liuhuo-photo-final':'PHOTO PASS','liuhuo-photo-folio':'PHOTO PASS','sea_trial-final':'SEA TRIAL PASS','journey-final':'JOURNEY PASS','fair_test-final':'FIVE FAIRS PASS','sound_check-final':'SOUND PASS','neighbor_test-final':'GUESTS PASS','recovery_test-final':'RECOVERY PASS'}
    for name,token in logs.items():
        out=read(V/(name+'.log'));need(token in out and not re.search(r'(?m)^ERROR:|SCRIPT ERROR|^WARNING:|^FATAL| FAIL\b|ObjectDB instances leaked',out),name)
    full=read(V/'whole_story-final.log');need('automated=false' in full and full.count('\nPORT ')==8 and 'JOURNEY PASS failures=0 checks=709' in full,'new game run')
    tech={r['who']:check_cast(P/('voyage/liuhuo/cast/'+r['id']+'.glb')) for r in c}
    snaps={d:len(list((V/d).glob(ext)))for d,ext in [('九灶手艺','*.jpg'),('终验画面','*.png'),('读本选景','*.jpg'),('八方来信','*.jpg')]}
    need(list(snaps.values())==[61,70,37,28],'screenshot counts')
    kinds=Counter(r['kind'] for r in actors);need(len(kinds)==13,'kitchen types')
    for label in ['README.md','验收/结果.md']:
        src=BASE/label
        need(src.is_file(),label)
        for link in re.findall(r'\]\(([^)]+)\)',read(src)):
            if recording and src.parent/link==V/'交付核验.json':continue
            if not link.startswith(('https://','#')):need((src.parent/link).exists(),link)
    core=['开始游戏.cmd','engine/Godot_v4.8-stable_win64.exe','play/ready.json','play/voyage/liuhuo/tales.json','留火渡.md','留火渡.html','初来人间那一天.md','风物考据.md','THIRD_PARTY.md','README.md','tools/whole_story.gd','验收/whole_story-final.log','验收/读本/离线核验.json']
    return {'passed':True,'project':'01a2b229-3dde-79d3-a77f-d71561597f42','version':ready['version'],'base_snapshot':ready['base_snapshot'],'manifest_files':len(files),'manifest_bytes':sum(e['bytes'] for e in rows),'imported_targets':len(imported),'overlay':overlay,'new_files':sum(p.startswith('voyage/liuhuo/') for p in files),'kinds':kinds,'cast':tech,'screenshot_counts':snaps,'reading_sources':len(refs),'evidence':logs,'sha256':{rel:sha(BASE/rel) for rel in core}}

if __name__=='__main__':
    ref=V/'交付核验.json'
    record=sys.argv[1:]==['--record']
    status=audit(record)
    if record:
        with ref.open('x',encoding='utf8') as fp:json.dump(status,fp,ensure_ascii=False,indent=2)
    need(load(ref)==status,'delivery changed since acceptance')
    print(json.dumps(status,ensure_ascii=False,indent=2))
