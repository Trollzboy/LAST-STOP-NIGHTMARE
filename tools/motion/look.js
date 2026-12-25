// Draws what tools/motion/eyes wrote: the view through the player's eyes.
// Run: node tools/motion/look.js FILM.json OUT_FOLDER THREE_FOLDER TIMES|video [WIDTH] [HEIGHT] [dark]
//   TIMES  seconds with commas: all in one picture. "a-b/n" gives n moments from a to b
const fs = require('fs'), path = require('path');
const { chromium } = require('playwright');
const [film, out, three, times, width = '640', height = '360', dark] = process.argv.slice(2);
const scenes = JSON.parse(fs.readFileSync(film));
fs.mkdirSync(out, { recursive: true });

const page = () => {
  const list = x => (Array.isArray(x) ? x : []); // an empty list is written as {}
  const T = window.THREE;
  const canvas = document.querySelector('canvas');
  const renderer = new T.WebGLRenderer({ canvas, antialias: true, preserveDrawingBuffer: true });
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = T.PCFSoftShadowMap;
  renderer.toneMapping = T.ACESFilmicToneMapping;
  const wedge = new T.BufferGeometry();
  wedge.setAttribute('position', new T.BufferAttribute(new Float32Array([-.5,-.5,-.5,.5,-.5,-.5,.5,-.5,.5,-.5,-.5,.5,-.5,.5,.5,.5,.5,.5]), 3));
  wedge.setIndex([0,1,2,0,2,3,3,2,5,3,5,4,0,4,5,0,5,1,0,3,4,1,5,2]); wedge.computeVertexNormals();
  const shapes = {
    Block: new T.BoxGeometry(1, 1, 1), Ball: new T.SphereGeometry(0.5, 24, 16), Wedge: wedge,
    Rod: new T.CylinderGeometry(0.5, 0.5, 1, 28).rotateZ(-Math.PI / 2),
    Head: new T.CylinderGeometry(0.5, 0.5, 1, 28),
  };
  // A limb is not a sharp box.
  const limb = (x, y, z) => {
    const r = Math.min(x, y, z) * 0.22, s = new T.Shape(), a = x / 2 - r, b = z / 2 - r;
    s.absarc(a, b, r, 0, Math.PI / 2); s.absarc(-a, b, r, Math.PI / 2, Math.PI); s.absarc(-a, -b, r, Math.PI, 1.5 * Math.PI); s.absarc(a, -b, r, 1.5 * Math.PI, 2 * Math.PI);
    const g = new T.ExtrudeGeometry(s, { depth: y - 0.08, bevelSize: 0, bevelThickness: 0.04, bevelSegments: 3, curveSegments: 6 });
    return g.translate(0, 0, -(y - 0.08) / 2).rotateX(Math.PI / 2);
  };
  const limbs = {};
  const build = (scene, item) => {
    const [i, clear, sx, sy, sz, x, y, z, ...m] = item;
    const part = scene.parts[i - 1];
    const color = new T.Color().setRGB(...part.color, T.SRGBColorSpace);
    const see = clear > 0.02 ? { transparent: true, opacity: 1 - clear, depthWrite: false } : {};
    const material = part.glows ? new T.MeshBasicMaterial({ color, ...see }) : new T.MeshStandardMaterial({ color, roughness: 0.8, ...see });
    const isLimb = part.isBody && part.shape === 'Block' && part.name !== 'StockBox';
    const key = [sx, sy, sz].map(n => n.toFixed(2)).join();
    const geometry = isLimb ? (limbs[key] = limbs[key] || limb(sx, sy, sz)) : shapes[part.shape];
    const [a, b, c] = isLimb ? [1, 1, 1] : [sx, sy, sz];
    const mesh = new T.Mesh(geometry, material);
    mesh.matrixAutoUpdate = false;
    mesh.matrix.set(m[0] * a, m[1] * b, m[2] * c, x, m[3] * a, m[4] * b, m[5] * c, y, m[6] * a, m[7] * b, m[8] * c, z, 0, 0, 0, 1);
    mesh.castShadow = clear < 0.3 && !part.glows; mesh.receiveShadow = true;
    return mesh;
  };
  let known = null, map = null;
  window.draw = (scene, frame, w, h, isDark) => {
    renderer.setSize(w, h, false);
    renderer.toneMappingExposure = isDark ? 1.5 : 1;
    const f = scene.frames[frame], e = f.eye;
    if (known !== scene) { known = scene; map = new T.Group(); for (const item of list(scene.map)) map.add(build(scene, item)); }
    const world = new T.Scene();
    world.background = new T.Color(0x11161c);
    world.fog = new T.Fog(0x11161c, 30, 120);
    world.add(map);
    world.add(new T.HemisphereLight(0xbfd0e0, 0x8a7a68, isDark ? 0.22 : 2.2));
    if (!isDark) {
      const sun = new T.DirectionalLight(0xfff0dc, 1.4);
      sun.position.set(e[0] + 6, 30, e[2] + 9); sun.target.position.set(e[0], 0, e[2]);
      world.add(sun, sun.target);
    }
    for (const item of list(f.parts)) world.add(build(scene, item));
    for (const l of list(f.lights)) {
      const a = l.at, spot = new T.SpotLight(new T.Color().setRGB(...l.color, T.SRGBColorSpace), l.brightness * 26, l.range, l.angle * Math.PI / 360, 0.55, 1.15);
      spot.position.set(a[0], a[1], a[2]); spot.target.position.set(a[0] - a[5], a[1] - a[8], a[2] - a[11]);
      spot.castShadow = l.shadows; spot.shadow.mapSize.set(1024, 1024); spot.shadow.bias = -0.002; spot.shadow.camera.near = 0.05;
      world.add(spot, spot.target);
    }
    const camera = new T.PerspectiveCamera(f.view, w / h, 0.1, 400);
    camera.matrixAutoUpdate = false;
    camera.matrix.set(e[3], e[4], e[5], e[0], e[6], e[7], e[8], e[1], e[9], e[10], e[11], e[2], 0, 0, 0, 1);
    camera.matrixWorldNeedsUpdate = true;
    renderer.render(world, camera);
    return canvas.toDataURL('image/jpeg', 0.93);
  };
};

