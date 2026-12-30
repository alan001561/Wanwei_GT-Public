"""将同一份游戏人物、正文、实景、音源与风物出处编入一个离线读本。"""
from pathlib import Path
import base64,html,json,re,sys,hashlib
root=Path(__file__).resolve().parents[1]
li=root/'jobs/01_assembly/project/voyage/liuhuo'
photos=root/'验收/读本选景'
def text(p): return p.read_text(encoding='utf-8-sig')
def esc(s):return html.escape(s,quote=True)
def data(p,mime):return 'data:'+mime+';base64,'+base64.b64encode(p.read_bytes()).decode('ascii')
photos_used=set()
sequences={
  0:('两碗之间',['筷尖先落在盛米线的浅碗里。','手腕一提，白米线离开碗底。','筷子移向汤碗，米线仍牵着两头。','桥还搭着。先别把浅碗收走。','手腕向汤碗这边一让。','最后几缕米线落进汤。','筷尖一松，碗可以端走了。']),
  4:('看托面那只手',['面团托稳，刀刃向前。','刀手一送，托面手仍留在原处。','第一片离刀，向锅里飞去。','落水比出刀迟一拍。','刀手再向前，左手托面依旧稳当。','停一停，留出等回声的空当。','最后一片下锅，隔船的人接班。']),
  5:('看圆勺怎样接丸',['两手凑近，圆勺来到虎口下。','丸子从虎口冒出来。','勺子迎上去，接住一丸。','丸子坐稳，轮到勺子往下送。','勺沿一斜，丸子滑出。','一粒下水，勺子空了。','第二粒也接住了。谁还没来吃？'])}
def gallery(j):
    if j not in sequences:return ''
    title,captions=sequences[j]
    cells=''.join(figure(f'{j}-0-{t:02d}',caption) for t,caption in enumerate(captions))
    return f'<details class="steps"><summary>看手艺 · {title}</summary><div class="frames">{cells}</div><div class="stepbar"><button type="button" data-step="-1">‹ 上一刻</button><output aria-live="polite">1 / 7</output><button type="button" data-step="1">下一刻 ›</button></div></details>' 
def shot(name,desc,hero=False):
    assert name not in photos_used,name
    photos_used.add(name)
    mode='fetchpriority="high"' if hero else 'loading="lazy" decoding="async"'
    detail=bool(re.fullmatch(r'[045]-0-0[0-6]',name))
    directory=root/'验收/九灶手艺' if detail else root/'验收/八方来信' if name.startswith('carp') else photos
    w,h=(960,540) if detail else (1280,720)
    return f'<img {mode} width="{w}" height="{h}" src="{data(directory/(name+".jpg"),"image/jpeg")}" alt="{esc(desc)}">'
def figure(image,caption):return f'<figure>{shot(image,caption)}<figcaption>{esc(caption)}</figcaption></figure>'
def fill(s,kw):return re.sub(r'@@(\w+)@@',lambda m:kw[m[1]],s)
def emphasis(s):return re.sub(r'\*\*(.+?)\*\*',r'<strong>\1</strong>',esc(s))
a=json.loads(text(li/'tales.json'));c=a['cooks'];l=a['locals']
places=json.loads(re.search(r'const PLACES := (\[.*?\])', text(root/'play/voyage/neighbors.gd'),re.S)[1]); assert len(places)==len(l)==14
facts=json.loads(text(root/'美术/风物.json'));assert [r['id'] for r in facts]==[r['id'] for r in c[:-1]]
chunks=text(root/'留火渡.md').split('\n## ')[1:];assert len(chunks)==10
figures={1:('harbor','灯穗港　／　栈桥在西，潮汤客栈在绞糖桥以东。'),2:('film0-0','余晚　／　“我还以为你是来收碗的。”'),3:('bay','半月湾　／　两排灶船，东头另泊着客栈的汤船。'),4:('market','留火渡　／　沿着长街走一遍，记下每一双动筷的手。'),7:('pantry0','北案　／　游双、阿炭、石砚、叶回、桑青、陶枝和杵哥。'),8:('film0-1','窗边那一席　／　这回，掌灯人也坐下了。'),9:('film0-2','头班船　／　隔着船窗，余晚先敲了两下。'),10:('film1-0','大风天　／　有人把整张桌子抬上小渡。')}
insert={1:'你拿着那张单子，在栈桥上站了很久。',2:'姑娘名叫余晚，是一碗潮汤。',3:'留火渡。',4:'掌灯人。',7:'“记得看见人家接牢了再松手。”',8:'她跑到灶边',9:'余晚坐在头班船',10:'最先动手的是蒙小桥'}
cast_by_ch=[[],[8,22],[0,1],[2,3],[4,5],[6,7],list(range(9,23)),[],[],[]]
fragments=[];toc=[];people=[];tiles=[];references=[];knots=[];fables=[];notes=[];chapter_names=[]
refs_md=['# 留火渡 · 灶边风物','八位掌灶人的故乡，沿用现实地名。海上八站、信鲤、掌灶人的身世、航印和交班暗号均为《万味山海》的故事设定。游戏取一处手艺让人试手，其余交给掌灶人。各地和各家做法会有差异。']
for j,row in enumerate(facts):
    who=c[j];refs=[(row['source'],row['url'])]
    if 'more' in row:refs.append((row['more'],row['other']))
    refs+=row.get('extras',[]);assert all(u.startswith('https://') for n,u in refs)
    links=''.join(f'<li><a target="_blank" rel="noopener noreferrer" referrerpolicy="no-referrer" href="{esc(u)}">{esc(n)} ↗</a></li>' for n,u in refs)
    references.append(f'''<details class="place" id="source{j}"><summary><span class="seq">{j+1:02d}</span><span class="rplace">{esc(who['home'])}</span><b>{esc(who['food'])}</b><span class="plus"></span></summary><div class="body"><h3>{esc(row['topic'])}</h3><p>{esc(row['note'])}</p><button type="button" class="who-link" data-person="{j}">找{who['who']}聊聊 ›</button><ul class="sources">{links}</ul></div></details>''')
    refs_md.extend([f"## {who['home']} · {who['food']}\n\n**{row['topic']}**", row['note'],f"{who['who']}常去{who['port']}，你可以在留火渡跟着做一回。{who['hint']}", '\n'.join(f'- [{n}]({u})' for n,u in refs)])
