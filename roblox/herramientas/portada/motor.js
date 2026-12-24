/* Dibujante 3D de portadas. Común a todos los juegos: no sabe nada de ninguno.

   Cada imagen es el promedio de muchas pasadas (`muestras`). En cada una cambian un poco
   el píxel, el punto de la lente, el ángulo del sol, el trozo de cielo que alumbra y el
   momento del giro: al promediar salen solos el suavizado de bordes, el desenfoque de
   fondo, las sombras blandas, la oclusión en los rincones y la estela de lo que gira.

   Las piezas son las del juego ({f, z, m, c, mat, t}, ver mundo/volcado.luau) con los
   cantos apenas redondeados para que la luz los dibuje. */
import * as THREE from 'three';

const V = (a) => new THREE.Vector3(...a);
const GRADOS = Math.PI / 180;
const lineal = (h) => new THREE.Color(h);

// ------------------------------------------------------------------ formas
/* Un vértice = esquina · (medio − bisel) + normal · bisel. Así un canto redondeado mide lo
   mismo en una pieza grande que en una pequeña, y todas las cajas son una sola malla. */
function malla(caras) {
  const esq = [], nor = [];
  for (const cara of caras) {
    for (let i = 1; i + 1 < cara.length; i++) {
      const t = [cara[0], cara[i], cara[i + 1]];
      const p = t.map(([e, n]) => V(e).multiplyScalar(0.7).addScaledVector(V(n), 0.3));
      const g = p[1].clone().sub(p[0]).cross(p[2].clone().sub(p[0]));
      if (g.lengthSq() < 1e-12) continue;
      const media = V(t[0][1]).add(V(t[1][1])).add(V(t[2][1]));
      if (media.lengthSq() < 1e-6) media.copy(p[0]).add(p[1]).add(p[2]);
      if (g.dot(media) < 0) t.reverse();
      for (const [e, n] of t) { esq.push(...e); nor.push(...n); }
    }
  }
  return { esq: new Float32Array(esq), nor: new Float32Array(nor) };
}
const norma = (n) => { const l = Math.hypot(...n) || 1; return n.map((x) => x / l); };

