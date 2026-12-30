"""离线读取人物验收清单中的游戏用 GLB。统计材质通道与双装的面部邻接关系。"""
from watch46 import BASE,TMP,SOURCE,read,guard,now,Path,collections,resource
from eye_depth_check import gl,records,triangles,mmap,digest
import json,math,sys
HERE=BASE/'人物结构基线'
EYELID={'lidRise','lidFall','lidDepth'}
LIP={'lipUp','lipDown'}

def collect_components(g):
    pts={};index={};pair=collections.defaultdict(set);layers=collections.defaultdict(set)
    def vertex(xyz):
        key=tuple(round(val*1000) for val in xyz)
        if key not in index:index[key]=len(index);pts[index[key]]=xyz
        return index[key]
    for p in g.doc['meshes'][0]['primitives']:
        mat=g.doc['materials'][p['material']]['name']
        if mat not in ('02_Peach','06_PorcelainInk','08_IrisLight'):continue
        local={}
        for i,(xyz,ww) in enumerate(records(g,p)):
            a=set(ww);assert ww
            if not a<=({'head','lidMask','iris.L','iris.R'}|EYELID|LIP):continue
            k=vertex(xyz);local[i]=k
            if a&EYELID:layers['lid'].add(k)
            if a&LIP:layers['lip'].add(k)
            if 'lidMask' in a:layers['eye'].add(k)
            if mat=='02_Peach' and a=={'head'}:layers['head'].add(k)
        for tri in triangles(g,p):
            if not all(i in local for i in tri):continue
            a,b,c=[local[i] for i in tri]
            for u,v in ((a,b),(b,c),(c,a)):
                if u!=v:pair[u].add(v);pair[v].add(u)
    groups=[];seen=set()
    for start in pts:
        if start in seen:continue
        route=[start];seen.add(start)
        for i in route:
            for n in pair[i]:
                if n not in seen:seen.add(n);route.append(n)
        groups.append(set(route))
    head=max(groups,key=lambda z:len(z&layers['head']))
    limits=[[round(fn(pts[i][j] for i in head),3) for fn in (min,max)] for j in range(3)]
    assert len(head)>1200 and limits[0][0]<-75 and limits[0][1]>75 and limits[1][0]<1410 and limits[1][1]>1480
    result=dict(main_points=len(head),limits_mm=limits)
    for field in ('lid','lip','eye'):
        part=layers[field];affected=[k for k in groups if k&part]
        result[field]=dict(weighted_positions=len(part),on_main=len(head&part),components=len(affected),
                           largest=max(len(k) for k in affected))
    return result

def analyze(row):
    src=row['model'];path=Path.from_uri(src) if src.startswith('file:') else BASE/src
    assert path.is_relative_to(BASE) or path.is_relative_to(SOURCE)
    assert path.is_file() and path.stat().st_size==row['bytes'] and digest(path)==row['sha256']
    with path.open('rb') as f,mmap.mmap(f.fileno(),0,access=mmap.ACCESS_READ) as src:
        g=gl.Binary(src);d=g.doc;primitives=[p for mesh in d['meshes'] for p in mesh['primitives']]
        info=dict(key=row['key'],name=row['name'],sha256=row['sha256'],triangles=row['triangles'],
                  parts=len(primitives),images=len(d.get('images',[])),textures=len(d.get('textures',[])))
        for attr in ('COLOR_0','NORMAL','TEXCOORD_0','TANGENT'):
            info[attr]=sum(attr in p['attributes'] for p in primitives)
        info['textured']=sum('baseColorTexture' in d['materials'][p['material']].get('pbrMetallicRoughness',{}) for p in primitives)
        if row['key'].startswith('tanghulu_'):info['connectivity']=collect_components(g)
    return info

def keep(name,data):
    guard();assert HERE.resolve()==HERE
    HERE.mkdir(exist_ok=True);path=HERE/name;assert path.resolve().parent==HERE and not path.is_symlink()
    if path.is_file():assert path.read_bytes()==data
    else:
        with path.open('xb') as f:f.write(data)

