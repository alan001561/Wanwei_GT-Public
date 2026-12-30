from refit import *
ensure_root(600*1024**2);budget(False);reserve()
for nick in ['zongzi','tanghulu_winter','guihua']+[n for n in NICKS if n not in ['zongzi','tanghulu_winter','guihua']]:
 data=json.loads((HERE.parent/'proof'/(nick+'.json')).read_text('utf-8'))
 if 'speech' in data['proportion']:continue
 budget(False);fit(nick,True);gc.collect()