function caja() {
  const caras = [], eje = (i, s) => [0, 1, 2].map((k) => (k === i ? s : 0));
  for (let a = 0; a < 3; a++) {
    const b = (a + 1) % 3, c = (a + 2) % 3;
    const punto = (sa, sb, sc) => { const e = [0, 0, 0]; e[a] = sa; e[b] = sb; e[c] = sc; return e; };
    for (const s of [-1, 1]) {
      caras.push([[-1, -1], [1, -1], [1, 1], [-1, 1]].map(([x, y]) => [punto(s, x, y), eje(a, s)]));
      // el canto entre esta cara y la siguiente, en dos tramos
      for (const q of [-1, 1]) {
        const n = (t) => norma(eje(a, s * (1 - t)).map((x, k) => x + eje(b, q * t)[k]));
        for (const t of [0, 0.5]) caras.push([[punto(s, q, -1), n(t)], [punto(s, q, 1), n(t)], [punto(s, q, 1), n(t + 0.5)], [punto(s, q, -1), n(t + 0.5)]]);
      }
    }
  }
  for (const x of [-1, 1]) for (const y of [-1, 1]) for (const z of [-1, 1]) {
    const n = (a, b, c) => [[x, y, z], norma([a * x, b * y, c * z])];
    const [A, B, C, ab, bc, ca] = [n(1, 0, 0), n(0, 1, 0), n(0, 0, 1), n(1, 1, 0), n(0, 1, 1), n(1, 0, 1)];
    caras.push([A, ab, ca], [ab, B, bc], [ca, bc, C], [ab, bc, ca]);
  }
  return malla(caras);
}
function cilindro(lados = 44) {
  const caras = [];
  for (let i = 0; i < lados; i++) {
    const g = [i, i + 1].map((k) => (k / lados) * Math.PI * 2);
    const e = (s, k) => [s, Math.cos(g[k]), Math.sin(g[k])];
    const n = (x, y, k) => [x, Math.cos(g[k]) * y, Math.sin(g[k]) * y];
    const m = Math.SQRT1_2;
    for (const s of [-1, 1]) {
      caras.push([[[s, 0, 0], [s, 0, 0]], [e(s, 0), [s, 0, 0]], [e(s, 1), [s, 0, 0]]]);
      caras.push([[e(s, 0), [s, 0, 0]], [e(s, 1), [s, 0, 0]], [e(s, 1), n(s * m, m, 1)], [e(s, 0), n(s * m, m, 0)]]);
      caras.push([[e(s, 0), n(s * m, m, 0)], [e(s, 1), n(s * m, m, 1)], [e(s, 1), n(0, 1, 1)], [e(s, 0), n(0, 1, 0)]]);
    }
    caras.push([[e(-1, 0), n(0, 1, 0)], [e(-1, 1), n(0, 1, 1)], [e(1, 1), n(0, 1, 1)], [e(1, 0), n(0, 1, 0)]]);
  }
  return malla(caras);
}
function bola(u = 36, v = 22) {
  const caras = [], p = (i, j) => {
    const a = (i / u) * Math.PI * 2, b = (j / v) * Math.PI;
    return [[0, 0, 0], [Math.cos(a) * Math.sin(b), Math.cos(b), Math.sin(a) * Math.sin(b)]];
  };
  for (let i = 0; i < u; i++) for (let j = 0; j < v; j++) caras.push([p(i, j), p(i + 1, j), p(i + 1, j + 1), p(i, j + 1)]);
  return malla(caras);
}
const plana = (vertices, caras) => malla(caras.map((c) => c.map((i) => [vertices[i], [0, 0, 0]])));
function estrella(puntas = 5, dentro = 0.5) {
  const v = [[0, 0, 1], [0, 0, -1]], caras = [], n = puntas * 2;
  for (let i = 0; i < n; i++) {
    const a = (i / n) * Math.PI * 2 + Math.PI / 2, r = i % 2 ? dentro : 1;
    v.push([Math.cos(a) * r, Math.sin(a) * r, 0]);
  }
  for (let i = 0; i < n; i++) { const a = 2 + i, b = 2 + ((i + 1) % n); caras.push([0, a, b], [1, a, b]); }
  return plana(v, caras);
}
const FORMAS = {
  b: caja(),
  c: cilindro(),
  o: bola(),
  // cuña: alta por detrás (+Z); esquina: un solo vértice alto
  w: plana([[-1, -1, -1], [1, -1, -1], [1, -1, 1], [-1, -1, 1], [-1, 1, 1], [1, 1, 1]], [[0, 1, 2, 3], [3, 2, 5, 4], [0, 4, 5, 1], [1, 5, 2], [0, 3, 4]]),
  k: plana([[-1, -1, -1], [1, -1, -1], [1, -1, 1], [-1, -1, 1], [1, 1, -1]], [[0, 1, 2, 3], [0, 4, 1], [1, 4, 2], [2, 4, 3], [3, 4, 0]]),
  e: estrella(),
};
const PLANAS = { w: true, k: true, e: true };

/* material → [rugosidad, metal, emisión] */
const ACABADOS = {
  Neon: [1, 0, 1], Foil: [0.3, 0.8, 0], Metal: [0.34, 0.7, 0], DiamondPlate: [0.36, 0.5, 0],
  Glass: [0.08, 0, 0], Ice: [0.12, 0, 0.12], Mate: [0.8, 0, 0], Brillante: [0.16, 0, 0], Estrella: [0.3, 0, 0.55],
};
const PLASTICO = [0.4, 0, 0];

