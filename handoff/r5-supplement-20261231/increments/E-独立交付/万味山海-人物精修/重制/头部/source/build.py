"""Rebuild the independent overlay. No in-place edits of the game or imported resources."""
from wardrobe import *
import argparse,hashlib,gc,time

def digest(path): return hashlib.sha256(path.read_bytes()).hexdigest()
def verify(m):
    total=0
    for i,p in enumerate(m.parts):
        a,f=m.attr(i);n=len(a['POSITION']);assert all(len(x)==n and np.isfinite(x).all() for x in a.values());assert f.max()<n
        assert np.max(np.abs(a['WEIGHTS_0'].sum(1)-1.))<.0002,(m.name,i)
        assert np.min(a['WEIGHTS_0'])>=-.00001 and np.max(a['JOINTS_0'])<len(m.joints)
        total+=len(f)
    assert len(m.get(m.skin['inverseBindMatrices']))==len(m.joints)
    assert {clip['name'] for clip in m.doc['animations']} in ({'greet','idle'},{'greet','idle-loop'})
    return total

def build(src,dest):
    start=time.monotonic(); before=digest(src);m=Model(src);tri=m.faces_before;nprim=len(m.parts);y=edit_face(m);uv=finish(m)
    b_in=sum(m.views[im['bufferView']]['byteLength'] for im in m.doc.get('images',[]))
    m.save(dest);del m;gc.collect(); out=Model(dest);ntri=verify(out)
    b_out=sum(out.views[im['bufferView']]['byteLength'] for im in out.doc.get('images',[]));assert b_in==b_out
    print(src.stem,tri,'->',ntri,'faces',nprim,'->',len(out.parts),'surfaces',round(time.monotonic()-start,2),'s',flush=True)
    return {'id':src.stem,'eye_height_m':round(y,5),'source_sha256':before,'sha256':digest(dest),'old_bytes':src.stat().st_size,'new_bytes':dest.stat().st_size,'old_faces':tri,'faces':ntri,'old_surfaces':nprim,'surfaces':len(out.parts),'embedded_texture_bytes':b_in,'uv':uv}

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('original_play',type=Path);p.add_argument('overlay',type=Path);p.add_argument('actors',nargs='*');p.add_argument('--report',type=Path);args=p.parse_args()
    src=args.original_play.resolve()/'voyage'/'characters';dst=args.overlay.resolve()/'voyage'/'characters';assert src!=dst
    report=[]
    for name in args.actors or ROSTER:
        assert name in ROSTER
        report.append(build(src/(name+'.glb'),dst/(name+'.glb')));gc.collect()
    if args.report:args.report.write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf8')