(async () => {
  const browser = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-webgl', '--ignore-gpu-blocklist'] });
  const tab = await browser.newPage();
  tab.on('pageerror', e => { console.error(String(e)); process.exitCode = 1; });
  await tab.setContent('<canvas></canvas><canvas id=sheet></canvas>');
  await tab.evaluate(() => { window.exports = {}; window.module = { exports: window.exports }; });
  await tab.addScriptTag({ path: path.join(three, 'build/three.cjs') });
  await tab.evaluate(() => { window.THREE = window.exports; });
  const W = +width, H = +height;
  await tab.evaluate(page);
  for (const scene of scenes) {
    await tab.evaluate(s => { window.scene = s; }, scene);
    const shot = frame => tab.evaluate(([f, w, h, d]) => window.draw(window.scene, f, w, h, d), [frame, W, H, dark === 'dark']);
    const last = scene.frames.length - 1;
    if (times === 'video') {
      const folder = path.join(out, scene.name);
      fs.mkdirSync(folder, { recursive: true });
      for (let i = 0; i <= last; i++) fs.writeFileSync(path.join(folder, String(i).padStart(4, '0') + '.jpg'), Buffer.from((await shot(i)).split(',')[1], 'base64'));
      continue;
    }
    const list = times.split(',').flatMap(t => {
      const m = t.match(/^([\d.]+)-([\d.]+|end)\/(\d+)$/);
      const end = m && (m[2] === 'end' ? last / scene.fps : +m[2]);
      return m ? Array.from({ length: +m[3] }, (_, i) => +m[1] + (end - m[1]) * i / Math.max(m[3] - 1, 1)) : [+t];
    });
    const images = [];
    for (const t of list) images.push(await shot(Math.min(Math.round(t * scene.fps), last)));
    const per = Math.min(list.length, 3);
    const url = await tab.evaluate(async ([images, list, W, H, per, name]) => {
      const sheet = document.querySelector('#sheet'), g = sheet.getContext('2d');
      sheet.width = W * per; sheet.height = H * Math.ceil(images.length / per);
      for (let i = 0; i < images.length; i++) {
        const image = new Image(); image.src = images[i]; await image.decode();
        g.drawImage(image, (i % per) * W, Math.floor(i / per) * H);
        g.fillStyle = '#ffd98a'; g.font = '15px sans-serif';
        g.fillText((i === 0 ? name + '  ' : '') + list[i].toFixed(2) + ' s', (i % per) * W + 8, Math.floor(i / per) * H + 18);
      }
      return sheet.toDataURL('image/png');
    }, [images, list, W, H, per, scene.name]);
    fs.writeFileSync(path.join(out, scene.name + '.png'), Buffer.from(url.split(',')[1], 'base64'));
  }
  await browser.close();
})();