// ------------------------------------------------------------------ sombreado
const VERTICE = `
precision highp float;
in vec3 position, aNor; // esquina y normal
in vec3 iPos; in vec4 iGiro; in vec3 iMed; in vec3 iCol; in vec4 iProp; in float iAlfa;
uniform mat4 uVP;
out vec3 vPos, vNor, vCol; out vec4 vProp; out float vAlfa;
vec3 gira(vec4 q, vec3 v) { return v + 2.0 * cross(q.xyz, cross(q.xyz, v) + q.w * v); }
void main() {
  vec3 local = position * (iMed - iProp.x) + aNor * iProp.x;
  vPos = iPos + gira(iGiro, local);
  vNor = gira(iGiro, aNor); vCol = iCol; vProp = iProp; vAlfa = iAlfa;
  gl_Position = uVP * vec4(vPos, 1.0);
}`;
const FRAGMENTO = `
precision highp float; precision highp sampler2DShadow;
in vec3 vPos, vNor, vCol; in vec4 vProp; in float vAlfa;
uniform vec3 uOjo;
uniform bool uPlana;
uniform vec3 uDir[3]; uniform vec3 uLuz[3]; uniform mat4 uSombra[3];
uniform sampler2DShadow uMapa0, uMapa1, uMapa2;
uniform vec2 uBias; // [profundidad, separación de la superficie en studs]
uniform vec3 uCieloAlto, uCieloMedio, uRebote, uRelleno, uRellenoDir, uSolBase;
uniform vec4 uPuntoEn[6]; uniform vec3 uPuntoLuz[6]; uniform int uPuntos;
uniform vec4 uNiebla; uniform vec2 uNieblaRango;
uniform float uNeon;
out vec4 sale;
float sombra(int i, vec3 p) {
  vec4 s = uSombra[i] * vec4(p, 1.0);
  vec3 c = s.xyz / s.w * 0.5 + 0.5;
  if (c.x < 0.0 || c.y < 0.0 || c.x > 1.0 || c.y > 1.0 || c.z > 1.0) return 1.0;
  c.z -= uBias.x;
  if (i == 0) return texture(uMapa0, c);
  if (i == 1) return texture(uMapa1, c);
  return texture(uMapa2, c);
}
vec3 entorno(vec3 d, float rug) {
  float t = d.y;
  vec3 c = t > 0.0 ? mix(uCieloMedio, uCieloAlto, pow(t, 0.55)) : mix(uCieloMedio * 0.8, uRebote, smoothstep(0.0, -0.25, t));
  // ventana de estudio: da a los plásticos y metales algo que reflejar
  float v = smoothstep(0.30, 0.42, t) * (1.0 - smoothstep(0.62, 0.78, t)) * smoothstep(-0.2, 0.5, dot(normalize(d.xz + 1e-5), normalize(uSolBase.xz)));
  c += vec3(1.6) * v * (1.0 - rug);
  return c;
}
/* los metales no reflejan el cielo (ensucia el oro) sino un plató claro con una franja */
vec3 estudio(vec3 d) {
  float t = d.y + d.x * 0.25;
  float c = mix(0.28, 0.95, smoothstep(-0.5, 0.7, t));
  c += 1.1 * smoothstep(0.18, 0.3, t) * (1.0 - smoothstep(0.42, 0.55, t));
  return vec3(c) * vec3(1.0, 0.97, 0.9);
}
void main() {
  vec3 N = uPlana ? normalize(cross(dFdx(vPos), dFdy(vPos))) : normalize(vNor);
  vec3 Ve = normalize(uOjo - vPos);
  if (dot(N, Ve) < 0.0 && uPlana) N = -N;
  float rug = vProp.y, metal = vProp.z, emite = vProp.w;
  vec3 base = vCol, luz = vec3(0.0), brillo = vec3(0.0);
  vec3 F0 = mix(vec3(0.045), base, metal);
  float nv = max(dot(N, Ve), 1e-3);
  float a = rug * rug, a2 = a * a;
  vec3 punto = vPos + N * uBias.y;
  for (int i = 0; i < 3; i++) {
    float nl = dot(N, uDir[i]);
    if (nl <= 0.0) continue;
    float s = sombra(i, punto);
    if (s <= 0.0) continue;
    luz += uLuz[i] * nl * s;
    if (i < 2) {
      vec3 H = normalize(uDir[i] + Ve);
      float nh = max(dot(N, H), 0.0), vh = max(dot(Ve, H), 0.0);
      float d = nh * nh * (a2 - 1.0) + 1.0;
      float D = a2 / (3.14159 * d * d);
      float k = (rug + 1.0) * (rug + 1.0) / 8.0;
      float G = 1.0 / ((nv * (1.0 - k) + k) * (nl * (1.0 - k) + k) * 4.0);
      vec3 F = F0 + (1.0 - F0) * pow(1.0 - vh, 5.0);
      brillo += min(D * G, 14.0) * F * uLuz[i] * nl * s;
    }
  }
  luz += uRebote * (0.5 - 0.5 * N.y);
  luz += uRelleno * max(dot(N, uRellenoDir) * 0.7 + 0.3, 0.0);
  for (int i = 0; i < uPuntos; i++) {
    vec3 L = uPuntoEn[i].xyz - vPos; float d2 = dot(L, L), r = uPuntoEn[i].w;
    float q = max(0.0, 1.0 - d2 / (r * r));
    luz += uPuntoLuz[i] * (max(dot(N, normalize(L)), 0.0) * 0.85 + 0.15) * q * q;
  }
  vec3 R = reflect(-Ve, N);
  vec3 Fr = F0 + (max(vec3(1.0 - rug), F0) - F0) * pow(1.0 - nv, 5.0);
  brillo += mix(entorno(R, rug) * 0.55, estudio(R), metal) * Fr;
  vec3 c = base * (1.0 - metal * 0.5) * luz + brillo;
  if (emite > 0.0) c = mix(c, base * uNeon * emite + vec3(0.05), min(1.0, emite));
  float lejos = length(uOjo - vPos);
  float n = uNiebla.w * smoothstep(uNieblaRango.x, uNieblaRango.y, lejos);
  c = mix(c, uNiebla.rgb, n);
  float alfa = vAlfa;
  if (alfa < 0.99) alfa = clamp(alfa + pow(1.0 - nv, 3.0) * 0.6 + dot(brillo, vec3(0.2)), 0.0, 1.0);
  sale = vec4(c * alfa, alfa);
}`;
const NADA = 'precision highp float; out vec4 sale; void main() { sale = vec4(1.0); }';
const CINTA_V = `precision highp float; in vec3 position; in vec4 color; uniform mat4 uVP; out vec4 vC;
void main() { vC = color; gl_Position = uVP * vec4(position, 1.0); }`;
const CINTA_F = `precision highp float; in vec4 vC; uniform float uSuma; out vec4 sale;
void main() { sale = vec4(vC.rgb * vC.a, vC.a * (1.0 - uSuma)); }`;

