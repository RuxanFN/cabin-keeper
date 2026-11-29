// Converts each assets/*.glb into assets/*.json: the same glTF model as JSON with its binary data embedded.
// (The artifact host serves .json but not .glb; three.js loads either.)
const fs = require('fs'), path = require('path');
const dir = path.join(__dirname, '..', 'assets');
for (const f of fs.readdirSync(dir).filter(f => f.endsWith('.glb'))) {
  const b = fs.readFileSync(path.join(dir, f));
  if (b.toString('utf8', 0, 4) !== 'glTF') throw new Error(f + ' is not a GLB');
  let off = 12, json = null, bin = null;
  while (off < b.length) {
    const len = b.readUInt32LE(off), type = b.readUInt32LE(off + 4), data = b.subarray(off + 8, off + 8 + len);
    if (type === 0x4E4F534A) json = JSON.parse(data.toString('utf8'));
    else if (type === 0x004E4942) bin = data;
    off += 8 + len;
  }
  if (bin) json.buffers[0].uri = 'data:application/octet-stream;base64,' + bin.toString('base64');
  const out = path.join(dir, f.replace(/\.glb$/, '.json'));
  fs.writeFileSync(out, JSON.stringify(json));
  console.log(f, '->', path.basename(out), (fs.statSync(out).size / 1024).toFixed(0) + ' KB');
}
