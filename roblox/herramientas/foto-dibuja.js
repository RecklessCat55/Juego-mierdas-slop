import * as THREE from 'three';

const col = (h) => new THREE.Color(h);
const geometrias = {};
function geometria(f) {
  if (geometrias[f]) return geometrias[f];
  let g;
  if (f === 'o' || f === 'e') g = new THREE.SphereGeometry(0.5, 28, 20); // e: óvalo (SpecialMesh)
  else if (f === 'c') { g = new THREE.CylinderGeometry(0.5, 0.5, 1, 32); g.rotateZ(Math.PI / 2); }
  else if (f === 'w' || f === 'k') {
    // cuña: alta por detrás (+Z); esquina: un solo vértice alto
    const v = f === 'w'
      ? [[-.5,-.5,-.5],[.5,-.5,-.5],[.5,-.5,.5],[-.5,-.5,.5],[-.5,.5,.5],[.5,.5,.5]]
      : [[-.5,-.5,-.5],[.5,-.5,-.5],[.5,-.5,.5],[-.5,-.5,.5],[.5,.5,-.5]];
    const c = f === 'w'
      ? [[0,1,2],[0,2,3],[3,2,5],[3,5,4],[0,4,5],[0,5,1],[1,5,2],[0,3,4]]
      : [[0,1,2],[0,2,3],[0,4,1],[1,4,2],[2,4,3],[3,4,0]];
    const p = [];
    for (const t of c) for (const i of t) p.push(...v[i]);
    g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.Float32BufferAttribute(p, 3));
    g.computeVertexNormals();
  } else g = new THREE.BoxGeometry(1, 1, 1);
  return (geometrias[f] = g);
}

function matriz(m, z, f) {
  const [x, y, w, a, b, c, d, e, g, h, i, j] = m;
  const r = new THREE.Matrix4().set(a, b, c, x, d, e, g, y, h, i, j, w, 0, 0, 0, 1);
  let s = z;
  if (f === 'o') { const k = Math.min(...z); s = [k, k, k]; }
  else if (f === 'c') { const k = Math.min(z[1], z[2]); s = [z[0], k, k]; }
  return s ? r.multiply(new THREE.Matrix4().makeScale(...s)) : r;
}

function material(p) {
  const base = { color: col(p.c), side: p.f === 'w' || p.f === 'k' ? THREE.DoubleSide : THREE.FrontSide };
  if (p.t) { base.transparent = true; base.opacity = 1 - p.t; base.depthWrite = p.t < 0.3; }
  if (p.mat === 'Neon') { const c = col(p.c).multiplyScalar(1.25); return new THREE.MeshBasicMaterial({ ...base, color: c, toneMapped: false }); }
  const brillo = { Foil: [0.25, 0.7], DiamondPlate: [0.35, 0.6], Metal: [0.4, 0.6], Glass: [0.08, 0.1], Ice: [0.15, 0.1] }[p.mat] || [0.62, 0];
  return new THREE.MeshStandardMaterial({ ...base, roughness: brillo[0], metalness: brillo[1] * 0.4 });
}

/* Agrupa piezas iguales (forma + color + material) en mallas instanciadas. */
function anadir(escena, piezas, sombras) {
  const grupos = new Map();
  for (const p of piezas) {
    const k = [p.f, p.c, p.t || 0, p.mat || '', p.s === 0 ? 0 : 1].join('|');
    (grupos.get(k) || grupos.set(k, []).get(k)).push(p);
  }
  for (const lista of grupos.values()) {
    const p = lista[0];
    const malla = new THREE.InstancedMesh(geometria(p.f), material(p), lista.length);
    lista.forEach((q, i) => malla.setMatrixAt(i, matriz(q.m, q.z, q.f)));
    malla.castShadow = sombras && p.s !== 0 && !(p.t > 0.4);
    malla.receiveShadow = sombras;
    malla.frustumCulled = false;
    if (p.t) malla.renderOrder = 1;
    escena.add(malla);
  }
}

