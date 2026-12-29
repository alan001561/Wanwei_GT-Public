from garden37 import *

if __name__=='__main__':
    pack=architecture()
    write_json(SRC/'masters'/'37_joinery.json',pack)
    for key,(title,func) in {**craft_pack(),**garden_pack()}.items():
        lods=[]
        for lod in range(3):
            g=Geo(lod)
            func(g)
            lods.append(g.save(key))
        pack[key]=dict(title=title,kind='props',lods=lods)
    write_json(SRC/'masters'/'37_catalog.json',pack)
    print('具名母件',len(pack),'网格',len(pack)*3)
    print('各档独立三角面',[sum(i['lods'][j]['triangles'] for i in pack.values()) for j in range(3)])
    for k,q in pack.items():
        scores=[o['triangles'] for o in q['lods']]
        if not (scores[0]>scores[1]>scores[2]): print('简化检查',k,scores)
        if q['lods'][0]['anchors']!=q['lods'][2]['anchors']: print('挂点检查',k)
