from atelier_local import *
import argparse

def preview(names,views=('look','face','side'),folder='test',size=960,original=False):
    guard();cycle.budget();target=stage.safe(WORKING,folder);target.mkdir(exist_ok=True)
    def pick(filename):
        file=OUT/filename
        return str(file if file.is_file() and not original else OLD/filename)
    actors=[]
    for n in names:
        assert n in CAST
        actors.append({'id':n,'eye':base(n).eye,'path':pick('characters/'+n+'.glb')})
    store(target/'session.json',{'views':views,'cast':actors,'script':pick('portrait.gd'),'shader':pick('portrait.gdshader')})
    stage.run('hair_'+folder,['--audio-driver','Dummy','--disable-vsync','--position','31000,31000','--max-fps','34','--resolution',str(size)+'x'+str(size),'--script',HERE/'study.gd','--',target],timeout=170)
    log=(WORK/'logs'/('hair_'+folder+'.log')).read_text('utf-8')
    check(log.count('PREVIEW ')==len(actors) and 'SHADER ERROR' not in log,'材质或场景载入失败')
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('names',nargs='*');p.add_argument('-f',default='test');p.add_argument('-v',default='face,look,side');p.add_argument('-s',type=int,default=960);p.add_argument('-o',action='store_true');args=p.parse_args();preview(args.names or CAST,args.v.split(','),args.f,args.s,args.o)
