import {strict as check} from 'node:assert'
import {existsSync,lstatSync,writeFileSync} from 'node:fs'
import {fileURLToPath} from 'node:url'
import {basename,dirname} from 'node:path'

// 固定交件只允许回读。即使误在工作底本上重跑生成，也不改已经分卷交接的物理数据。
export function store(pairs) {
  const root=fileURLToPath(new URL('../../',import.meta.url))
  check.notEqual(basename(dirname(root)),'handoff','请从分卷恢复独立工作副本后再编辑')
  for(const [path] of pairs) {
    check.ok(fileURLToPath(path).startsWith(root))
    if(existsSync(path)) {
      const info=lstatSync(path)
      check.ok(info.isFile() && info.nlink===1,'目标已交付或不是普通文件，不能覆盖')
    }
  }
  for(const [path,data] of pairs)writeFileSync(path,data)
}
