// 只读复核。无需启动建模器、重生成素材或导入工程。
const fs = require('node:fs')
const path = require('node:path')
const assert = require('node:assert/strict')
const { createHash } = require('node:crypto')
const { zstdDecompressSync } = require('node:zlib')
const base = path.resolve(__dirname, '..')
const zone = 'project/districts/glass_deep/22_bellarch/'
const read = name => fs.readFileSync(path.join(base,name))
const sha = b => createHash('sha256').update(b).digest('hex')
const json = name => JSON.parse(read(name).toString('utf8'))
function reader(data) {
  let pos = 0
  const take = n => {
    assert(Number.isSafeInteger(n) && n>0 && pos+n<=data.length,'原件长度越界')
    const b = data.subarray(pos,pos+n)
    pos += n
    return b
  }
  return {take, uint:()=>take(4).readUInt32LE(), done:()=>assert.equal(pos,data.length,'存在未声明的尾段')}
}
const author = read('sources/22_手艺间.blend')
const blend = zstdDecompressSync(author, {maxOutputLength: 16*1024*1024})
assert(blend.subarray(0,12).toString().startsWith('BLENDER-'),'母件头异常')
assert(!/[A-Z]:[\\/](?:Users|Documents|Temp|Program Files|Windows)[\\/]|[\\/]AppData[\\/]/i.test(blend.toString('utf8')),'母件含本地系统路径')
console.log('22_可编辑母件',blend.subarray(0,12).toString(),'解包字节',blend.length,'压缩文件摘要',sha(author))
const craft = read(zone+'22_craft.b22')
const inventory = json('proof/22_母件.json')
assert.equal(sha(craft),inventory.sha256)
assert.equal(craft.length,inventory.总字节)
const mesh = reader(craft)
assert.equal(mesh.take(4).toString(),'BE22')
assert.equal(mesh.uint(),9)
const cells = new Set()
let count = 0
for (const key of Object.keys(inventory.母件)) {
  const bytes = mesh.uint()
  const points = mesh.uint()
  const id = mesh.take(bytes).toString()
  assert.equal(id,key,'母件顺序不符')
  assert(blend.includes(Buffer.from('OB'+key)),key+' 缺可编辑对象')
  const spec = inventory.母件[key]
  assert.equal(points,3*spec.三角)
  const data = mesh.take(points*36)
  const left = [Infinity,Infinity,Infinity]
  const right = [-Infinity,-Infinity,-Infinity]
  for (let offset=0; offset<data.length; offset+=36) {
    for (let a=0; a<3; a++) {
      const x = data.readFloatLE(offset+a*4)
      left[a] = Math.min(left[a],x)
      right[a] = Math.max(right[a],x)
    }
  }
  assert.deepEqual(left,spec.下界)
  assert.deepEqual(right,spec.上界)
  cells.add(sha(data))
  count += points/3
}
mesh.done()
assert.equal(cells.size,9)
assert.equal(count,15692)
console.log('22_网格与包围',cells.size,'唯一母件',count,'三角',sha(craft))
const bank = read(zone+'22_sounds.b22')
const voices = json('proof/22_声样.json')
const audio = reader(bank)
assert.equal(audio.take(4).toString(),'BA22')
assert.equal(audio.uint(),voices.采样率)
assert.equal(audio.uint(),10)
const clips = new Set()
for (const key of Object.keys(voices.声样)) {
  const id = audio.take(audio.uint()).toString()
  const spec = voices.声样[key]
  assert.equal(id,key)
  assert.equal(audio.uint(),spec.声道)
  assert.equal(audio.uint(),Number(spec.可循环))
  assert.equal(audio.uint(),spec.帧数)
  const pcm = audio.take(spec.帧数*spec.声道*2)
  assert.equal(sha(pcm),spec.sha256)
  clips.add(spec.sha256)
}
audio.done()
assert.equal(clips.size,10)
console.log('22_声样与分轨摘要',clips.size,'唯一原件',voices.采样率,'Hz',sha(bank))
const scripts = fs.readdirSync(path.join(base,zone)).filter(s=>/\.(gd|tscn|gdshader)$/.test(s))
let refs = 0
for (const name of scripts) {
  const text = read(zone+name).toString('utf8')
  assert(!/\b(?:class_name|user:\/\/|Input\.|OS\.execute|HTTPRequest|TCPServer)\b/.test(text),name+' 存在全局或外部行为')
  assert(!/(?:[A-Za-z]:[\\/](?!\/)|\.\.\/|28672|https?:\/\/)/.test(text),name+' 存在越区引用或主机偏移')
  for (const m of text.matchAll(/"([^"]+\.(?:gd|tscn|gdshader|b22))"/g)) {
    const ref = m[1].startsWith('res://') ? 'project/'+m[1].slice(6) : zone+m[1]
    assert(ref.startsWith(zone) && fs.statSync(path.join(base,ref)).isFile(),name+' 缺本组资源 '+ref)
    refs++
  }
}
assert(refs>10)
console.log('22_可移植文件',scripts.length,'本地依赖引用',refs,'Node.js',process.version)
console.log('22_RESULT PASS 22_源件与运行数据')
