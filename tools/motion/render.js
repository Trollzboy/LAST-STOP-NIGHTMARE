// Draws what tools/motion/film wrote. Needs Playwright and the npm package three.
// Run: node tools/motion/render.js FILM.json OUT_FOLDER THREE_FOLDER VIEW TIMES|video [HEIGHT]
//   VIEW   side | front | back | quarter
//   TIMES  seconds with commas: all in one picture, in rows. "a-b/n" gives n moments from a to b
const fs = require('fs'), path = require('path');
const { chromium } = require('playwright');
const [film, out, three, view, times, height = '420'] = process.argv.slice(2);
const scenes = JSON.parse(fs.readFileSync(film));
fs.mkdirSync(out, { recursive: true });

const page = () => {
  const T = window.THREE;
  const canvas = document.querySelector('canvas');
  const renderer = new T.WebGLRenderer({ canvas, antialias: true, preserveDrawingBuffer: true });
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = T.PCFSoftShadowMap;
  renderer.toneMapping = T.ACESFilmicToneMapping;
  const shapes = {
    Block: new T.BoxGeometry(1, 1, 1),
    Ball: new T.SphereGeometry(0.5, 24, 16),
    Rod: new T.CylinderGeometry(0.5, 0.5, 1, 28).rotateZ(-Math.PI / 2),
    Head: (() => { // a cylinder with round edges
      const p = [[0, -.5], [.36, -.5], [.45, -.47], [.49, -.4], [.5, -.3], [.5, .3], [.49, .4], [.45, .47], [.36, .5], [0, .5]];
      return new T.LatheGeometry(p.map(q => new T.Vector2(q[0], q[1])), 32);
    })(),
  };
  window.draw = (scene, frame, w, h, view, still) => {
    renderer.setSize(w, h, false);
    const world = new T.Scene();
    world.background = new T.Color(0x23272b);
    world.fog = new T.Fog(0x23272b, 18, 40);
    world.add(new T.HemisphereLight(0xbfd0e0, 0x8a7a68, 3.2));
    const sun = new T.DirectionalLight(0xfff0dc, 3.6);
    const f = scene.frames[frame], r = f.root;
    const at = new T.Vector3(r[0], 0, r[2]);
    sun.position.set(at.x + 5, 11, at.z - 6);
    sun.target.position.copy(at);
    sun.castShadow = true;
    sun.shadow.mapSize.set(1024, 1024);
    Object.assign(sun.shadow.camera, { left: -6, right: 6, top: 8, bottom: -6 });
    world.add(sun, sun.target);
    const rim = new T.DirectionalLight(0x7fa6d8, 2.0);
    rim.position.set(at.x - 6, 6, at.z + 7);
    rim.target = sun.target;
    world.add(rim);
    const floor = new T.Mesh(new T.PlaneGeometry(200, 200).rotateX(-Math.PI / 2), new T.MeshStandardMaterial({ color: 0x4b4d4c, roughness: 0.9 }));
    floor.receiveShadow = true;
    world.add(floor);
    const grid = new T.GridHelper(200, 200, 0x707370, 0x5c5f5d);
    grid.position.y = 0.01;
    world.add(grid);
    for (const [i, sx, sy, sz, x, y, z, ...m] of f.parts) {
      const part = scene.parts[i - 1];
      const color = new T.Color().setRGB(...part.color, T.SRGBColorSpace);
      const material = part.glows ? new T.MeshBasicMaterial({ color }) : new T.MeshStandardMaterial({ color, roughness: 0.75 });
      const mesh = new T.Mesh(shapes[part.shape], material);
      mesh.matrixAutoUpdate = false;
      mesh.matrix.set(m[0] * sx, m[1] * sy, m[2] * sz, x, m[3] * sx, m[4] * sy, m[5] * sz, y, m[6] * sx, m[7] * sy, m[8] * sz, z, 0, 0, 0, 1);
      mesh.castShadow = mesh.receiveShadow = true;
      world.add(mesh);
    }
    const tall = scene.height + 2.9;
    const eye = { top: [0.5, 9, -4], side: [9.5, 0.3, 0.6], front: [1.0, 0.4, -9.5], back: [-1, 0.6, 9.5], quarter: [6.2, 1.0, -7.2], face: [0.8, 2.2, -3.6], left: [-7.2, 0.8, -6.2] }[view];
    const close = view === 'face';
    const camera = new T.PerspectiveCamera(close ? 38 : 40, w / h, 0.1, 100);
    camera.position.set(at.x + eye[0], tall * 0.5 + eye[1], at.z + eye[2]);
    camera.lookAt(at.x, close ? tall * 0.84 : tall * 0.48, at.z);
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
  const H = +height, W = Math.round(H * (times === 'video' ? 1.2 : view === 'side' || view === 'top' ? 0.8 : 0.72));
  await tab.evaluate(page);
  for (const scene of scenes) {
    await tab.evaluate(s => { window.scene = s; }, scene);
    const shot = (frame) => tab.evaluate(([f, w, h, v]) => window.draw(window.scene, f, w, h, v), [frame, W, H, view]);
    const last = scene.frames.length - 1;
    if (times === 'video') {
      const folder = path.join(out, scene.name);
      fs.mkdirSync(folder, { recursive: true });
      for (let i = 0; i <= last; i++) fs.writeFileSync(path.join(folder, String(i).padStart(4, '0') + '.jpg'), Buffer.from((await shot(i)).split(',')[1], 'base64'));
    } else {
      const list = times.split(',').flatMap(t => {
        const m = t.match(/^([\d.]+)-([\d.]+)\/(\d+)$/);
        return m ? Array.from({ length: +m[3] }, (_, i) => +m[1] + (m[2] - m[1]) * i / (m[3] - 1)) : [+t];
      });
      const images = [];
      for (const t of list) images.push(await shot(Math.min(Math.round(t * scene.fps), last)));
      const per = Math.min(list.length, 8);
      const url = await tab.evaluate(async ([images, list, W, H, per, name]) => {
        const sheet = document.querySelector('#sheet'), g = sheet.getContext('2d');
        sheet.width = W * per; sheet.height = H * Math.ceil(images.length / per);
        for (let i = 0; i < images.length; i++) {
          const image = new Image(); image.src = images[i]; await image.decode();
          g.drawImage(image, (i % per) * W, Math.floor(i / per) * H);
          g.fillStyle = '#ffd98a'; g.font = '16px sans-serif';
          g.fillText((i === 0 ? name + '  ' : '') + list[i].toFixed(2) + ' s', (i % per) * W + 8, Math.floor(i / per) * H + 20);
        }
        return sheet.toDataURL('image/png');
      }, [images, list, W, H, per, scene.name]);
      fs.writeFileSync(path.join(out, `${scene.name}-${view}.png`), Buffer.from(url.split(',')[1], 'base64'));
    }
  }
  await browser.close();
})();