const render = new THREE.WebGLRenderer({ antialias: true, alpha: true, preserveDrawingBuffer: true });
render.outputColorSpace = THREE.SRGBColorSpace;

function camara(m, fov, w, h) {
  const c = new THREE.PerspectiveCamera(fov, w / h, 0.3, 6000);
  c.matrixAutoUpdate = false;
  c.matrix.copy(matriz(m));
  c.matrixWorld.copy(c.matrix);
  c.matrixWorldInverse.copy(c.matrix).invert();
  c.updateMatrixWorld = () => {};
  return c;
}

function mundo(d, w, h) {
  const escena = new THREE.Scene();
  const cielo = document.createElement('canvas');
  cielo.width = 4; cielo.height = 256;
  const g = cielo.getContext('2d');
  const noche = d.hora < 6 || d.hora > 18.3;
  const arriba = noche ? '#0b1033' : '#2f8ff0', abajo = d.aire ? d.aire.color : '#cfeaff';
  const lin = g.createLinearGradient(0, 0, 0, 256);
  lin.addColorStop(0, arriba); lin.addColorStop(0.62, noche ? '#27306b' : '#8fd0ff'); lin.addColorStop(1, abajo);
  g.fillStyle = lin; g.fillRect(0, 0, 4, 256);
  const t = new THREE.CanvasTexture(cielo); t.colorSpace = THREE.SRGBColorSpace;
  escena.background = t;
  if (d.aire) escena.fog = new THREE.FogExp2(col(d.aire.color), Math.max(0, d.aire.densidad) * 0.0035 + (d.aire.bruma || 0) * 0.00012);
  const cam = camara(d.cam, d.fov, w, h);
  escena.add(new THREE.HemisphereLight(col(d.fuera), col(d.amb).multiplyScalar(0.75), 1.9));
  const sol = new THREE.DirectionalLight(noche ? '#9fb4ff' : '#fff2d8', noche ? 0.8 : d.brillo * 0.95);
  const a = ((d.hora - 6) / 12) * Math.PI;
  const dir = new THREE.Vector3(Math.cos(a), Math.max(0.35, Math.sin(a)), -0.45).normalize();
  const ojo = new THREE.Vector3().setFromMatrixPosition(cam.matrix);
  const mira = new THREE.Vector3(0, 0, -1).transformDirection(cam.matrix);
  const centro = ojo.clone().addScaledVector(mira, 90); centro.y = 0;
  sol.position.copy(centro).addScaledVector(dir, 400); sol.target.position.copy(centro);
  sol.castShadow = true; sol.shadow.mapSize.set(4096, 4096);
  Object.assign(sol.shadow.camera, { left: -170, right: 170, top: 170, bottom: -170, near: 1, far: 900 });
  sol.shadow.bias = -0.0006; sol.shadow.normalBias = 0.25;
  escena.add(sol, sol.target);
  anadir(escena, d.piezas, true);
  for (const l of d.laminas) escena.add(lamina(l));
  for (const p of d.particulas || []) particulas(escena, p, cam);
  render.setSize(w, h, false);
  render.shadowMap.enabled = true; render.shadowMap.type = THREE.PCFSoftShadowMap;
  render.toneMapping = THREE.NoToneMapping;
  render.setClearColor(0, 1);
  render.render(escena, cam);
  return cam;
}

