from cycle import *
ensure_root(750*1024**2);budget(False)
out=WORK/'motion';out.mkdir(exist_ok=True);assert out.resolve()==out
rows=[]
for n in 'zongzi guihua tanghulu_winter tanghulu_spring youtiao hongshu guokui lvdou taohua ciba tangyuan hetao xueli tuanzi tangou'.split():
 data=json.loads((ROOT/'重制/成品/proof'/(n+'.json')).read_text('utf-8'));check(data['result']==sha(PLAY/'voyage/characters'/(n+'.glb')),n);rows.append(dict(id=n,eye_height_m=data['proportion']['eye_y']))
store(out/'roster.json',rows);source=ROOT/'验收工具/performance.gd'
run('performance',['--audio-driver','Dummy','--disable-vsync','--position','31000,31000','--max-fps','45','--resolution','640x640','--script',source,'--',out,out/'roster.json'],timeout=480)
store(out/'version.json',{'stage':sha(WORK/'overlay.json'),'script':sha(source),'manifest':sha(PLAY/'ready.json')})
