from deliver import *
safe_space(10);verify_info();R=ROOT;T=ROOT/'验收工具';data=read(O/'实拍索引.json');print([(i['id'],len(i['views'])) for i in data]);assert sum(len(i['views']) for i in data)==69
(R/'03 人物对照.html').write_text((T/'gallery.template.html').read_text('utf-8').replace('__PEOPLE__',json.dumps(data,ensure_ascii=False,separators=(',',':'))),'utf-8')
p=ROOT/'人物画质提升提示词.md';text=p.read_text('utf-8-sig');text=text.replace('保留原创国风美食拟人的年龄感、头身比、脸型、发型、主色、食材意象与随身道具。视频只用于参考制作和验收方法。','保留原创国风美食拟人的年龄感、五官辨识度、发型、主色、食材意象和随身道具。以参考视频的精细三维动漫成品质感和多角度验收方法为目标。')
if '## 收身和表演' not in text:text=text.replace('## 先对照实机，再动模型','''## 收身和表演先过关

从正面、斜侧和侧面看人物是否显得厚重。单独收肩线、腰部衣片、过厚的袖筒、裤腿和面颊下缘，适量提高骨盆，保留鞋底位置、关节体积和食材特有的轮廓。高马尾、披风、肩甲、裙摆、长柄道具各有自己的空间。重新计算骨架、逆绑定和位移动画，逐个核对单手、双手握持以及换装。不要整体压扁、拉长画面或统一复制一个身形。

人物要像正在跟来客交流。设计发现玩家、迎上视线、回应、等候、收势五个阶段。眼睛先注意到人，头颈接着转，胸肩缓慢跟上，发梢稍晚停稳。待机时有呼吸、短暂移开视线和自然眨眼。问候时眉眼、嘴角、上下唇和点头各自按台词推进，停顿时合口，落句后留一点笑意。手持道具时用空闲的手自然挥动，双手正忙的角色靠眼神和点头回应。根据性格分别控制动作幅度和时机，避免重复点头、持续摆动或多人同时眨眼。台词没有音频时用字词轻重与标点定节奏，说明实际覆盖程度。必须用连续实机片段验证，不能只交最漂亮的一帧。

## 先对照实机，再动模型''')
p.write_text(text,'utf-8');p=ROOT/'使用说明.md';p.write_text(p.read_text('utf-8').replace('再听一段文字问候','再看一句不同的问候'),'utf-8');print('Ready',len(data))
