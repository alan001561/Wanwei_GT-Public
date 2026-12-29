"""核对独立母件、贴图通道、声源和正式集成边界。只读已生成的像素与波形。"""
from pathlib import Path
from hashlib import sha256
import zlib,struct,json,sys
from collections import Counter
import numpy as np

root=Path(__file__).resolve().parents[2]
area=root/'project'/'districts'/'glass_deep'/'37_carvedbeam'
masters=root/'sources'/'masters'
report=root/'proof'
out=root/'licenses'/'37_assets.json'

def read(p):
    return json.loads(p.read_text('utf-8-sig'))

def png_data(path):
    raw=path.read_bytes()
    assert raw[:8]==b'\x89PNG\r\n\x1a\n'
    chunks=[]
    k=8
    while k<len(raw):
        n,tag=struct.unpack_from('>I4s',raw,k)
        body=raw[k+8:k+8+n]
        assert zlib.crc32(tag+body)==struct.unpack_from('>I',raw,k+8+n)[0]
        if tag==b'IHDR':
            w,h,bits,typ,compression,filtering,interlace=struct.unpack('>IIBBBBB',body)
            assert bits==8 and compression==filtering==interlace==0 and typ in (2,6)
        elif tag==b'IDAT':chunks.append(body)
        k+=12+n
    assert k==len(raw)
    channels={2:3,6:4}[typ]
    a=np.frombuffer(zlib.decompress(b''.join(chunks)),dtype='u1').reshape(h,1+w*channels)
    assert not a[:,0].any()
    return a[:,1:].reshape(h,w,channels)

def record(p):
    return dict(path=p.relative_to(root).as_posix(),sha256=sha256(p.read_bytes()).hexdigest(),bytes=p.stat().st_size)

def compile_register():
    catalog=read(masters/'37_catalog.json')
    reports=read(report/'37_report.json')
    official=reports['details']['assets']
    assert not reports['failures'] and set(official['keys'])==set(catalog)
    loaded=read(report/'37_blend_readback.json')
    assert set((k,n) for k,n,_,_ in loaded['instances'])=={(k,n) for k in catalog for n in range(3)}
    scene=read(area/'37_field'/'37_layout.json')
    count=Counter(r[0] for r in scene['objects'])
    names=[]
    engine_paths=set()
    high=set()
    material_ids=set()
    family={'plinth':'柱脚承重','post':'柱身承重','cluster':'承托挑檐','lintel':'搭榫横梁','pan':'覆瓦排水',
            'screen':'透格分光','pivot':'门扇转轴','leaf':'推门通行'}
    for key,s in sorted(catalog.items()):
        variant=s['lods'][0]
        for model in s['lods']:
            engine_paths.add(model['file'])
            material_ids.update(model['materials'])
        f=record(area/'37_form'/variant['file'])
        assert f['sha256'] not in high
        high.add(f['sha256'])
        use=family.get(s['kind'],'陈设及环境')
        if key.startswith('box'):use='持匣与归架'
        if key.startswith('relic'):use='留物阅读'
        if key in ('feast','rice','selection','bench'):use='食材木作交互'
        if not count[key]:assert key.startswith(('leaf','pivot','box')) or key=='rice',key
        names.append(dict(id='37_'+key,title=s['title'],use=use,source_family=s['kind'],
            high=f,low_files=[s['lods'][i]['file'] for i in (1,2)],mounts=list(variant['anchors']),
            sizes_m=[round(b-a,6) for a,b in zip(*variant['bounds'])],materials=variant['materials'],
            instanced_in_demo=True,integrated_into_host=False))
    deriv=read(masters/'37_district_meshes.json')
    assert set(deriv)==set(scene['parts'])
    for models in deriv.values():
        for variant in models:
            engine_paths.add(variant['file'])
            material_ids.update(variant['materials'])
    assert set(f.name for f in (area/'37_form').glob('*.m37'))==engine_paths
    assert len(material_ids)==16 and min(material_ids)==0 and max(material_ids)==15
    meta=read(masters/'37_materials.json')
    textures=[]
    color=png_data(area/'37_field'/'37_color.tex37')
    micro=png_data(area/'37_field'/'37_micro.tex37')
    assert color.shape==(2048,2048,3) and micro.shape==(2048,2048,4)
    for index,name in enumerate(meta['names']):
        paths=[masters/'37_surfaces'/f'37_{index:02}_{s}.png' for s in ('color','normal','roughness')]
        a,b,c=map(png_data,paths)
        assert a.shape==b.shape==c.shape==(480,480,3)
        slot=(index//4*512,index%4*512)
        v=(np.arange(512)-16)%480
        cols=color[slot[0]:slot[0]+512,slot[1]:slot[1]+512]
        rough=micro[slot[0]:slot[0]+512,slot[1]:slot[1]+512]
        assert np.array_equal(cols,a[v[:,None],v[None,:]])
        assert np.array_equal(rough[:,:,:2],b[v[:,None],v[None,:],:2])
        assert np.array_equal(rough[:,:,2],c[v[:,None],v[None,:],0])
        assert min(float(a.std()),float(b.std()),float(c.std()))>1.0
        textures.append(dict(id=index,title=name,files=list(map(record,paths)),atlas_matches=True,
                   verified_padding_pixels=16,channels='sRGB 本色，线性切线法线和粗糙度'))
    assert len(set(t['files'][0]['sha256'] for t in textures))==16
    audio=read(report/'37_sound_readback.json')
    sounds=[]
    for key,spec in sorted(audio.items()):
        path=area/'37_sound'/('37_'+key+'.pcm37')
        values=np.frombuffer(path.read_bytes(),dtype='<i2')
        assert len(values)==spec['samples'] and int(values[0])==int(values[-1])==0
        assert 0<max(abs(values))<22937
        sounds.append(dict(id='37_'+key,role={'song':'配乐','rain':'环境','spring':'环境'}.get(key,'动作'),
                          file=record(path),seconds=round(len(values)/24000,4),loop=spec['loop']))
    assert len(set(s['file']['sha256'] for s in sounds))==17
    return dict(owner='37_carvedbeam',version='R5.37.1',basis='本区受托原创。授权范围说明见同目录 37_使用与授权.md。',
        counts=dict(unique_masters=len(high),architectural_seven_families=sum(1 for v in names if v['source_family'] in family and v['source_family']!='leaf'),
           lod_forms=loaded['objects'],additional_groups_not_counted=len(deriv),runtime_mesh_files=len(engine_paths),
           static_placements=len(scene['objects']),material_sets=len(textures),mono_waves=len(sounds),
           external_files_adopted=0,human_models=0,host_integrated=0),masters=names,material_sets=textures,audio=sounds)

if __name__=='__main__':
    result=compile_register()
    if '--read' in sys.argv:
        assert read(out)==result
    else:
        assert not (root/'ready.json').exists()
        out.write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
    print('37 去重与通道回读',json.dumps(result['counts'],ensure_ascii=False))