// ------------------------------------------------------------------ colocación
const giroDe = (g) => new THREE.Quaternion().setFromEuler(new THREE.Euler(g[0] * GRADOS, g[1] * GRADOS, g[2] * GRADOS, 'YXZ'));

/* Un modelo colocado: { piezas, en, giro:[cabeceo, guiñada, alabeo], escala, estira:[x,y,z],
   vueltas: grados que gira sobre su eje durante la foto, desde, vuela:[dx,dy,dz], capa,
   bisel, brillo, sinSombra } */
function prepara(modelo) {
  return modelo.piezas.map((p) => {
    const m = p.m;
    const R = new THREE.Matrix4().set(m[3], m[4], m[5], 0, m[6], m[7], m[8], 0, m[9], m[10], m[11], 0, 0, 0, 0, 1);
    let z = p.z;
    if (p.f === 'o') z = [Math.min(...z), Math.min(...z), Math.min(...z)];
    else if (p.f === 'c') { const d = Math.min(z[1], z[2]); z = [z[0], d, d]; }
    return { p, q: new THREE.Quaternion().setFromRotationMatrix(R), R, en: [m[0], m[1], m[2]], z };
  });
}

const DATOS = 18; // pos 3 · giro 4 · medio 3 · color 3 · propiedades 4 · alfa 1

function escribe(sale, o, modelo, listas, momento) {
  const s = modelo.escala || 1, e = modelo.estira || [1, 1, 1];
  const Q = giroDe(modelo.giro || [0, 0, 0]);
  if (modelo.vueltas) Q.multiply(new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, 1, 0), ((modelo.desde || 0) + modelo.vueltas * momento) * GRADOS));
  const T = V(modelo.en || [0, 0, 0]);
  if (modelo.vuela) T.addScaledVector(V(modelo.vuela), momento - 0.5);
  const v = new THREE.Vector3(), q = new THREE.Quaternion();
  for (const d of listas) {
    v.set(d.en[0] * e[0] * s, d.en[1] * e[1] * s, d.en[2] * e[2] * s).applyQuaternion(Q).add(T);
    q.copy(Q).multiply(d.q);
    const r = d.R.elements;
    // lo que se estira cada lado de una pieza girada
    const lado = (i) => Math.hypot(r[i * 4] * e[0], r[i * 4 + 1] * e[1], r[i * 4 + 2] * e[2]);
    const h = [0, 1, 2].map((i) => (d.z[i] / 2) * s * (d.p.f === 'o' ? 1 : lado(i)));
    const menor = Math.min(...h);
    const bisel = d.p.f === 'o' ? h[0] : PLANAS[d.p.f] ? 0 : Math.min((modelo.bisel ?? 0.075) * s, menor * 0.55);
    const ac = ACABADOS[d.p.mat] || PLASTICO;
    const c = d.color || (d.color = lineal(d.p.c));
    const k = modelo.luz || 1;
    sale.set([v.x, v.y, v.z, q.x, q.y, q.z, q.w, h[0], h[1], h[2], c.r * k, c.g * k, c.b * k, bisel, modelo.rugosidad ?? ac[0], ac[1], ac[2] * (modelo.brillo ?? 1), (d.p.t || 0) > 0.3 ? 1 - d.p.t : 1], o);
    o += DATOS;
  }
  return o;
}

