"""从母件、运行实例与实际音频生成本组原件清册。无需外部包或网络。"""
import hashlib
import json
from pathlib import Path
import wave

ROOT = Path(__file__).resolve().parents[2]
OWNER = '40_bluecloth'
VERSION = 'R5.40.1'

def load(rel):
    return json.loads((ROOT/rel).read_text(encoding='utf-8-sig'))

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def generate():
    if (ROOT/'ready.json').exists():
        raise RuntimeError('固定版保持只读，请在制作根重建')
    models=load('sources/design/40_models.json')
    hashes=load('sources/design/40_geometry.json')
    used=load('proof/40_instances.json')
    channels=load('sources/masters/40_channels/40_channels.json')['材质场']
    sound=load('proof/40_audio.json')
    archive=load('proof/40_blender_readback.json')
    palette=load('sources/atelier/40_palette.json')
    assert {m['key'] for m in models}==set(hashes)==set(used['原件'])
    assert set(palette)==set(used['基础材质'])
    assert set(channels)==set(used['贴图'])
    assert len(hashes)==archive['根件']==38 and len(channels)==archive['嵌入贴图']==14
    assert sum(len(m['hooks']) for m in models)==archive['挂点']
    assert len({h for row in hashes.values() for h in row.values()})==76
    assets=[]
    handbook=['# 二十盏灯和八件伞帘','',
        '名称对应工坊收藏夹及市街互动提示，尺寸取原尺近档的局部轴对齐包围，依次为 X、Y、Z，单位米。灯色为 sRGB，色温为美术标定值。色温与光强倍率各自可改，灯色不经色温二次换算。','',
        '|编号与灯名|外廓（米）|灯色|色温 K|光强倍率|近档三角|远档三角|','|---|---|---|---:|---:|---:|---:|']
    for model in models:
        key=model['key']
        assert used['原件'][key]>0
        row={'编号':key,'名称':model['title'],'类别':'模型','来源':'sources/masters/40_靛雨灯街_工坊.blend',
             '运行近档几何sha256':hashes[key]['high'],'运行远档几何sha256':hashes[key]['low'],
             '实例数':used['原件'][key],'挂点':list(model['hooks']),'局部尺寸米':model['size']}
        assets.append(row)
        if model['family']=='lights':
            t=model['traits']
            dims=' × '.join(f'{v:g}' for v in model['size'])
            handbook.append(f"|{key[-2:]} {model['title']}|{dims}|`{t['colour']}`|{t['kelvin']}|{t['energy']:.2f}|{model['triangles']}|{model['low_triangles']}|")
    handbook.extend(['','灯钩在每件原点，焰心挂点决定局部光位置。`40_life.gd` 的 STOPS 固定实装悬高。`40_district.gd` 按距离选完整档最近六盏或轻量档最近三盏，灯芯和绢面分别随明灭变化。','',
                     '|编号与伞帘|裁片用途|原宽（米）|布长或出挑（米）|挂点|近档三角|远档三角|','|---|---|---:|---:|---|---:|---:|'])
    cuts={'roll':'升帘','umbrella':'随身伞','gutter':'中缝汇流','split':'对开门帘','petal':'侧角收水','saddle':'弦棚中泄','fringe':'流苏绢帘','vault':'拱棚侧泄'}
    for model in models:
        if model['family']=='silk':
            t=model['traits']
            handbook.append(f"|{model['key'][-2:]} {model['title']}|{cuts[t['cut']]}|{t['width']}|{t['depth']}|{'、'.join(model['hooks'])}|{model['triangles']}|{model['low_triangles']}|")
    handbook.extend(['','单件全量坐标、原点、材质表、近远档结构和灯型截面见 `40_models.json` 与 `../atelier/` 下对应制件程序。每档逐面几何摘要见 `40_geometry.json`。',''])
    (ROOT/'sources/design/40_灯谱与裁布.md').write_text('\n'.join(handbook),encoding='utf-8')
    for key,item in channels.items():
        name='sources/masters/40_channels/'+item['file']
        assert digest(ROOT/name)==item['sha256']
        assets.append({'编号':'40_'+key,'名称':key,'类别':'数据贴图','来源':name,
            '像素':[item['width'],item['height']],'sha256':item['sha256'],
            '使用配方':[k for k,v in palette.items() if v[0]==key]})
    for key,item in sound.items():
        name=f'project/demo/40_audio/40_{key}.wav'
        with wave.open(str(ROOT/name),'rb') as f:
            assert f.getframerate()==24000 and f.getnchannels()==1 and f.getsampwidth()==2
            assert abs(f.getnframes()/24000.-item['秒'])<.0002
        assets.append({'编号':'40_'+key,'名称':item['内容'],'类别':'原创乐句' if key=='music' else '原创声音',
            '来源':name,'循环':item['循环'],'sha256':digest(ROOT/name)})
    assert len(assets)==63 and len({i.get('sha256',i.get('运行近档几何sha256')) for i in assets})==63
    result={'版本':VERSION,'制作组':OWNER,'范围':'本组原创，供本项目交接和复验。未引入第三方美术或声音原件，无外部素材再许可。',
        '统计':{'自制唯一原件':len(assets),'模型':len(models),'贴图':len(channels),'声音含乐曲':len(sound),
                '引擎独立演示已引用':len(assets),'正式游戏已集成':0,'正式游戏可体验':0,
                '外部已查明摘要与许可的唯一原件':0,'外部素材取得':0,'外部素材入包':0,'外部引擎实例化':0,'外部正式游戏可体验':0,
                '模型实例仅供核对':sum(used['原件'].values())},
        '计数方法':'近远档几何按同一原件归并。几何摘要顺序为各材质面的顶点、法线、UV、第二 UV、索引。音频与贴图按文件摘要去重。',
        '原件':assets}
    dest=ROOT/'licenses'
    dest.mkdir(exist_ok=True)
    (dest/'40_assets.json').write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print('40 清册核对',result['统计'])

if __name__=='__main__':
    generate()