function curva(lista, x) {
  for (let i = 1; i < lista.length; i++) if (x <= lista[i][0]) {
    const [t0, a] = lista[i - 1], [t1, b] = lista[i];
    const f = (x - t0) / Math.max(1e-6, t1 - t0);
    return typeof a === 'number' ? a + (b - a) * f : '#' + col(a).lerp(col(b), f).getHexString();
  }
  return lista[lista.length - 1][1];
}
let azar = 7;
const alea = () => ((azar = (azar * 16807) % 2147483647) / 2147483647);
const texturas = {};
function tex(nombre) {
  const tipo = /smoke/.test(nombre) ? 'humo' : /fire/.test(nombre) ? 'fuego' : 'chispa';
  if (texturas[tipo]) return texturas[tipo];
  const c = document.createElement('canvas'); c.width = c.height = 64;
  const g = c.getContext('2d');
  if (tipo === 'chispa') {
    g.fillStyle = '#fff'; g.translate(32, 32); g.beginPath();
    for (let i = 0; i < 8; i++) { const r = i % 2 ? 7 : 30; g.lineTo(Math.cos(i * Math.PI / 4) * r, Math.sin(i * Math.PI / 4) * r); }
    g.fill();
  } else {
    const r = g.createRadialGradient(32, 32, 2, 32, 32, 31);
    r.addColorStop(0, 'rgba(255,255,255,.95)'); r.addColorStop(0.55, 'rgba(255,255,255,.5)'); r.addColorStop(1, 'rgba(255,255,255,0)');
    g.fillStyle = r; g.fillRect(0, 0, 64, 64);
  }
  return (texturas[tipo] = new THREE.CanvasTexture(c));
}
function particulas(escena, p, cam) {
  const vida = (p.vida[0] + p.vida[1]) / 2;
  const lista = [];
  if (p.rafaga) for (let i = 0; i < Math.min(80, p.rafaga.n); i++) lista.push(p.rafaga.hace);
  for (let i = 0; i < Math.min(60, p.ritmo * vida); i++) lista.push(alea() * vida);
  for (const edad of lista) {
    const x = Math.min(1, edad / vida);
    const talla = curva(p.talla, x), tr = curva(p.trans, x);
    if (talla <= 0.01 || tr >= 0.99) continue;
    const abre = [p.abre[0] * (alea() * 2 - 1), p.abre[1] * (alea() * 2 - 1)].map((g) => g * Math.PI / 180);
    const v = new THREE.Vector3(0, 1, 0).applyEuler(new THREE.Euler(abre[0], alea() * 6.28, abre[1]));
    const vel = p.vel[0] + (p.vel[1] - p.vel[0]) * alea();
    const s = new THREE.Sprite(new THREE.SpriteMaterial({ map: tex(p.tex), color: col(curva(p.color, x)), transparent: true, opacity: 1 - tr, depthWrite: false, rotation: alea() * 6 }));
    const c = p.caja || [0, 0, 0];
    s.position.set(p.en[0] + c[0] * (alea() - .5), p.en[1] + c[1] * (alea() - .5), p.en[2] + c[2] * (alea() - .5));
    s.position.addScaledVector(v, vel * edad * 0.8);
    s.position.add(new THREE.Vector3(...p.acel).multiplyScalar(edad * edad / 2));
    s.scale.setScalar(talla * 2);
    s.renderOrder = 3;
    escena.add(s);
  }
}