// ------------------------------------------------------------------ motor
export function crearMotor() {
  const lienzo = document.createElement('canvas');
  const render = new THREE.WebGLRenderer({ canvas: lienzo, antialias: false, alpha: true, powerPreference: 'high-performance' });
  render.autoClear = false;
  render.outputColorSpace = THREE.LinearSRGBColorSpace;
  const camaraVacia = new THREE.Camera();

  const profundidad = (n) => {
    const t = new THREE.WebGLRenderTarget(n, n, { depthBuffer: true });
    t.depthTexture = new THREE.DepthTexture(n, n, THREE.FloatType);
    t.depthTexture.compareFunction = THREE.LessEqualCompare;
    t.depthTexture.magFilter = t.depthTexture.minFilter = THREE.LinearFilter;
    return t;
  };
  let mapas = null;

  function material(plana, transparente) {
    return new THREE.RawShaderMaterial({
      glslVersion: THREE.GLSL3, vertexShader: VERTICE, fragmentShader: FRAGMENTO, uniforms: comunes(plana),
      transparent: transparente, depthWrite: !transparente, side: plana ? THREE.DoubleSide : THREE.FrontSide,
      blending: THREE.CustomBlending, blendSrc: THREE.OneFactor, blendDst: transparente ? THREE.OneMinusSrcAlphaFactor : THREE.ZeroFactor,
      blendSrcAlpha: THREE.OneFactor, blendDstAlpha: transparente ? THREE.OneMinusSrcAlphaFactor : THREE.ZeroFactor,
    });
  }
  const U = {
    uVP: { value: new THREE.Matrix4() }, uOjo: { value: new THREE.Vector3() },
    uDir: { value: [0, 1, 2].map(() => new THREE.Vector3(0, 1, 0)) }, uLuz: { value: [0, 1, 2].map(() => new THREE.Vector3()) },
    uSombra: { value: [0, 1, 2].map(() => new THREE.Matrix4()) },
    uMapa0: { value: null }, uMapa1: { value: null }, uMapa2: { value: null }, uBias: { value: new THREE.Vector2() },
    uCieloAlto: { value: new THREE.Vector3() }, uCieloMedio: { value: new THREE.Vector3() }, uRebote: { value: new THREE.Vector3() },
    uRelleno: { value: new THREE.Vector3() }, uRellenoDir: { value: new THREE.Vector3(0, 0, 1) }, uSolBase: { value: new THREE.Vector3(0, 1, 0) },
    uPuntoEn: { value: Array.from({ length: 6 }, () => new THREE.Vector4()) }, uPuntoLuz: { value: Array.from({ length: 6 }, () => new THREE.Vector3()) }, uPuntos: { value: 0 },
    uNiebla: { value: new THREE.Vector4() }, uNieblaRango: { value: new THREE.Vector2(1, 2) }, uNeon: { value: 1.5 },
  };
  const comunes = (plana) => ({ ...U, uPlana: { value: plana } });
  const sombreado = new THREE.RawShaderMaterial({ glslVersion: THREE.GLSL3, vertexShader: VERTICE, fragmentShader: NADA, uniforms: { uVP: { value: new THREE.Matrix4() } }, side: THREE.DoubleSide, colorWrite: false });
  const cinta = (suma) => new THREE.RawShaderMaterial({
    glslVersion: THREE.GLSL3, vertexShader: CINTA_V, fragmentShader: CINTA_F, uniforms: { uVP: U.uVP, uSuma: { value: suma ? 1 : 0 } }, side: THREE.DoubleSide, transparent: true, depthWrite: false,
    blending: THREE.CustomBlending, blendSrc: THREE.OneFactor, blendDst: THREE.OneMinusSrcAlphaFactor, blendSrcAlpha: THREE.OneFactor, blendDstAlpha: THREE.OneMinusSrcAlphaFactor,
  });

  // suma de pasadas
  const sumaEscena = new THREE.Scene();
  const sumaMaterial = new THREE.RawShaderMaterial({
    glslVersion: THREE.GLSL3,
    vertexShader: 'in vec3 position; void main() { gl_Position = vec4(position.xy, 0.0, 1.0); }',
    fragmentShader: 'precision highp float; uniform sampler2D uT; uniform float uK; out vec4 s; void main() { s = min(texelFetch(uT, ivec2(gl_FragCoord.xy), 0), vec4(60.0)) * uK; }',
    uniforms: { uT: { value: null }, uK: { value: 1 } }, depthTest: false, depthWrite: false, transparent: true,
    blending: THREE.CustomBlending, blendSrc: THREE.OneFactor, blendDst: THREE.OneFactor, blendSrcAlpha: THREE.OneFactor, blendDstAlpha: THREE.OneFactor,
  });
  const triangulo = new THREE.BufferGeometry();
  triangulo.setAttribute('position', new THREE.Float32BufferAttribute([-1, -1, 0, 3, -1, 0, -1, 3, 0], 3));
  const sumaMalla = new THREE.Mesh(triangulo, sumaMaterial); sumaMalla.frustumCulled = false; sumaEscena.add(sumaMalla);

  function loteDe(forma, cuantos) {
    const g = new THREE.InstancedBufferGeometry();
    g.setAttribute('position', new THREE.BufferAttribute(FORMAS[forma].esq, 3));
    g.setAttribute('aNor', new THREE.BufferAttribute(FORMAS[forma].nor, 3));
    const datos = new Float32Array(cuantos * DATOS);
    const b = new THREE.InstancedInterleavedBuffer(datos, DATOS); b.setUsage(THREE.DynamicDrawUsage);
    [['iPos', 3, 0], ['iGiro', 4, 3], ['iMed', 3, 7], ['iCol', 3, 10], ['iProp', 4, 13], ['iAlfa', 1, 17]].forEach(([n, t, d]) => g.setAttribute(n, new THREE.InterleavedBufferAttribute(b, t, d)));
    g.instanceCount = cuantos;
    return { g, datos, b };
  }

  /* Dibuja la escena y devuelve, por capa, un Float32Array RGBA lineal premultiplicado. */
  function unaParte(escena, W, H, muestras) {
    const luces = escena.luz, cam = escena.camara;
    const talla = escena.sombras || 2048;
    if (!mapas || mapas.talla !== talla) { mapas = [talla, talla, Math.min(talla, 1536)].map(profundidad); mapas.talla = talla; }
    render.setSize(W, H, false);

    // --- lotes por capa, forma y transparencia
    const capas = {}, lotes = new Map(), basura = [];
    const ojo = V(cam.de);
    for (const modelo of escena.modelos) {
      const capa = modelo.capa || 'fondo';
      capas[capa] = capas[capa] || { opacos: new THREE.Scene(), claros: new THREE.Scene() };
      for (const d of prepara(modelo)) {
        const claro = (d.p.t || 0) > 0.3; // hielo y gominola, casi opacos, se dibujan opacos
        const clave = `${capa}|${d.p.f}|${claro}|${!!modelo.sinSombra}`;
        if (!lotes.has(clave)) lotes.set(clave, { capa, forma: d.p.f, claro, sombra: !modelo.sinSombra && !claro, grupos: new Map(), n: 0 });
        const l = lotes.get(clave);
        if (!l.grupos.has(modelo)) l.grupos.set(modelo, []);
        l.grupos.get(modelo).push(d); l.n++;
      }
    }
    const quietos = new THREE.Scene();
    for (const l of lotes.values()) {
      const { g, datos, b } = loteDe(l.forma, l.n);
      l.datos = datos; l.b = b;
      let grupos = [...l.grupos];
      if (l.claro) grupos.sort((x, y) => ojo.distanceTo(V(y[0].en || [0, 0, 0])) - ojo.distanceTo(V(x[0].en || [0, 0, 0])));
      let o = 0; l.vivos = [];
      for (const [modelo, lista] of grupos) {
        if (modelo.vueltas || modelo.vuela) l.vivos.push([o, modelo, lista]);
        o = escribe(datos, o, modelo, lista, 0.5);
      }
      const m = new THREE.Mesh(g, material(!!PLANAS[l.forma], l.claro)); m.frustumCulled = false;
      capas[l.capa][l.claro ? 'claros' : 'opacos'].add(m);
      if (l.sombra) { const s = new THREE.Mesh(g, sombreado); s.frustumCulled = false; quietos.add(s); }
      basura.push(g, m.material);
    }
    for (const c of escena.cintas || []) {
      const capa = c.capa || 'fondo';
      capas[capa] = capas[capa] || { opacos: new THREE.Scene(), claros: new THREE.Scene() };
      const g = new THREE.BufferGeometry();
      g.setAttribute('position', new THREE.Float32BufferAttribute(c.puntos.flat(), 3));
      g.setAttribute('color', new THREE.Float32BufferAttribute(c.colores.flat(), 4));
      const ind = []; for (let i = 0; i + 3 < c.puntos.length; i += 2) ind.push(i, i + 1, i + 2, i + 1, i + 3, i + 2);
      g.setIndex(ind);
      const m = new THREE.Mesh(g, cinta(c.suma)); m.frustumCulled = false; m.renderOrder = c.orden || 5;
      capas[capa].claros.add(m); basura.push(g, m.material);
    }

    // --- luces fijas
    const vec = (c, k = 1) => { const x = lineal(c); return new THREE.Vector3(x.r * k, x.g * k, x.b * k); };
    const cielo = luces.cielo, alto = vec(cielo.arriba, cielo.fuerza ?? 1), medio = vec(cielo.medio, cielo.fuerza ?? 1);
    U.uCieloAlto.value.copy(alto); U.uCieloMedio.value.copy(medio);
    U.uRebote.value.copy(luces.rebote ? vec(luces.rebote.color, luces.rebote.fuerza ?? 0.4) : new THREE.Vector3());
    U.uRelleno.value.copy(luces.relleno ? vec(luces.relleno.color, luces.relleno.fuerza ?? 0.4) : new THREE.Vector3());
    if (luces.relleno) U.uRellenoDir.value.copy(V(luces.relleno.de).normalize());
    U.uNeon.value = luces.neon ?? 1.5;
    const puntos = (luces.puntos || []).slice(0, 6); U.uPuntos.value = puntos.length;
    puntos.forEach((p, i) => { U.uPuntoEn.value[i].set(...p.en, p.radio); U.uPuntoLuz.value[i].copy(vec(p.color, p.fuerza)); });
    const ni = luces.niebla;
    if (ni) { const c = vec(ni.color); U.uNiebla.value.set(c.x, c.y, c.z, ni.hasta ?? 1); U.uNieblaRango.value.set(ni.cerca, ni.lejos); } else U.uNiebla.value.set(0, 0, 0, 0);

    const zona = escena.sombra || { centro: cam.a, radio: 40 };
    const centro = V(zona.centro), R = zona.radio;
    const base = (d) => { const z = d.clone().normalize(); const x = new THREE.Vector3(0, 1, 0).cross(z); if (x.lengthSq() < 1e-6) x.set(1, 0, 0); x.normalize(); return [x, z.clone().cross(x), z]; };
    const orto = new THREE.OrthographicCamera(-R, R, R, -R, 1, R * 12);
    function sombraDesde(i, dir) {
      orto.position.copy(centro).addScaledVector(dir, R * 6);
      orto.up.set(0, Math.abs(dir.y) > 0.99 ? 0 : 1, Math.abs(dir.y) > 0.99 ? 1 : 0);
      orto.lookAt(centro); orto.updateMatrixWorld(); orto.updateProjectionMatrix();
      const m = U.uSombra.value[i].multiplyMatrices(orto.projectionMatrix, orto.matrixWorldInverse);
      sombreado.uniforms.uVP.value.copy(m); sombreado.uniformsNeedUpdate = true;
      render.setRenderTarget(mapas[i]); render.clear(true, true, false);
      render.render(quietos, camaraVacia);
    }
    U.uBias.value.set(0.035 / (R * 12), (2 * R / talla) * 1.4);
    U.uMapa0.value = mapas[0].depthTexture; U.uMapa1.value = mapas[1].depthTexture; U.uMapa2.value = mapas[2].depthTexture;

    // --- cámara
    const camara = new THREE.PerspectiveCamera(cam.fov || 50, W / H, 0.2, 4000);
    camara.position.copy(ojo); camara.lookAt(V(cam.a)); camara.rotateZ((cam.giro || 0) * GRADOS); camara.updateMatrixWorld();
    const [ex, ey, ez] = [0, 1, 2].map((i) => new THREE.Vector3().setFromMatrixColumn(camara.matrixWorld, i));
    const lente = cam.lente || { apertura: 0 };
    const foco = lente.en ? Math.abs(V(lente.en).sub(ojo).dot(ez)) : lente.foco || V(cam.a).distanceTo(ojo);

    const pasada = new THREE.WebGLRenderTarget(W, H, { type: THREE.HalfFloatType, minFilter: THREE.NearestFilter, magFilter: THREE.NearestFilter });
    const sumas = {};
    for (const n of Object.keys(capas)) {
      sumas[n] = new THREE.WebGLRenderTarget(W, H, { type: THREE.FloatType, depthBuffer: false, minFilter: THREE.NearestFilter, magFilter: THREE.NearestFilter });
      render.setRenderTarget(sumas[n]); render.setClearColor(0, 0); render.clear();
    }
    const radical = (i, b) => { let f = 1, r = 0; while (i > 0) { f /= b; r += f * (i % b); i = Math.floor(i / b); } return r; };
    const disco = (u, v) => { const r = Math.sqrt(u), a = v * Math.PI * 2; return [r * Math.cos(a), r * Math.sin(a)]; };
    const colorDe = (l) => vec(l.color, l.fuerza);

    for (let k = 0; k < muestras; k++) {
      const n = k + 1;
      // lo que se mueve durante la foto
      const momento = (k * 0.618034 + 0.31) % 1;
      for (const l of lotes.values()) if (l.vivos.length) { for (const [o, modelo, lista] of l.vivos) escribe(l.datos, o, modelo, lista, momento); l.b.needsUpdate = true; }
      // sol y contraluz: discos, no puntos
      [luces.sol, luces.contra].forEach((l, i) => {
        if (!l) { U.uLuz.value[i].set(0, 0, 0); return; }
        const [x, y, z] = base(V(l.de));
        const [a, b] = disco(radical(n, 5 + i * 6), radical(n, 7 + i * 6));
        const t = Math.tan((l.blando ?? 2.5) * GRADOS);
        const d = z.clone().addScaledVector(x, a * t).addScaledVector(y, b * t).normalize();
        U.uDir.value[i].copy(d); U.uLuz.value[i].copy(colorDe(l));
        sombraDesde(i, d);
        if (i === 0) U.uSolBase.value.copy(z);
      });
      // un trozo de cielo por pasada: sumados dan la oclusión ambiental
      const y = (((k * 0.7548777 + 0.5) % 1) * 0.97) + 0.03, phi = k * 2.399963, s = Math.sqrt(1 - y * y);
      const d = new THREE.Vector3(Math.cos(phi) * s, y, Math.sin(phi) * s);
      U.uDir.value[2].copy(d); U.uLuz.value[2].copy(medio).lerp(alto, Math.pow(y, 0.6)).multiplyScalar(2);
      sombraDesde(2, d);
      // cámara: píxel y lente
      const [lx, ly] = disco(radical(n, 11), radical(n, 13)).map((v) => v * (lente.apertura || 0));
      const px = (radical(n, 2) - 0.5) * 2 / W * 1.15, py = (radical(n, 3) - 0.5) * 2 / H * 1.15;
      const pos = ojo.clone().addScaledVector(ex, lx).addScaledVector(ey, ly);
      const vista = camara.matrixWorld.clone().setPosition(pos).invert();
      const P = camara.projectionMatrix.clone();
      P.elements[8] = -P.elements[0] * lx / foco + px; P.elements[9] = -P.elements[5] * ly / foco + py;
      U.uVP.value.multiplyMatrices(P, vista); U.uOjo.value.copy(pos);
      for (const nombre of Object.keys(capas)) {
        render.setRenderTarget(pasada); render.setClearColor(0, 0); render.clear();
        for (const e of [capas[nombre].opacos, capas[nombre].claros]) for (const m of e.children) m.material.uniformsNeedUpdate = true;
        render.render(capas[nombre].opacos, camaraVacia);
        render.render(capas[nombre].claros, camaraVacia);
        sumaMaterial.uniforms.uT.value = pasada.texture; sumaMaterial.uniforms.uK.value = 1 / muestras;
        render.setRenderTarget(sumas[nombre]); render.render(sumaEscena, camaraVacia);
      }
    }
    const salida = {};
    for (const n of Object.keys(capas)) {
      const b = new Float32Array(W * H * 4);
      render.readRenderTargetPixels(sumas[n], 0, 0, W, H, b);
      salida[n] = b; sumas[n].dispose();
    }
    pasada.dispose(); basura.forEach((x) => x.dispose()); render.setRenderTarget(null);
    const VP = camara.projectionMatrix.clone().multiply(camara.matrixWorldInverse);
    const proyecta = (p) => { const v = new THREE.Vector4(...p, 1).applyMatrix4(VP); return [(v.x / v.w * 0.5 + 0.5) * W, (0.5 - v.y / v.w * 0.5) * H, v.w]; };
    return { capas: salida, proyecta };
  }
  /* La escena y sus `partes`: otras escenas con su cámara y su luz, para dividir la imagen.
     Las capas de una parte se llaman «parte/capa». */
  function dibuja(escena, W, H, muestras) {
    const f = escena.modelos ? unaParte(escena, W, H, muestras) : { capas: {} };
    f.partes = {};
    for (const p of escena.partes || []) {
      const q = unaParte({ sombras: escena.sombras, ...p }, W, H, muestras);
      for (const n in q.capas) f.capas[`${p.id}/${n}`] = q.capas[n];
      f.partes[p.id] = q.proyecta;
    }
    return f;
  }
  return { dibuja };
}
