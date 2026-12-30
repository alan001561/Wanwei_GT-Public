"""仅取回本扩展 Godot 生成的导入元数据，不覆盖作者源代码。"""
from pathlib import Path
from assemble_story import PLAY,SOURCE,local_write
for p in (PLAY/'voyage/liuhuo').rglob('*'):
    if p.is_file() and (p.suffix in ('.uid','.import') or (p.suffix=='.png' and 'cast' in p.parts)):
        dest=SOURCE/p.relative_to(PLAY)
        if not dest.exists() or dest.read_bytes()!=p.read_bytes():
            print('collected',p.relative_to(PLAY))
            local_write(dest,p.read_bytes())
