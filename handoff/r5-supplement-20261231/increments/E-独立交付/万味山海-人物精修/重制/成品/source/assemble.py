from localmodel import *
reserve()
def read(path):return path.read_text('utf-8-sig')
def write(name,s):
    target=DEST/name
    if target.exists():
        print('Preserving authored file',name)
        return
    with target.open('x',encoding='utf-8',newline='\n') as f: f.write(s)
base=HEAD/'overlay'/'voyage'
face=read(base/'portrait.gd').replace('var was_close := false','var was_close := false\nvar detail_initialized := false')
face=face.replace('func tick(dt:float,local:Vector3,dist:float,clock:float) -> void:\n    if not eye: return','func sync_distance(dist:float) -> void:').replace('if close!=was_close:', 'if not detail_initialized or close!=was_close:').replace('        was_close=close\n    if not close: return', '''        was_close=close
        detail_initialized=true

func tick(dt:float,local:Vector3,dist:float,clock:float) -> void:
    sync_distance(dist)
    if not eye or not was_close: return''')
assert 'detail_initialized=true' in face
write('portrait.gd',face)
write('portrait.gdshader',read(base/'portrait.gdshader'))
script=read(ROOT/'角色制作/overlay/voyage/neighbors.gd')
script=script.replace('const MODELS :=','''const COSTUME := preload("res://voyage/costume.gd")
const POISE := preload("res://voyage/poise.gd")
const MODELS :=''')
script=script.replace('node.rotation.y=previous.node.rotation.y if previous else FACING[i]','node.rotation.y=FACING[i]')
script=script.replace('\tlive[i]={"node":node,"anim":anim,"file":asset(i),"portrait":PORTRAIT.new(node,IDS[i])}', '''\tvar portrait:=PORTRAIT.new(node,IDS[i])
\tvar costume:=COSTUME.new(node,asset(i).get_file().get_basename())
\tvar at_mount:=node.position.distance_to(game.pos)
\tportrait.sync_distance(at_mount)
\tcostume.sync_distance(at_mount)
\tvar motion:=POISE.new()
\tportrait.rig.add_child(motion)
\tmotion.setup(portrait.rig,IDS[i])
\tif previous: motion.transfer(previous.motion)
\tlive[i]={"node":node,"anim":anim,"file":asset(i),"portrait":portrait,"costume":costume,"motion":motion}''')
script=script.replace('''\tif game.mode!=game.WALK or game.traveling:
\t\treturn
\tvar best:=2.86''','''\tvar interactive:bool=game.mode==game.WALK and not game.traveling
\tvar best:=2.86''')
a=script.index('\t\tvar turn:=');b=script.index('\t\tif dist<best',a)
script=script[:a]+'''\t\tvar row:Dictionary=live[i]
\t\trow.costume.sync_distance(dist)
\t\tvar reply:float=game.running_time-until+4.3 if interactive and talking==i and until>game.running_time else -1.
\t\trow.motion.follow(dt,diff,delta.y,dist,game.running_time,reply,interactive)
\t\tif not interactive:
\t\t\trow.portrait.sync_distance(dist)
\t\t\tcontinue
\t\trow.portrait.tick(dt,delta.rotated(Vector3.UP,-FACING[i]-row.motion.facing()),dist,game.running_time)
'''+script[b:]
assert 'portrait.rig.add_child' in script
write('neighbors.gd',script)
