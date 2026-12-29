"""百榫悬廊。所有生成物以本工作根为准。"""
from pathlib import Path
import json

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / 'sources'
AREA = ROOT / 'project' / 'districts' / 'glass_deep' / '37_carvedbeam'
MESH = AREA / '37_form'
DATA = AREA / '37_field'
TEX = SRC / 'masters' / '37_surfaces'
for directory in (MESH, DATA, TEX):
    directory.mkdir(parents=True, exist_ok=True)

def write_json(path, data, compact=False):
    path.write_text(json.dumps(data, ensure_ascii=False, allow_nan=False,
        indent=None if compact else 2, separators=(',', ':') if compact else None) + '\n', encoding='utf-8')

MATS = [
    '杉木心材','朱漆榆','乌梢木','香楠',
    '潮青石','赤层岩','泥金灰泥','青黛瓦',
    '鎏金铜','织罗灯纱','麦饭','青釉',
    '石蕨','潭水','墨绿绦','烟霞绢'
]
CEDAR,RED,EBONY,NAN,SLATE,ROCK,EARTH,TILE,BRASS,LAMP,RICE,JADE,FERN,WATER,MOSS,SILK=range(16)
