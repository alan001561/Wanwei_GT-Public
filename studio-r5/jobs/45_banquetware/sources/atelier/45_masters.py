"""可单件打开的米制 glTF 源件。只依赖本组原件，输出的所有资源 URI 均在母件目录中。"""
from kiln import *

OUT=SRC/'masters'
GLAZE=json.loads((ART/'45_glaze.json').read_text('utf8'))
FOOD=json.loads((ART/'45_courses.json').read_text('utf8'))
SETS={
    'noodles':('一席清汤 · 器与五层成品',
        [('v00',ORIGIN)]+[('d00_'+k,ORIGIN) for k in FOOD['menu'][0]['layers']]),
    'hands':('拿取 · 夹食与舀汤',
        [('sticks',ORIGIN),('ladle',(.114,0,.0)),('kettle',(.23,0,-.232))]),
    'stove':('用火 · 炉口与锅底',[('hearth',ORIGIN),('wok',(0,.845,0))]),
    'lantern':('照明 · 挂灯与流苏',[('lamp',ORIGIN)]),
    'board':('备菜 · 刀口落案',[('board',ORIGIN),('blade',(.123,.906,.127))])
}

def data_bank(name):
    return json.loads((ART/(name+'.json')).read_text('utf8'))
FEAST=data_bank('45_feast')
TOOLS=data_bank('45_implements')