def run(write):
    guard()
    if min(resource.memory()[1:])<1024*2**20:return print('等待本机余量')
    rows=read(BASE/'人物验收数据.json')['rows'];assert len(rows)==15
    out=[analyze(row) for row in rows];n=sum(r['parts'] for r in out);uv=sum(r['TEXCOORD_0'] for r in out)
    no_uv=[r for r in out if not r['TEXCOORD_0']]
    assert len(no_uv)==11 and n==134 and uv==35 and all(r['parts']==r['COLOR_0']==r['NORMAL'] for r in out)
    print('已核实模型',len(out),'材质区',n,'UV',uv,'无 UV 模型',len(no_uv))
    for r in out[-2:]:print(r['name'],r['connectivity'])
    if not write:return
    info={'models':out,'summary':dict(parts=n,with_uv=uv,without_uv=n-uv,models_no_uv=len(no_uv)),
          'script':digest(TMP/'mesh_basis46.py'),'reader':digest(TMP/'eye_depth_check.py'),'glb_reader':digest(Path(gl.__file__))}
    lines=['# 人物建模与材质的对照起点','','检查对象为本机验收清单中的 15 套游戏模型。逐件核实文件摘要后读取材质、几何与骨骼，未改动原件。','','## 贴图与表面','','15 套都包含顶点色和法线。前 4 套具备第一套贴图坐标，其余 11 套共 99 个材质区没有第一套贴图坐标。UV 可以让纹样跟随裙片展开，适合对照缝口和花纹方向。没有 UV 仍可以使用顶点色或程序材质，单凭这个指标无法评价外观。','','| 造型 | 材质区 | 含 UV | 引用基础色贴图 | 内嵌图像条目 |','| --- | ---: | ---: | ---: | ---: |']
    for r in out:lines.append(f"| {r['name']} | {r['parts']} | {r['TEXCOORD_0']} | {r['textured']} | {r['images']} |")
    lines+=['','## 眼睑和嘴唇与面皮是否相连','','在头部相关材质中，按每个轴四舍五入到 0.001 毫米后将同位点合并，以三角形共享边的端点建立邻接。取头骨单独控制的皮肤点最多的一片，并检查其范围覆盖下巴、双颊和眉额。表格的分母是受对应骨骼影响的去重位置数，分子是其中与主面皮属于同一连通区域的位置数。','','| 造型 | 主面皮点数 | 眼睑相连 | 上下唇相连 | 眼球色层与眼白相连 |','| --- | ---: | ---: | ---: | ---: |']
    for r in out[-2:]:
        c=r['connectivity'];cells=[str(c[k]['on_main'])+' / '+str(c[k]['weighted_positions']) for k in ('lid','lip','eye')]
        lines.append(f"| {r['name']} | {c['main_points']} | "+' | '.join(cells)+' |')
    lines+=['','眼球独立转动是合理做法。眼睑和嘴唇与面皮分开时，需另查闭眼、微笑、张嘴时的接缝及肤面是否跟随。该结果反映游戏用三角网的连接关系，不能据此断定母件四边面布局、成片质量或所有姿势都会穿插。','','后续在同一视角和光照下依次比对灰模、布线、编号格纹与材质。局部原型需要证明和周边接口相连，角色原有控制、骨骼与动画能继续使用。','','[逐件记录与文件摘要](原模型.json)　[闭眼遮挡](../闭眼遮挡/说明.md)　[人物专项分工](../../人物专项分工.md)']
    keep('原模型.json',(json.dumps(info,ensure_ascii=False,indent=2)+'\n').encode())
    keep('说明.md',('\n'.join(lines)+'\n').encode())
    keep('mesh_basis46.py',(TMP/'mesh_basis46.py').read_bytes())

if __name__=='__main__':run(sys.argv[1:]==['--save'])
