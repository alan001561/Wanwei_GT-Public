"""离线制作工序，只读同目录的本组 Python 母件。输出至本组 project 的临时区。"""
import json
from pathlib import Path

SRC=Path(__file__).resolve().parent
PARTS=['17_forms','17_orchard','17_valley','17_cellars','17_lives','17_sound']

def load_parts():
    for part in PARTS:
        path=SRC/(part+'.py')
        exec(compile(path.read_text(encoding='utf-8'),str(path),'exec'),globals())

def write_json(path,data):
    path.write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')

def prepare():
    STAGE.mkdir(parents=True,exist_ok=True)
    (STAGE/'.gdignore').touch()
    (RUN/'assets').mkdir(exist_ok=True)
    records=[]
    for builder in [orchard_objects,main_floors,village,hand_works]:
        for item in builder():
            record=item.save()
            records.append(record)
            print('母件',record['key'],record['verts'],record['faces'])
    names=[o['key'] for o in records]
    assert len(names)==len(set(names))
    write_json(STAGE/'index.json',records)
    write_json(JOB/'proof/17_shapes.json',records)
    write_json(RUN/'17_map.json',DOC)
    print('独立网格数',len(names),'三角面数',sum(o['faces'] for o in records))
    synthesize()

if __name__=='__main__':
    load_parts()
    prepare()