// ------------------------------------------------------------------ interfaz 2D
function redonda(g, x, y, w, h, r) {
  r = Math.max(0, Math.min(r, w / 2, h / 2));
  g.beginPath(); g.roundRect(x, y, w, h, r);
}
function degradado(g, n, base) {
  const a = (n.grad.giro * Math.PI) / 180;
  const cx = n.x + n.w / 2 + n.grad.dx * n.w, cy = n.y + n.h / 2 + n.grad.dy * n.h;
  const largo = Math.abs(Math.cos(a)) * n.w / 2 + Math.abs(Math.sin(a)) * n.h / 2;
  const l = g.createLinearGradient(cx - Math.cos(a) * largo, cy - Math.sin(a) * largo, cx + Math.cos(a) * largo, cy + Math.sin(a) * largo);
  const b = col(base);
  const cortes = new Set([...n.grad.color.map((k) => k[0]), ...n.grad.trans.map((k) => k[0])]);
  for (const t of [...cortes].sort((x, y) => x - y)) {
    const c = col(curva(n.grad.color, t)); c.r *= b.r; c.g *= b.g; c.b *= b.b;
    const tr = curva(n.grad.trans, t);
    l.addColorStop(Math.min(1, Math.max(0, t)), `rgba(${[c.r, c.g, c.b].map((v) => Math.round(new THREE.Color(v, v, v).convertLinearToSRGB().r * 255)).join()},${1 - tr})`);
  }
  return l;
}
const FUENTES = { FredokaOne: 'FredokaOne', LuckiestGuy: 'LuckiestGuy' };
function trocear(g, texto, ancho) {
  const salida = [];
  for (const parrafo of texto.split('\n')) {
    let linea = '';
    for (const palabra of parrafo.split(' ')) {
      const prueba = linea ? linea + ' ' + palabra : palabra;
      if (linea && g.measureText(prueba).width > ancho) { salida.push(linea); linea = palabra; } else linea = prueba;
    }
    salida.push(linea);
  }
  return salida;
}
function escribir(g, n) {
  const familia = FUENTES[n.fuente] || 'FredokaOne';
  const texto = n.rico ? n.texto.replace(/<br\s*\/?>/g, '\n').replace(/<[^>]+>/g, '') : n.texto;
  const EM = 0.86; // TextSize es la altura de línea; la letra ocupa algo menos
  const pon = (t) => { g.font = `${t * EM}px ${familia}, "Noto Color Emoji", sans-serif`; };
  // con tamaño fijo, un UIScale encoge también la letra y su contorno
  const e = n.fijo ? (n.e ?? 1) : 1;
  let t = n.max * e, lineas;
  const cabe = (s) => {
    pon(s);
    lineas = n.ajusta ? trocear(g, texto, n.w) : texto.split('\n');
    return lineas.length * s <= n.h + 0.5 && lineas.every((l) => g.measureText(l).width <= n.w + 0.5);
  };
  if (!n.fijo) {
    let lo = Math.max(1, n.min || 1), hi = Math.max(lo, n.max);
    if (!cabe(hi)) { for (let i = 0; i < 14; i++) { const m = (lo + hi) / 2; if (cabe(m)) lo = m; else hi = m; } t = lo; } else t = hi;
  }
  t = Math.max(1, Math.floor(t));
  if (!cabe(t) && !n.fijo) desbordes.push({ texto: texto.slice(0, 40), n: n.n, w: Math.round(n.w), h: Math.round(n.h), t });
  if (t < 9 && !n.tt) pequenos.push({ texto: texto.slice(0, 40), n: n.n, t });
  const alto = lineas.length * t;
  const y0 = n.ay === 'Top' ? n.y : n.ay === 'Bottom' ? n.y + n.h - alto : n.y + (n.h - alto) / 2;
  g.textBaseline = 'middle'; g.lineJoin = 'round';
  g.textAlign = n.ax === 'Left' ? 'left' : n.ax === 'Right' ? 'right' : 'center';
  const x = n.ax === 'Left' ? n.x : n.ax === 'Right' ? n.x + n.w : n.x + n.w / 2;
  // Como en Roblox, el contorno (tz) y la letra llevan cada uno SU transparencia. Con la
  // letra transparente se ve la silueta del contorno: el «fantasma» del texto fundido.
  const tt = n.tt || 0;
  lineas.forEach((l, i) => {
    const y = y0 + (i + 0.54) * t;
    if (n.tz) {
      g.save(); g.globalAlpha *= 1 - (n.tz.t || 0); g.strokeStyle = n.tz.c; g.lineWidth = n.tz.g * e * 2; g.strokeText(l, x, y);
      if (tt > 0) { g.globalAlpha *= tt; g.fillStyle = n.tz.c; g.fillText(l, x, y); }
      g.restore();
    }
    g.save(); g.globalAlpha *= 1 - tt;
    g.fillStyle = n.grad ? degradado(g, n, n.tc) : n.tc; g.fillText(l, x, y);
    g.restore();
  });
}
let desbordes = [], pequenos = [];
function pintar(g, n, S) {
  g.save();
  if (n.giro) { g.translate(n.x + n.w / 2, n.y + n.h / 2); g.rotate((n.giro * Math.PI) / 180); g.translate(-n.x - n.w / 2, -n.y - n.h / 2); }
  if (n.grupo !== undefined) {
    if (n.grupo >= 1) { g.restore(); return; }
    g.globalAlpha *= 1 - n.grupo;
  }
  if (n.fondo) {
    g.save(); g.globalAlpha *= 1 - n.ft;
    g.fillStyle = n.grad ? degradado(g, n, n.fondo) : n.fondo;
    redonda(g, n.x, n.y, n.w, n.h, n.radio || 0); g.fill(); g.restore();
  }
  if (n.borde) {
    g.save(); g.globalAlpha *= 1 - (n.borde.t || 0);
    g.strokeStyle = n.borde.c; g.lineWidth = n.borde.g;
    const k = n.borde.g / 2;
    redonda(g, n.x - k, n.y - k, n.w + n.borde.g, n.h + n.borde.g, (n.radio || 0) + k); g.stroke(); g.restore();
  }
  if (n.vista && n.vista.t < 1) miniatura(g, n, S);
  if (n.texto) escribir(g, n);
  if (n.corta || n.grupo !== undefined) { redonda(g, n.x, n.y, n.w, n.h, n.grupo !== undefined ? n.radio || 0 : 0); g.clip(); }
  for (const h of n.hijos || []) pintar(g, h, S);
  if (n.barra) { g.fillStyle = n.barra.c; redonda(g, n.x + n.w - n.barra.g, n.y + n.barra.desde * n.h, n.barra.g, n.barra.alto * n.h, n.barra.g / 2); g.fill(); }
  g.restore();
}
const aparte = new THREE.WebGLRenderer({ antialias: true, alpha: true, preserveDrawingBuffer: true });
function miniatura(g, n, S) {
  const w = Math.max(2, Math.round(n.w * S)), h = Math.max(2, Math.round(n.h * S));
  const v = n.vista, escena = new THREE.Scene();
  escena.add(new THREE.AmbientLight(col(v.amb), 2.2));
  const l = new THREE.DirectionalLight(col(v.luz), 2.2);
  l.position.set(-v.dir[0], -v.dir[1], -v.dir[2]); escena.add(l);
  anadir(escena, v.piezas, false);
  aparte.setSize(w, h, false); aparte.setClearColor(0, 0);
  aparte.render(escena, camara(v.cam, v.fov, w, h));
  g.save(); g.globalAlpha *= 1 - v.t;
  if (v.tinte === '#000000') g.filter = 'brightness(0)';
  g.drawImage(aparte.domElement, n.x, n.y, n.w, n.h); g.restore();
}

