# -*- coding: utf-8 -*-
"""在工坊目录内重建选定单件或全部运行网格。"""
from q39_geometry import *
from q39_vessels import *
import sys

def build():
    items=[]
    for i,b in enumerate(BOWLS):items.append(('bowl%02d'%i,b[-1],bowl,i))
    for i,b in enumerate(DINGS):items.append(('ding%02d'%i,b[-1],ding,i))
    items.extend([('beast','双螭衔泉',beast,None),('valve','六辐调泉轮',valve,None),('stove','箍铜蓄炭灶',stove,None)])
    if (Path(__file__).with_name('q39_court.py')).exists():
        from q39_court import courtyard_items
        items.extend(courtyard_items())
    if (Path(__file__).with_name('q39_life.py')).exists():
        from q39_life import life_items
        items.extend(life_items())
    (ART/'39_surfaces.json').write_text(json.dumps(MATERIALS,ensure_ascii=False,indent=1),encoding='utf-8')
    ledger={}
    for key,title,fn,i in items:
        totals=[]
        for low in (False,True):
            path=ART/('39_'+key+('_low' if low else '')+'.39mesh')
            if len(sys.argv)==1 or key in sys.argv or not path.exists():
                w=Work(key,low)
                fn(w,i) if i is not None else fn(w)
                w.write()
            info,surfaces=read_mesh(path)
            assert set(surfaces)<=set(MATERIALS)
            assert sum(len(a[-1]) for a in surfaces.values())==info['triangles']
            for mat,(p,n,t,uv,tr) in surfaces.items():
                assert (tr>=0).all() and (tr<len(p)).all()
                assert np.isfinite(t).all() and np.isfinite(n).all()
                assert np.linalg.norm(n,axis=1).min()>.96,(key,mat,'法向异常')
                assert np.linalg.norm(t[:,:3],axis=1).min()>.96,(key,mat,'切向异常')
            if not low:
                ledger[key]={'title':title,'high':info}
            else:
                ledger[key]['low']=info
                assert info['hooks']==ledger[key]['high']['hooks'],key
                assert info['triangles']<ledger[key]['high']['triangles'],key
            totals.append(info['triangles'])
        print(key,title,totals,'米',ledger[key]['high']['size'])
    (JOB/'sources/masters/39_catalog.json').write_text(json.dumps(ledger,ensure_ascii=False,indent=1),encoding='utf-8')
    print('原件去重',len(ledger),'高档三角面总数',sum(v['high']['triangles'] for v in ledger.values()),'低档三角面总数',sum(v['low']['triangles'] for v in ledger.values()))
if __name__=='__main__':build()
