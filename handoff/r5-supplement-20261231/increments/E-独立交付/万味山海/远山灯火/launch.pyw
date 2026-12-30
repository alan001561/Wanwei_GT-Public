from ctypes import windll
import sys
try:
 from stage import run,exclusive
 with exclusive():
  result=run('play','play',[])
  if result:raise RuntimeError('游戏退出，返回值 %d。请查看独立试玩目录下的 evidence/play/engine.log。'%result)
except Exception as error:
 windll.user32.MessageBoxW(0,str(error),'万味山海 · 远山灯火',48)
 sys.exit(1)