function lamina(l) {
  const S = Math.min(2, 1400 / Math.max(l.lienzo.w, l.lienzo.h));
  const c = document.createElement('canvas');
  c.width = Math.max(2, l.lienzo.w * S); c.height = Math.max(2, l.lienzo.h * S);
  const g = c.getContext('2d'); g.scale(S, S);
  for (const h of l.hijos || []) pintar(g, h, S);
  const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 8;
  const [x, y, z] = l.z;
  const caras = { Front: [x, y, 0, 0, -z / 2, Math.PI, 0], Back: [x, y, 0, 0, z / 2, 0, 0], Right: [z, y, x / 2, 0, 0, Math.PI / 2, 0], Left: [z, y, -x / 2, 0, 0, -Math.PI / 2, 0], Top: [x, z, 0, y / 2, 0, 0, -Math.PI / 2], Bottom: [x, z, 0, -y / 2, 0, 0, Math.PI / 2] };
  const [w, h, px, py, pz, ry, rx] = caras[l.cara];
  const p = new THREE.Mesh(new THREE.PlaneGeometry(w, h), new THREE.MeshBasicMaterial({ map: t, transparent: true, polygonOffset: true, polygonOffsetFactor: -4 }));
  p.position.set(px, py, pz); p.rotation.set(rx, ry, 0);
  const grupo = new THREE.Group(); grupo.matrixAutoUpdate = false; grupo.matrix.copy(matriz(l.m)); grupo.add(p);
  return grupo;
}