refs_md.extend(['## 灯穗港 · 潮汤','潮汤是游戏原创菜。栈桥接鱼、客栈送汤、回港点亮归灯，延续《琉璃潮洲》原有先后。灶边最后一勺化成了余晚，头班船、月牙锅巴和一长一短的筷子都属于续篇。','小笼的褶线、月饼的八瓣纹样、奶食模上的蓝石和藕片的孔数都是角色造型选择。船上的吃食不代表统一规格。街坊十四份点心依照原游戏角色续写，手艺写的是他们自己的做法。','这些链接只用作风物阅读的出处。阅读故事和试玩均可离线，查阅原文需要联网。'])
(root/'风物考据.md').write_text('\n\n'.join(refs_md)+'\n',encoding='utf-8')
for j,r in enumerate(c+l):
    loc=(r['home']+'　·　'+r['port']) if j<8 else '灯穗港　·　潮汤客栈' if j==8 else '灯穗港　·　'+places[j-9]
    art='chef'+str(j) if j<9 else 'street%02d'%(j-9)
    img=shot(art,r['who']+'与一份'+r['food'])
    tiles.append(f'<button type="button" class="person" id="p{j}" data-person="{j}" aria-pressed="false"><span>{esc(r["who"])}</span><small>{esc(r["food"])}</small></button>')
    more=''
    if j<8:
        mail=shot('carp'+str(j),r['port']+' · 带着信的竹骨绢鲤')
        knots.append(f'<a href="#mail{j}" data-post="{j}"><span>{r["port"]}</span><small>给{r["who"]}</small></a>')
        more=f'''<details class="letter" id="mail{j}"><summary>拆一封{esc(r['port'])}的来信</summary>{mail}<p>{esc(r['letter'])}</p><div class="signed">{esc(r['sender'])}</div><small>{esc(r['clue'])}</small><div class="letterlinks"><a href="#post">回到信匣 ↑</a><a href="{('#mail'+str(j+1)) if j<7 else '#ninth'}">{('下一封 · '+c[j+1]['port']) if j<7 else '余晚的回信'} ›</a></div></details><a class="who-link" href="#source{j}">翻到{r['food']}的风物出处 ↓</a>'''
    elif j==8:
        more='<small>潮汤、灯穗港和这位掌灶姑娘，都从《万味山海》的故事里来。</small>'
    else:more=f'<small>收在换班簿里的，是{esc(r["gift"])}。回港走到{esc(places[j-9])}，面向{r["who"]}按 X 就能搭把手。</small>'
    people.append(f'''<section class="portrait" id="person{j}" aria-labelledby="personname{j}"><div class="scene">{img}<span class="caption">{esc(loc)}</span></div><div class="about"><h3 id="personname{j}">{r['who']} <span>{r['food']}</span></h3><h4>初来人间那一天</h4><p>{esc(r['origin'])}</p><h4>{esc(r['task'])}</h4><p>{esc(r['craft'])}</p><blockquote>{esc(r['again'])}</blockquote>{gallery(j)}{more}</div></section>''')
    fables.append(f"## {r['who']} · {r['food']}\n\n{loc}\n\n{r['origin']}\n\n**{r['task']}**\n\n{r['craft']}\n\n> {r['again']}"+(f"\n\n**{r['sender']}的信**\n\n{r['letter']}\n\n{r['clue']}" if j<8 else ''))
