// Zamienia postać 3D i plan ćwiczeń ze strony www na pliki dla aplikacji:
// Postac/postac.json + postac.bin (siatka, ruch, korekty), cwiczenia.json i miniatury w Assets.xcassets.
// Użycie: node narzedzia/postac.js   (wymaga Playwrighta)
const { chromium } = require('playwright'), fs = require('fs'), path = require('path'), http = require('http');
const REPO = path.join(__dirname, '..'), WWW = path.join(REPO, 'www'), OUT = path.join(REPO, 'App', 'Postac'), ASSETS = path.join(REPO, 'App', 'Assets.xcassets', 'Cwiczenia');
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json', '.css': 'text/css', '.woff2': 'font/woff2' };

const patch = html => [
  ['r.setSize(720,440,false)', 'r.setSize(1080,660,false)'], ['r.setSize(160,160,false)', 'r.setSize(300,300,false)'],
  ['col.copy(base).lerp(hot,k)', 'KK[i]=k;col.copy(base).lerp(hot,k)'],
  ['function paint(x){', 'const KK=[];function paint(x){'],
  ['ready=true;look();render();window.ready=true;', 'ready=true;look();render();window.ready=true;window.X={THREE,EX,PL,PUSH,LEVEL,HARDER,INFO,COR,POSE,props,mesh,box,floor,key,rim,scene,VW,KK,thumbs,snapOne,pick,setP,base,hot,bare:P0,cloth:CLOTH,rest:()=>[P0,N0],cur:()=>cur,noDb:v=>D.noDb=v,ORD};'],
].reduce((s, [a, b]) => { if (s.split(a).length !== 2) throw new Error('Brak lub kilka razy: ' + a); return s.replace(a, () => b); }, html);

function exportAll() {
  const { THREE, EX, props, mesh, box, floor, key, rim, VW, KK, pick, setP, ORD } = window.X, X = window.X, V3 = THREE.Vector3;
  const FRAMES = 41, chunks = [], head = { frames: FRAMES, exercises: {}, poses: {}, fixes: {}, parts: {} };
  let size = 0;
  const put = a => { const u = new Uint8Array(a.buffer, a.byteOffset, a.byteLength), at = size; chunks.push(u.slice()); size += u.length; const pad = (4 - size % 4) % 4; if (pad) { chunks.push(new Uint8Array(pad)); size += pad; } return at; };
  pick('pompki');
  const [P0, N0] = X.rest(), g = mesh.geometry, n = g.attributes.position.count, bones = mesh.skeleton.bones, NB = bones.length;
  // siatka ciała, a za nią sprzęt; każda część sprzętu to dodatkowa kość
  const names = ['dbL', 'dbR', 'db2', 'chair', 'bar', 'bed', 'pack'], V = [], I = [];
  const push = (p, q, c, a, j, w) => V.push([p, q, c, a, j, w]);
  for (let i = 0; i < n; i++) {
    const w = [0, 1, 2, 3].map(k => Math.round(g.attributes.skinWeight.getComponent(i, k) * 255)); w[0] += 255 - w.reduce((a, b) => a + b);
    push([...P0.subarray(i * 3, i * 3 + 3)], [...N0.subarray(i * 3, i * 3 + 3)], 0, 0, [0, 1, 2, 3].map(k => g.attributes.skinIndex.getComponent(i, k)), w);
  }
  I.push(...g.index.array); head.body = [0, I.length]; head.bodyVertices = n;
  const addPart = (name, bone, group, keep) => {
    const from = I.length; group.updateMatrixWorld(true); const inv = group.matrixWorld.clone().invert();
    group.traverse(o => {
      if (!o.isMesh || !keep(o)) return;
      const q = o.geometry, m = inv.clone().multiply(o.matrixWorld), nm = new THREE.Matrix3().getNormalMatrix(m), base = V.length, col = o.material.color.getHex();
      for (let i = 0; i < q.attributes.position.count; i++) push(new V3().fromBufferAttribute(q.attributes.position, i).applyMatrix4(m).toArray(), new V3().fromBufferAttribute(q.attributes.normal, i).applyMatrix3(nm).normalize().toArray(), col, 255, [bone, 0, 0, 0], [255, 0, 0, 0]);
      const c = q.index ? q.index.count : q.attributes.position.count; for (let i = 0; i < c; i++) I.push(base + (q.index ? q.index.getX(i) : i));
    });
    head.parts[name] = [from, I.length - from];
  };
  // butelka jest grupą z userData.db = 0, a hantel to luźne siatki z userData.db = 1
  const inBottle = o => { for (let q = o; q; q = q.parent) if (q.userData.db === 0) return true; return false; };
  names.forEach((k, i) => {
    if (k === 'dbL' || k === 'dbR') { addPart(k, NB + i, props[k], o => !inBottle(o)); addPart(k + '_butelka', NB + i, props[k], inBottle); }
    else addPart(k, NB + i, props[k], () => true);
  });
  if (V.length > 65535) throw new Error('Za dużo wierzchołków');
  const vb = new DataView(new ArrayBuffer(V.length * 36));
  V.forEach(([p, q, c, a, j, w], i) => { const o = i * 36; for (let k = 0; k < 3; k++) { vb.setFloat32(o + k * 4, p[k], true); vb.setFloat32(o + 12 + k * 4, q[k], true); } vb.setUint8(o + 24, c >> 16 & 255); vb.setUint8(o + 25, c >> 8 & 255); vb.setUint8(o + 26, c & 255); vb.setUint8(o + 27, a); for (let k = 0; k < 4; k++) { vb.setUint8(o + 28 + k, j[k]); vb.setUint8(o + 32 + k, w[k]); } });
  head.vertexCount = V.length; head.vertices = put(vb); head.indexCount = I.length; head.indices = put(Uint16Array.from(I)); head.bones = NB + names.length;
  const b64 = s => Uint8Array.from(atob(s), x => x.charCodeAt(0));
  for (const k in X.COR) { const c = X.COR[k], ix = b64(c[0]), d = b64(c[1]), m = b64(c[2]), cnt = ix.length / 2; head.fixes[k] = { count: cnt, frames: d.length / (cnt * 6), index: put(ix), position: put(d), normal: put(m) }; }
  const M = new THREE.Matrix4(), rows = e => [e[0], e[4], e[8], e[12], e[1], e[5], e[9], e[13], e[2], e[6], e[10], e[14]];
  for (const x of EX) {
    const id = x.id, pose = x.tilt ? id : x.k; pick(id);
    if (!head.poses[pose]) {
      const f = new Float32Array(FRAMES * head.bones * 12);
      for (let i = 0; i < FRAMES; i++) {
        setP(i / (FRAMES - 1)); X.scene.updateMatrixWorld(true);
        bones.forEach((b, j) => { M.multiplyMatrices(b.matrixWorld, mesh.skeleton.boneInverses[j]).multiply(mesh.bindMatrix); f.set(rows(M.elements), (i * head.bones + j) * 12); });
        names.forEach((k, j) => f.set(rows(props[k].matrixWorld.elements), (i * head.bones + NB + j) * 12));
      }
      head.poses[pose] = put(f);
    }
    const dir = k => { const v = new V3(...VW[k]).normalize(); if (x.turn) v.applyAxisAngle(new V3(0, 1, 0), Math.PI / 2); return v.toArray(); };
    head.exercises[id] = { pose, fix: x.k, heat: put(Uint8Array.from(KK.slice(0, n), v => Math.round(v * 255))), props: names.filter(k => props[k].visible), min: box.min.toArray(), max: box.max.toArray(), floor: [floor.position.x, floor.position.z, floor.scale.x], key: key.position.toArray(), rim: rim.position.toArray(), target: key.target.position.toArray(), views: [dir(x.v || 'skos'), ...ORD.filter(k => k !== (x.v || 'skos')).map(dir)] };
  }
  head.colors = { body: X.base.getHex(), heat: X.hot.getHex(), cloth: X.cloth.cloth.value.getHex(), trim: X.cloth.trim.value.getHex() };
  const all = new Uint8Array(size); let at = 0; for (const c of chunks) { all.set(c, at); at += c.length; }
  let s = ''; for (let i = 0; i < all.length; i += 32768) s += String.fromCharCode(...all.subarray(i, i + 32768));
  const PULL = { wioslo: 1, wioslo2: 1 }, ex = EX.map(x => ({ id: x.id, name: x.n, muscles: x.mt, tip: x.tip, hold: !!x.hold, tempo: x.t || [1.2, .4, 3, .4], words: x.l || ['W górę', 'Góra', 'W dół', 'Dół'], weights: (x.s || []).some(q => /^db/.test(q)), harder: X.HARDER[x.id] }));
  const item = e => ({ id: e[0], sets: e[1], low: e[2], high: e[3], seconds: e[4] === 's', note: e[5], rest: e[6] });
  const plan = { exercises: ex, plans: Object.fromEntries(Object.entries(X.PL).map(([k, v]) => [k, v.ex.map(item)])), push: Object.fromEntries(Object.entries(X.PUSH).map(([k, v]) => [k, v.map(([id, low, high]) => ({ id, low, high }))])), levels: X.LEVEL };
  const th = {}; for (const x of EX) { X.snapOne(x.id); th[x.id] = X.thumbs[x.id]; }
  return { head, bin: btoa(s), plan, th };
}