class Study:
    def __init__(self,title,key,tier):
        self.buf=bytearray()
        self.root={'asset':{'version':'2.0','generator':'45_banquetware / 造物台 R5.1.0'},
             'scene':0,'scenes':[{'name':'45_'+title+' · '+['细胎','粗胎'][tier],'nodes':[]}],
             'buffers':[],'bufferViews':[],'accessors':[],'materials':[],'meshes':[],
             'nodes':[],'images':[],'textures':[],'extras':{'unit':'meter','axis':'+Y','lod':tier}}
        self.materials={}
        self.key=key
        self.tier=tier
        self.name='45_%s_%d'%(key,tier)
        self.report=[]

    def access(self,arr,kind,vecsize,normalized=False,extent=False):
        target=34963 if vecsize==1 else 34962
        align=(-len(self.buf))%4
        self.buf.extend(b'\0'*align)
        view=dict(buffer=0,byteOffset=len(self.buf),byteLength=int(arr.nbytes),target=target)
        self.buf.extend(arr.tobytes())
        desc={'bufferView':len(self.root['bufferViews']),'componentType':kind,'count':int(arr.shape[0]),
              'type':'SCALAR' if vecsize==1 else 'VEC'+str(vecsize)}
        if normalized:desc['normalized']=True
        if extent:
            desc['min']=arr.min(axis=0).tolist()
            desc['max']=arr.max(axis=0).tolist()
        self.root['bufferViews'].append(view)
        self.root['accessors'].append(desc)
        return len(self.root['accessors'])-1

    def image(self,k,suffix):
        name='45_%s_%s'%(k,suffix)
        uri='textures/'+name+'.png'
        assert (OUT/uri).is_file(),uri
        i=len(self.root['images'])
        self.root['images'].append({'name':name,'uri':uri})
        self.root['textures'].append({'source':i})
        return i

    def material(self,k):
        if k in self.materials:return self.materials[k]
        idx=len(self.root['materials'])
        off,size,n,title,rough,metal,emit,alpha,amplitude=GLAZE[k]
        al=self.image(k,'colorR');no=self.image(k,'normal')
        spec={'name':'45_'+k+'｜'+title,
            'pbrMetallicRoughness':{'baseColorTexture':{'index':al},
                'metallicFactor':metal,'roughnessFactor':rough},
            'normalTexture':{'index':no,'scale':amplitude*.55},
            'extras':{'source':k,'roughnessChannel':'baseColor.a','surfaceAlpha':alpha,
                'author':'45_banquetware'}}
        # glTF 漫反射 alpha 不能同时表达粗糙度和透明度。清汤单独用 RGB 釉色，
        # 从本组原始通道写入 glTF 的内嵌 PNG 数据，不改动任一原纹理。
        if alpha<1:
            with (ART/'45_glaze.bin').open('rb') as fd:
                fd.seek(off)
                raw=zlib.decompress(fd.read(size))[:4*n*n]
            data=np.frombuffer(raw,'u1').reshape(n,n,4)[:,:,:3]
            def png_chunk(tag,buf):
                return struct.pack('>I',len(buf))+tag+buf+struct.pack('>I',zlib.crc32(tag+buf))
            rgb_bytes=b''.join(b'\0'+r.tobytes() for r in data)
            image=b'\x89PNG\r\n\x1a\n'+png_chunk(b'IHDR',struct.pack('>IIBBBBB',n,n,8,2,0,0,0))+\
                  png_chunk(b'IDAT',zlib.compress(rgb_bytes,5))+png_chunk(b'IEND',b'')
            self.buf.extend(b'\0'*((-len(self.buf))%4))
            self.root['images'][al]={'name':'45_'+k+'_rgb','bufferView':len(self.root['bufferViews']),'mimeType':'image/png'}
            self.root['bufferViews'].append({'buffer':0,'byteOffset':len(self.buf),'byteLength':len(image)})
            self.buf.extend(image)
            spec.update(alphaMode='BLEND')
            spec['pbrMetallicRoughness']['baseColorFactor']=[1,1,1,alpha]
        if emit:
            spec.update(emissiveTexture={'index':al},emissiveFactor=[min(1.,emit),.32,.067])
        if k in ('skin','leaf','paper','silk','grain'):spec['doubleSided']=True
        self.root['materials'].append(spec)
        self.materials[k]=idx
        return idx

    def add_piece(self,part,offset):
        k='45_%s_%d'%(part,self.tier)
        food=k in FEAST
        table=FEAST if food else TOOLS
        meta=table[k]
        with (ART/('45_feast.bin' if food else '45_implements.bin')).open('rb') as file:
            file.seek(meta['at'])
            raw=zlib.decompress(file.read(meta['size']))
        assert len(raw)==meta['raw']
        mesh={'name':k,'primitives':[]}
        node={'name':k,'mesh':len(self.root['meshes']),'extras':{'sourceKey':k,'unit':'meter','lod':self.tier}}
        nodes=self.root['nodes']
        def attach(n):
            nodes.append(n)
            return len(nodes)-1
        uid=attach(node)
        if any(offset):
            uid=attach({'name':k+'_station','translation':list(offset),'children':[uid]})
        self.root['scenes'][0]['nodes'].append(uid)
        self.root['meshes'].append(mesh)
        paths={sid:k+'__'+sid[3:] for sid in meta['sockets']}
        for key,v in meta['sockets'].items():
            # glTF 读入器会改名同场同名的筷柄和勺柄，导出时主动限定所属器具。
            child=attach({'name':paths[key],'translation':v,'extras':{'socket':key,'parentKey':k}})
            node.setdefault('children',[]).append(child)
        start=0
        for mat,n,ni,run in meta['s']:
            v,normals,uv,tri,start=load_part(raw,start,n,ni)
            colors=np.zeros((n,3),dtype='<u2')
            old=0
            for last,tint in run:
                col=np.array(rgb(tint))/255.
                col=np.where(col<=.04045,col/12.92,((col+.055)/1.055)**2.4)
                colors[old:last]=np.round(col*65535).astype('<u2')
                old=last
            # VEC4 保持四字节对齐。位置和法线使用原始 32 位米制数据。
            four=np.full((n,4),65535,dtype='<u2')
            four[:,:3]=colors
            assert int(tri.max())<65535
            attrs={'POSITION':self.access(v,5126,3,extent=True),'NORMAL':self.access(normals,5126,3),
                   'TEXCOORD_0':self.access(uv,5126,2),'COLOR_0':self.access(four,5123,4,True)}
            mesh['primitives'].append({'attributes':attrs,'indices':self.access(tri.astype('<u2').ravel(),5123,1),
                                       'material':self.material(mat)})
        assert start==len(raw)
        self.report.append({'key':k,'bounds_m':[meta['min'],meta['max']],
                            'size_m':[round(b-a,6) for a,b in zip(meta['min'],meta['max'])],
                            'scale':[1,1,1],'rotation':[0,0,0],'sockets':meta['sockets'],'socket_names':paths,
                            'material':[s[0] for s in meta['s']]})

    def save(self):
        data=self.name+'.bin'
        self.root['buffers'].append({'uri':data,'byteLength':len(self.buf)})
        put_source(OUT/data,self.buf)
        out_json(OUT/(self.name+'.gltf'),self.root)
        return {'gltf':self.name+'.gltf','tier':self.tier,'pieces':self.report}

