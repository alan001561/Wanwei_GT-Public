import {Library,writableMaster} from './43_mesh.mjs'
import {machines} from './43_machines.mjs'
import {buildings} from './43_buildings.mjs'
writableMaster('43_models.bin','43_models.json')
const library=new Library()
machines(library)
buildings(library)
library.save()
for(const [name,m] of Object.entries(library.idx)) {
 if(m.H.t<=m.L.t)console.log('同面数',name)
 if(m.H.min.some((v,i)=>m.H.max[i]<=v)&&!name.endsWith('dust'))throw Error('零厚度 '+name)
}
console.log(Object.values(library.idx).reduce((t,x)=>{t[x.group]=(t[x.group]??0)+1;return t},{}))
