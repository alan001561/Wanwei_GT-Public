from cycle import *
CAST='zongzi guihua tanghulu_winter tanghulu_spring youtiao hongshu guokui lvdou taohua ciba tangyuan hetao xueli tuanzi tangou'.split()
ensure_root(GB);proof=WORK/'fits';proof.mkdir(exist_ok=True)
entries=[]
for n in CAST:
 d=json.loads((ROOT/'重制/成品/proof'/(n+'.json')).read_text('utf-8')); check(d['result']==sha(PLAY/'voyage/characters'/(n+'.glb')),n+' changed');entries.append({'id':n,'eye_height_m':d['proportion']['eye_y']})
for mode in sys.argv[1:]:
    if mode=='sync':sync();continue
    budget(False);store(proof/'models.json',entries[:4] if mode=='pilot' else entries)
    if mode=='viewer':
        run('viewer_test',['--position','31000,31000','--max-fps','20','--resolution','1280x720','--audio-driver','Dummy','--script',ROOT/'验收工具/viewer.gd','--','review',WORK/'probe'],timeout=100);continue
    name='lids.gd' if mode=='lids' else 'workbench.gd';size='768x640' if mode=='lids' else '960x960'
    run('atelier_'+mode,['--audio-driver','Dummy','--disable-vsync','--position','31000,31000','--max-fps','40','--resolution',size,'--script',ROOT/'验收工具'/name,'--',proof,('all' if mode=='lids' else mode)],timeout=240)
    store(proof/(mode+'-id.json'),{'source':sha(WORK/'overlay.json'),'check':sha(ROOT/'验收工具'/name),'manifest':sha(PLAY/'ready.json')})