function cartelEn(g, c, cam, vista, S) {
  const p = new THREE.Vector3(c.en[0] + c.mundo[0], c.en[1] + c.mundo[1], c.en[2] + c.mundo[2]);
  const local = p.applyMatrix4(cam.matrixWorldInverse);
  local.x += c.desvio[0]; local.y += c.desvio[1]; local.z += c.desvio[2];
  const fondo = -local.z;
  if (fondo < 0.5 || fondo > c.lejos) return null;
  const f = vista[1] / 2 / Math.tan((cam.fov * Math.PI) / 360);
  const x = vista[0] / 2 + (local.x / fondo) * f, y = vista[1] / 2 - (local.y / fondo) * f;
  const w = c.talla[0] * (f / fondo) + c.talla[1], h = c.talla[2] * (f / fondo) + c.talla[3];
  return { fondo, x, y, w, h };
}

window.foto = (d, escala) => {
  desbordes = []; pequenos = []; azar = 7;
  const [W, H] = d.vista, S = escala;
  const cam = mundo(d, Math.round(W * S), Math.round(H * S));
  const lienzo = document.createElement('canvas');
  lienzo.width = Math.round(W * S); lienzo.height = Math.round(H * S);
  const g = lienzo.getContext('2d');
  const cc = d.correccion;
  if (cc) g.filter = `brightness(${1 + cc.brillo}) contrast(${1 + cc.contraste}) saturate(${1 + cc.saturacion})`;
  g.drawImage(render.domElement, 0, 0); g.filter = 'none';
  if (d.resplandor && d.resplandor[0] > 0) {
    g.save(); g.globalCompositeOperation = 'lighten'; g.globalAlpha = Math.min(0.4, d.resplandor[0] * 0.3);
    g.filter = `blur(${8 * S}px) brightness(1.05)`; g.drawImage(render.domElement, 0, 0); g.restore();
  }
  if (cc && cc.tinte !== '#ffffff') { g.save(); g.globalCompositeOperation = 'multiply'; g.fillStyle = cc.tinte; g.fillRect(0, 0, lienzo.width, lienzo.height); g.restore(); }
  g.scale(S, S);
  const lista = [];
  for (const c of d.carteles) { const p = cartelEn(g, c, cam, [W, H], S); if (p) lista.push([p, c]); }
  lista.sort((a, b) => b[0].fondo - a[0].fondo);
  for (const [p, c] of lista) {
    g.save(); g.translate(p.x - p.w / 2, p.y - p.h / 2); g.scale(p.w / c.lienzo.w, p.h / c.lienzo.h);
    for (const h of c.hijos || []) pintar(g, h, S);
    g.restore();
  }
  desbordes = []; pequenos = [];
  if (d.pantallas) {
    g.save(); g.translate(d.margen.izquierda, d.margen.arriba);
    for (const s of d.pantallas) for (const h of s.hijos || []) pintar(g, h, S);
    g.restore();
    // barra superior del sistema, para ver qué queda debajo
    g.save(); g.globalAlpha = 0.55; g.fillStyle = '#111';
    for (const x of [16, 68]) { redonda(g, d.margen.izquierda + x, 8, 40, Math.min(40, d.margen.arriba - 8), 20); g.fill(); }
    g.restore();
  }
  if (desbordes.length) console.log('no cabe: ' + desbordes.slice(0, 12).map((x) => `${x.n} «${x.texto}» ${x.w}×${x.h}`).join(' | '));
  if (pequenos.length) console.log('letra pequeña: ' + pequenos.slice(0, 12).map((x) => `${x.n} «${x.texto}» ${x.t}px`).join(' | '));
  return lienzo.toDataURL('image/png');
};
document.fonts.load('20px FredokaOne').then(() => document.fonts.load('20px LuckiestGuy')).then(() => { window.listo = true; });
