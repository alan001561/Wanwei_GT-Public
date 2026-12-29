"""仅调整本组已经生成的导入旁车文件。保留实际 UID，不触碰导入缓存。"""
from pathlib import Path
import re
out=Path(__file__).resolve().parents[1]/"project"
tiles=list((out/"districts/glass_deep/38_orchidshade/tile").glob("38_*.png.import"))
sounds=list((out/"demo/audio").glob("38_*.wav.import"))
assert len(tiles)==28 and len(sounds)==15
for p in tiles+sounds:
    before=p.read_text(encoding="utf8")
    text=before
    opts={"mipmaps/generate":"true","detect_3d/compress_to":"0","compress/mode":"0"} if p in tiles else {"compress/mode":"0"}
    for key,value in opts.items():
        text,n=re.subn(r"^"+re.escape(key)+r"=.*$",key+"="+value,text,flags=re.M)
        assert n==1
    if text!=before:p.write_text(text,encoding="utf8",newline="\n")
print("已核对 28 张材质贴图多级采样与 15 段无压缩原声。")
