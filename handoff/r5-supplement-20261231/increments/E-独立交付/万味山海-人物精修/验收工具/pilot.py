from stage import *
import stage
model=WORK.parent/'万味山海-人物精修-角色验证'/'play'/'voyage'/'characters'/'zongzi.glb'
check(model.is_file() and sha(model)!=sha(SOURCE/'play'/'voyage'/'characters'/'zongzi.glb'),'预览角色尚未准备好')
pre=WORK/'sample-patch'
for name in ('neighbors.gd','portrait.gd','portrait.gdshader'):
    copy_exact(PATCH/'voyage'/name,pre/'voyage'/name)
copy_exact(model,pre/'voyage'/'characters'/model.name)
stage.PATCH=pre
stage.apply_overlay()
print('Preview script and GLB snapshot',sha(model)[:12],sha(pre/'voyage/portrait.gdshader')[:12])