def verify():
    used=set()
    count=triangles=hooks=0
    for key in SETS:
        for tier in [0,1]:
            path=OUT/('45_%s_%d.gltf'%(key,tier))
            doc=json.loads(path.read_text('utf8'))
            assert doc['asset']['version']=='2.0'
            buf=(OUT/doc['buffers'][0]['uri']).read_bytes()
            assert len(buf)==doc['buffers'][0]['byteLength']
            def access(idx):
                acc=doc['accessors'][idx]
                view=doc['bufferViews'][acc['bufferView']]
                t={5126:'<f4',5123:'<u2'}[acc['componentType']]
                dim={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[acc['type']]
                assert view['byteOffset']%4==0 and view['byteLength']==acc['count']*dim*np.dtype(t).itemsize
                v=np.frombuffer(buf,t,acc['count']*dim,view['byteOffset']).reshape(-1,dim)
                assert np.isfinite(v).all()
                return v
            for im in doc['images']:
                if 'uri' in im:
                    assert im['uri'].startswith('textures/45_') and (OUT/im['uri']).is_file()
                    used.add(im['uri'])
                else:
                    view=doc['bufferViews'][im['bufferView']]
                    assert buf[view['byteOffset']:view['byteOffset']+8]==b'\x89PNG\r\n\x1a\n'
            for node in doc['nodes']:
                if 'mesh' not in node:continue
                assert not {'scale','translation','rotation','matrix'}&node.keys()
                mesh=doc['meshes'][node['mesh']]
                k=mesh['name']
                meta=FEAST[k] if k in FEAST else TOOLS[k]
                sockets={doc['nodes'][j]['extras']['socket']:doc['nodes'][j]['translation'] for j in node.get('children',[])}
                assert sockets==meta['sockets']
                hooks+=len(sockets)
                count+=1
                verts=[]
                for p in mesh['primitives']:
                    attr=p['attributes']
                    assert 'material' in p and doc['materials'][p['material']]['name'].startswith('45_')
                    v=access(attr['POSITION']);normals=access(attr['NORMAL'])
                    assert len(v)==len(normals)==len(access(attr['TEXCOORD_0']))==len(access(attr['COLOR_0']))
                    assert np.max(abs(np.linalg.norm(normals,axis=1)-1.))<.00002
                    tri=access(p['indices'])
                    assert len(tri)%3==0 and tri.max()<len(v)
                    triangles+=len(tri)//3
                    verts.append(v)
                v=np.concatenate(verts)
                assert np.allclose(v.min(axis=0),meta['min'],atol=.000002)
                assert np.allclose(v.max(axis=0),meta['max'],atol=.000002)
    report={'格式':'glTF 2.0','用途':len(SETS),'双档文件':len(SETS)*2,'独立网格含两档':count,
            '三角面含两档':triangles,'挂点含两档':hooks,'外置纹理去重':len(used),'回读':'逐件边界、法线、索引、颜色、UV、挂点、材质、相对依赖'}
    out_json(PROOF/'45_portable.json',report,2)
    print(json.dumps(report,ensure_ascii=False))

if __name__=='__main__':
    import sys
    if '--check' not in sys.argv:
        items={}
        for key,(title,parts) in SETS.items():
            items[title]=[]
            for tier in [0,1]:
                study=Study(title,key,tier)
                for part,offset in parts:study.add_piece(part,offset)
                items[title].append(study.save())
        out_json(OUT/'45_measure.json',items,2)
    verify()
