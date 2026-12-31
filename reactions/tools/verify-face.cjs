// Check the actual Mi Band 9 Lua directory, not just the presence of file bytes.
// In Mi Create output the identifier wraps from 0x050000ff to 0x05000000.
const fs = require('node:fs')
const path = require('node:path')

function readDirectory(face) {
  if (face.length < 272 || face.readUInt32LE(0) !== 0x1234a55a)
    throw Error('Unexpected Mi Band 9 face header')
  const count = face.readUInt32LE(216), table = face.readUInt32LE(220)
  if (!count || table < 272 || table + count * 16 > face.length)
    throw Error('Invalid Lua file table')

  const ids = new Map(), entries = new Map(), collisions = []
  for (let i = 0; i < count; i++) {
    const row = table + i * 16
    const id = face.readUInt32LE(row)
    const start = face.readUInt32LE(row + 8), size = face.readUInt32LE(row + 12)
    if (start < table + count * 16 || size < 20 || start + size > face.length)
      throw Error('Invalid resource range at entry ' + i)
    const length = face.readUIntLE(start, 3), nameSize = face[start + 3]
    if (size !== 20 + nameSize + length) throw Error('Invalid data length at entry ' + i)
    const data = start + 20 + nameSize
    const name = face.toString('utf8', start + 20, data)
    if (entries.has(name)) throw Error('Duplicate path: ' + name)
    if (ids.has(id)) collisions.push('0x' + id.toString(16) + ' ' + ids.get(id) + ' / ' + name)
    else ids.set(id, name)
    entries.set(name, { id, data: face.subarray(data, data + length) })
  }
  if (collisions.length)
    throw Error(collisions.length + ' duplicate resource IDs in ' + count + ' files: ' +
      [collisions[0], collisions.at(-1)].join(', '))
  if (count > 256) throw Error('Too many Lua files: ' + count)
  return entries
}

function verify(face, dir) {
  const entries = readDirectory(face)
  const files = fs.readdirSync(dir)
  if (entries.size !== files.length || !entries.has('lua/main.lua'))
    throw Error('Packaged Lua files do not match build inputs')
  for (const name of files) {
    const item = entries.get('lua/' + name)
    if (!item || !item.data.equals(fs.readFileSync(path.join(dir, name))))
      throw Error('Missing or mismatched payload: ' + name)
  }
  for (const name of ['top', 'bottom', 'label6', 'p6_0', 'p6_1', 'p7_0',
      'p7_alarm', 'dot0', 'dot1', 'goals', 'end1', 'end2', 'end3', 'end4', 's1_1', 's7_7',
      ...Array.from({length:7},(_,i)=>'drink'+(i+1)),
      's6_6', 's7_6', 's1_7','diag','diagOn','diagOff','diagNA','diagOld','diagDash','diagC','diagF',
      ...Array.from({length:10},(_,i)=>'diag'+i)]) {
    if (!entries.has('lua/' + name + '.rle')) throw Error('Missing resource: ' + name)
  }
  const spring = [...entries.keys()].filter(name=>/^lua\/s\d_6.*\.rle$/.test(name))
  if (spring.length !== 7) throw Error('Expected exactly one Lunar New Year card per weekday')
  return entries
}

if (require.main === module) {
  const face = fs.readFileSync(process.argv[2] || path.join(__dirname, '../output/RewriteReact.face'))
  const dir = process.argv[3] || path.join(__dirname, '../app/lua')
  const entries = verify(face, dir)
  console.log('PASS: verified ' + entries.size + ' unique resource IDs, paths and payloads in .face')
}
module.exports = { readDirectory, verify }