(async () => {
  const srv = http.createServer((q, s) => { const f = path.join(WWW, path.normalize(new URL(q.url, 'http://x').pathname)); fs.readFile(f, (e, d) => { s.writeHead(e ? 404 : 200, { 'Content-Type': TYPES[path.extname(f)] || 'application/octet-stream' }); s.end(e ? '' : f.endsWith('index.html') ? patch(d.toString()) : d); }); });
  await new Promise(r => srv.listen(0, '127.0.0.1', r));
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] }), p = await b.newPage();
  p.on('pageerror', e => console.error(e.message));
  await p.goto(`http://127.0.0.1:${srv.address().port}/index.html`); await p.waitForFunction('window.X', null, { timeout: 60000 });
  const r = await p.evaluate(`(${exportAll})()`); await b.close(); srv.close();
  fs.mkdirSync(OUT, { recursive: true });
  fs.writeFileSync(path.join(OUT, 'postac.json'), JSON.stringify(r.head)); fs.writeFileSync(path.join(OUT, 'postac.bin'), Buffer.from(r.bin, 'base64'));
  fs.writeFileSync(path.join(OUT, 'cwiczenia.json'), JSON.stringify(r.plan, null, 1));
  for (const id in r.th) { const d = path.join(ASSETS, `th_${id}.imageset`); fs.mkdirSync(d, { recursive: true }); fs.writeFileSync(path.join(d, 'i.png'), Buffer.from(r.th[id].split(',')[1], 'base64')); fs.writeFileSync(path.join(d, 'Contents.json'), JSON.stringify({ images: [{ idiom: 'universal', filename: 'i.png' }], info: { author: 'xcode', version: 1 } })); }
  fs.writeFileSync(path.join(ASSETS, 'Contents.json'), JSON.stringify({ info: { author: 'xcode', version: 1 } }));
  console.log(Object.keys(r.head.exercises).length, 'ćwiczeń,', r.head.vertexCount, 'wierzchołków,', (r.bin.length * .75 / 1e6).toFixed(1), 'MB');
})();
