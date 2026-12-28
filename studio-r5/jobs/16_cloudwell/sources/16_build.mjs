import {mkdirSync,writeFileSync} from 'node:fs'
import {fileURLToPath} from 'node:url'
import {planText,gds,roads,length,origin} from './16_plan.mjs'
import {blocks,plants,details,gateProfiles,outputMeshes} from './16_mesh.mjs'
import {cropModels} from './16_crop.mjs'
import {ground,longRoads} from './16_ground.mjs'
import {paddy,waterworks} from './16_waterworks.mjs'
import {halls} from './16_halls.mjs'
import {well} from './16_cavern.mjs'
import {compose} from './16_sound.mjs'

const root=fileURLToPath(new URL('../',import.meta.url))
const run=root+'project/districts/glass_deep/16_cloudwell/'
mkdirSync(run,{recursive:true})
writeFileSync(run+'16_plan.gd',planText())
cropModels()
ground()
paddy()
waterworks()
halls()
well()
longRoads()
const index=outputMeshes(root+'.local16')
compose(root)
const parts=index.map(({surfaces,box,faces,...row})=>row)
const catalog=`# 由 sources/16_build.mjs 根据米制母件生成。
extends RefCounted
const MESHES := [
	${parts.map(gds).join(',\n\t')}
]
const SOLIDS := [
	${blocks.map(gds).join(',\n\t')}
]
const GARDEN := [
	${plants.map(gds).join(',\n\t')}
]
const EXTRAS := [
	${details.map(gds).join(',\n\t')}
]
`
writeFileSync(run+'16_catalog.gd',catalog)
mkdirSync(root+'proof/structure/',{recursive:true})
writeFileSync(root+'proof/structure/16_meshes.json',JSON.stringify({origin,gateProfiles,
  roads:Object.fromEntries(Object.entries(roads).map(([k,line])=>[k,+length(line).toFixed(4)])),
  index,obstacles:blocks.length,plants:plants.length},null,2)+'\n')