reply=''.join('<p>'+esc(line)+'</p>' for line in a['reply'])
postscript='## 信鲤与第九封回信\n\n'+a['carp']+'\n\n'+'\n\n'.join(a['reply'])
(root/'初来人间那一天.md').write_text('# 初来人间那一天\n\n'+ '在琉璃潮洲，替没能到场的人留的一份吃食，有时会化成人。长大以后，他们学会亲手做出自己来时的那一份。\n\n'+ '\n\n'.join([fables[8]]+fables[:8]+fables[9:]+[postscript])+'\n',encoding='utf-8')
for ch,chunk in enumerate(chunks,1):
    heading,rest=chunk.strip().split('\n',1);number,name=heading.split('　',1);chapter_names.append(name)
    tag='第'+number+'章' if ch<=8 else number
    toc.append(f'<a href="#ch{ch}"><small>{tag}</small>{name}</a>')
    frag=[f'<section id="ch{ch}" class="chapter" aria-labelledby="heading{ch}"><div class="overtitle"><i></i>{tag}<i></i></div><h2 id="heading{ch}">{name}</h2>']
    inserted=False
    for para in rest.strip().split('\n\n'):
        para=para.strip()
        if not para or para=='---': continue
        style='say' if para.startswith('“') else 'mark' if para.startswith('**') else 'drop' if para=='嗒。' else 'normal'
        frag.append(f'<p class="{style}">{emphasis(para)}</p>')
        if ch in insert and para.startswith(insert[ch]) and not inserted:
            frag.append(figure(*figures[ch]));inserted=True
        if ch==5 and para=='“所以最后那一下，要等。”':
            frag.append('<aside class="sound"><button type="button" data-chime><i></i>听一听交班的三声</button><span>两下问，一下答。</span></aside>')
        if ch==6 and para.startswith('她翻开新账簿。'):
            frag.append('<aside class="ledger"><div>灯穗港小渡　·　碗票</div><span>十三个来回</span><b>五十二文</b><span>掌灯人付讫</span><b>十二文</b><span>余款 · 两人撑渡一班</span><b>四十文</b><em>换<br>班</em></aside>')
        if ch==7 and para.startswith('纸背被糖黏住'):frag.append(figure('pantry1','南案　／　桂阿圆、宁团团、枣安、雪笙、茶丸、藕娘和唐小照。'))
        if ch==10 and para.startswith('“补帆铺。'):frag.append(figure('film1-1','小渡载着汤和一整桌夜饭，给还在当差的人送去。'))
    assert ch not in insert or inserted,ch
    if cast_by_ch[ch-1]:
        frag.append('<aside class="faces"><span>这一路遇见的人</span>'+''.join(f'<button type="button" data-person="{i}">{(c+l)[i]["who"]} ↗</button>' for i in cast_by_ch[ch-1])+'</aside>')
    if ch==8:frag.append('<aside class="fork"><a href="#ch9">等第三声 <span>读尾声 ↓</span></a><a href="#ch10">把桌子抬上船 <span>读另一夜 ↓</span></a></aside>')
    if ch==9:frag.extend([figure('film0-3','一刻换班　／　长桌上给掌灯人留了一副碗筷。'),'<div class="after"><a href="#ch10">假如风太大，听不见第三声呢？ ↓</a></div>'])
    if ch==10:frag.extend([figure('film1-2','桌随人走　／　灯穗港最短的一条航路。'),'<div class="after"><a href="#ch9">回到靠窗的座 ↑</a>　<a href="#meet">去认一认街坊 ↓</a></div>'])
    frag.append('</section>');fragments.append(''.join(frag))
kw=dict(knots=''.join(knots),carp=esc(a['carp']),reply=reply,font=data(root/'play/voyage/art/MaShanZheng-Regular.ttf','font/ttf'),license=esc(text(root/'play/voyage/art/OFL.txt')),audio=data(li/'answer.wav','audio/wav'),hero=shot('lights','夜色下的留火渡牌楼与两排船灶',True),toc=''.join(toc),chapters=''.join(fragments),cooks=''.join([tiles[8]]+tiles[:8]),locals=''.join(tiles[9:]),people=''.join(people),sources=''.join(references),footer=figure('film1-3','两份夜话都听过以后，仍能回渡口吃饭。'))
s=fill(text(root/'tools/reader.html'),kw)
assert not re.search(r'@@\w+@@',s) and len(photos_used)==66
p=root/'留火渡.html';p.write_text(s,encoding='utf8')
print('FOLIO',p.stat().st_size,'bytes',len(photos_used),'photos',len(people),'people',len(references),'sourced dishes',hashlib.sha256(p.read_bytes()).hexdigest()[:12])
