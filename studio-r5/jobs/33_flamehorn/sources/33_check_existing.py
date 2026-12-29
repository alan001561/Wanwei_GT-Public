"""只读逐件复核。比较原有审计和运行文件，不启动 Blender，不生成或改写素材。"""
from pathlib import Path
import hashlib, json, math, struct, sys
from array import array
ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT/'project/districts/glass_deep/33_flamehorn'


def check(ok, message):
    if not ok:
        raise ValueError(message)


def read(f, fmt):
    return struct.unpack(fmt, f.read(struct.calcsize(fmt)))


def key(f):
    size, = read(f, '<I')
    check(1 <= size < 64, '非法名字长度')
    return f.read(size).decode('ascii')


def hash_file(path):
    with path.open('rb') as f:
        return hashlib.file_digest(f, 'sha256').hexdigest()


def check_meshes():
    audit = json.loads((ROOT/'proof/33_mesh_audit.json').read_text(encoding='utf8'))
    path = ASSETS/'33_craft.bin'
    expected = {p['id']:p for p in audit['parts']}
    count = triangles = vertices = 0
    with path.open('rb') as f:
        magic, version, n = read(f,'<4sII')
        check(magic == b'F33M' and version == 3 and n == len(expected) == audit['meshes'], '造物目录数量或版本不符')
        for _ in range(n):
            name = '33_'+key(f)
            check(name in expected, name+' 重复或审计缺失')
            obj = expected.pop(name)
            x,y,z,nv,ni = read(f,'<3fII')
            check(nv == obj['vertices'] and ni == 3*obj['triangles'], name+' 顶点或三角数量')
            check(math.dist((x,y,z),obj['origin']) < 2e-6, name+' 转轴')
            lo = [math.inf]*3
            hi = [-math.inf]*3
            for xyz in struct.iter_unpack('<3f', f.read(12*nv)):
                for i,v in enumerate(xyz):
                    check(math.isfinite(v),name+' 顶点不是有限数')
                    lo[i] = min(lo[i],v)
                    hi[i] = max(hi[i],v)
            check(math.dist(lo,obj['min']) < 1.2e-5 and math.dist(hi,obj['max']) < 1.2e-5, name+' 包围不符')
            normals = (math.hypot(*v) for v in struct.iter_unpack('<3f', f.read(nv*12)))
            shortest = min(normals)
            check(shortest > .96 and abs(shortest-obj['min_normal']) < 2e-6, name+' 法线')
            check(all(math.isfinite(v[0]) for v in struct.iter_unpack('<f', f.read(nv*8))), name+' UV')
            check(all(v in range(4,245,16) for v in f.read(nv*4)[3::4]), name+' 材质号')
            check(all(0 <= j[0] < nv for j in struct.iter_unpack('<I',f.read(ni*4))),name+' 索引越界')
            count += 1;vertices += nv;triangles += ni//3
        check(not f.read(1) and f.tell() == audit['bytes'], '造物文件结尾')
    check(not expected and vertices == audit['vertices'] and triangles == audit['triangles'],'总数不符')
    print('33_原件比对 网格', count,'顶点',vertices,'三角形',triangles,'轴心、包围、法线、索引及材质号符合审计')
    print(path.name,hash_file(path))


def check_audio():
    audit=json.loads((ROOT/'proof/33_audio_audit.json').read_text(encoding='utf8'))
    path=ASSETS/'33_sound.bin'
    expected={r['key']:r for r in audit['clips']}
    total=loops=0
    with path.open('rb') as f:
        magic,rate,n=read(f,'<4sII')
        check(magic==b'F33S' and rate==audit['sample_rate']==24000 and n==len(expected)==audit['count'],'声音目录或采样率不符')
        check(audit['channels']==1 and audit['bits']==16,'声道或位深不符')
        for _ in range(n):
            name=key(f)
            check(name in expected,name+' 重复或审计缺失')
            obj=expected.pop(name)
            frames,loop=read(f,'<II')
            check(obj['frames']==frames and loop==int(obj['loop']),name+' 帧数或循环')
            total+=frames;loops+=loop
            first=last=None
            power=peak=slopes=0
            remaining=frames
            while remaining:
                take=min(remaining,8192)
                samples=array('h');samples.fromfile(f,take)
                if sys.byteorder!='little':samples.byteswap()
                remaining-=take
                if first is None:first=samples[0]
                for x in samples:
                    power+=x*x
                    peak=max(peak,abs(x))
                    if last is not None:slopes+=(x-last)**2
                    last=x
            rms=math.sqrt(power/frames)/32768
            seam=abs(first-last)/32768
            slope=math.sqrt(max(0.,slopes/(frames-1)-((last-first)/(frames-1))**2))/32768
            check(abs(rms-obj['rms'])<=5.01e-6 and abs(peak/32768-obj['peak'])<=5.01e-6,name+' 音量')
            check(abs(seam-obj['seam_jump'])<=5.01e-7 and abs(slope-obj['slope_rms'])<=5.01e-7,name+' 首尾和差分')
            check(peak<32766 and rms>.002 and (not loop or seam<5*slope),name+' 削波、静音或循环跳变')
        check(not f.read(1) and not expected,'声音文件结尾')
    print('33_原件比对 声音',n,'循环',loops,'总采样帧',total,'秒',round(total/rate,5),'帧数、峰值、均方根、接缝和差分符合审计')
    print(path.name,hash_file(path))


if __name__=='__main__':
    check_meshes();check_audio()
    for name in ('33_mesh_audit.json','33_audio_audit.json'):
        print(name, hash_file(ROOT/'proof'/name))
