"""独立制作台，输出可随机读取的分层食器与菜品。"""
from courses import *
from materials import make_maps,MAT
import sys

def run():
    bank=Bank('45_feast')
    if '--maps' in sys.argv or not (ART/'45_glaze.bin').is_file():
        make_maps()
    catalog={'vessels':FORMS,'moves':MOVES,'menu':[]}
    for i,title in enumerate(FORMS):
        for low in [False,True]:
            bank.add('45_v%02d_%d'%(i,low),vessel(i,low))
    for i,data in enumerate(MENU):
        record={'name':data[0],'vessel':data[1],'method':data[2],'say':data[3],'cold':data[4]}
        for low in [False,True]:
            dish=Dish(i,low)
            parts=dish.make()
            if not low: record.update(layers=list(parts.keys()),tip=dish.tip,water=dish.wet)
            else: assert record['layers']==list(parts) and record['tip']==dish.tip
            for layer,mesh in parts.items():
                key='45_d%02d_%s_%d'%(i,layer,low)
                bank.add(key,mesh)
        catalog['menu'].append(record)
    bank.close()
    assert not ({s[0] for obj in bank.index.values() for s in obj['s']}-set(MAT.keys()))
    out_json(ART/'45_courses.json',catalog,2)
    print('食器',len(FORMS),'成品',len(catalog['menu']),'技法',len(MOVES))
    if '--dishes' not in sys.argv:
        from kitchen import furnishings
        furnishings()
if __name__=='__main__': run()
