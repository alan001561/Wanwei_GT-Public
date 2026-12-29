"""生成步行面、岩层、水脉、温室与小件。只写本组临时数值源和项目数据。"""
from rv27_objects import *
from rv27_hub import make_hub
from rv27_pilgrim import wheels,bend_stop,outcrop

def main():
    d=District()
    local_library(d)
    ground,rows,outlines,paths,upper=world_path()
    d.put(ground,'walkable',O,0,'path',False,True)
    for i,t in enumerate(rows): tunnel(d,i,t)
    for key,spans in outlines.items():basin(d,key,spans)
    make_hub(d)
    skywalk(d,upper)
    wheels(d)
    for i,row in enumerate(rows):bend_stop(d,i,row)
    outcrop(d)
    d.settle(ground)
    geometry=d.as_data()
    geometry['paths']=paths
    geometry['pads']={k:[roundv(v[0]),v[1],v[2]] for k,v in PADS.items()}
    geometry['seams']={k:{'id':g,'p':roundv(p),'out':roundv(axis),'profile':PROFILE,'material':'deep_slate_01'} for k,(g,p,axis) in SEAMS.items()}
    geometry['assets']=list(d.assets.values())
    write_json(MODULE/'data/27_terrain.json',geometry)
    print('环境网格',len(d.assets),'三角面',sum(t['f'] for t in d.assets.values()))
    print('驻点',len(d.sites),'碰撞体',len(d.boxes),'独立布景',len(d.pieces),'群落',len(d.batches),'植石实例',sum(len(v) for v in d.batches.values()))
    for k,v in d.assets.items():
        if k.startswith(('valley','runoff','ravine','arch')):assert v['f']>0
    print('地面三角数',len(ground.f),'路心长度',round(sum(p['length'] for p in paths),3))
if __name__=='__main__':main()
