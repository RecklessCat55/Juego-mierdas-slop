/* El montaje 2D: revela las capas del motor, pone detrás y delante cielo, rayos, estallidos,
   rayas de velocidad y texto, y suma el resplandor. Una escena es una lista de capas que se
   pintan en orden; todo está en píxeles de la imagen final o anclado a un punto del mundo. */

export function azar(semilla) {
  let a = (semilla * 2654435761) >>> 0 || 1;
  return () => { a |= 0; a = (a + 0x6d2b79f5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
}
const hoja = (w, h) => { const c = document.createElement('canvas'); c.width = w; c.height = h; return c; };
const rgb = (h) => { const n = parseInt(h.slice(1), 16); return h.length === 4 ? [((n >> 8) & 15) * 17, ((n >> 4) & 15) * 17, (n & 15) * 17] : [(n >> 16) & 255, (n >> 8) & 255, n & 255]; };
const tinta = (h, a) => { const [r, g, b] = rgb(h); return `rgba(${r},${g},${b},${a})`; };

// ------------------------------------------------------------------ revelado
const GAMMA = new Uint8ClampedArray(4097);
for (let i = 0; i <= 4096; i++) { const x = i / 4096; GAMMA[i] = Math.round((x <= 0.0031308 ? x * 12.92 : 1.055 * Math.pow(x, 1 / 2.4) - 0.055) * 255); }

/* De luz lineal a pantalla: exposición, saturación y un hombro suave que no lava el color. */
function revela(datos, W, H, a = {}) {
  const c = hoja(W, H), g = c.getContext('2d'), im = g.createImageData(W, H), s = im.data;
  const ex = a.exposicion ?? 1, sat = a.saturacion ?? 1.12, con = a.contraste ?? 1.06, T = a.tinte ? rgb(a.tinte).map((x) => x / 255) : [1, 1, 1];
  for (let y = 0; y < H; y++) {
    let i = (H - 1 - y) * W * 4, o = y * W * 4;
    for (let x = 0; x < W; x++, i += 4, o += 4) {
      const alfa = datos[i + 3];
      if (alfa < 0.002) continue;
      let r = datos[i] / alfa * ex * T[0], v = datos[i + 1] / alfa * ex * T[1], b = datos[i + 2] / alfa * ex * T[2];
      const l = r * 0.2126 + v * 0.7152 + b * 0.0722;
      const kc = l > 1e-5 ? Math.pow(l / 0.22, con - 1) : 1;
      r = Math.max(0, (l + (r - l) * sat) * kc); v = Math.max(0, (l + (v - l) * sat) * kc); b = Math.max(0, (l + (b - l) * sat) * kc);
      const p = Math.max(r, v, b), C = 0.72;
      if (p > C) {
        const d = 1 - C, np = 1 - d * d / (p + d - C), k = np / p, m = 1 - 1 / (0.16 * (p - np) + 1);
        r = r * k * (1 - m) + np * m; v = v * k * (1 - m) + np * m; b = b * k * (1 - m) + np * m;
      }
      s[o] = GAMMA[Math.min(4096, r * 4096) | 0]; s[o + 1] = GAMMA[Math.min(4096, v * 4096) | 0]; s[o + 2] = GAMMA[Math.min(4096, b * 4096) | 0];
      s[o + 3] = Math.min(255, alfa * 255 + 0.5);
    }
  }
  g.putImageData(im, 0, 0);
  return c;
}

/* Resplandor de lo que pasa de blanco, a varios radios. */
function resplandor(listas, W, H, umbral, radios) {
  const q = 4, w = Math.ceil(W / q), h = Math.ceil(H / q), sum = new Float32Array(w * h * 3);
  const base = new Float32Array(w * h * 3);
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const i = ((H - 1 - y) * W + x) * 4; let r = 0, g = 0, b = 0;
    for (const d of listas) { const k = 1 - d[i + 3]; r = r * k + d[i]; g = g * k + d[i + 1]; b = b * k + d[i + 2]; }
    const m = Math.max(r, g, b); if (m <= umbral) continue;
    const k = Math.min(3, m - umbral) / m / (q * q), o = ((y >> 2) * w + (x >> 2)) * 3;
    base[o] += r * k; base[o + 1] += g * k; base[o + 2] += b * k;
  }
  const pasa = (src, r) => {
    const n = Math.ceil(r * 2.5), nuc = []; let t = 0;
    for (let i = -n; i <= n; i++) { const v = Math.exp(-(i * i) / (2 * r * r)); nuc.push(v); t += v; }
    const a = new Float32Array(src.length), b = new Float32Array(src.length);
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) for (let k = -n; k <= n; k++) { const xx = Math.min(w - 1, Math.max(0, x + k)), f = nuc[k + n] / t; for (let c = 0; c < 3; c++) a[(y * w + x) * 3 + c] += src[(y * w + xx) * 3 + c] * f; }
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) for (let k = -n; k <= n; k++) { const yy = Math.min(h - 1, Math.max(0, y + k)), f = nuc[k + n] / t; for (let c = 0; c < 3; c++) b[(y * w + x) * 3 + c] += a[(yy * w + x) * 3 + c] * f; }
    return b;
  };
  for (const [r, f] of radios) { const b = pasa(base, r * (W / 1920) / q * 1); for (let i = 0; i < sum.length; i++) sum[i] += b[i] * f; }
  const c = hoja(w, h), g = c.getContext('2d'), im = g.createImageData(w, h);
  for (let i = 0; i < w * h; i++) { for (let k = 0; k < 3; k++) im.data[i * 4 + k] = GAMMA[Math.min(4096, (1 - Math.exp(-sum[i * 3 + k])) * 4096) | 0]; im.data[i * 4 + 3] = 255; }
  g.putImageData(im, 0, 0);
  return c;
}

// ------------------------------------------------------------------ capas 2D
function silueta(capa, color) {
  const c = hoja(capa.width, capa.height), g = c.getContext('2d');
  g.drawImage(capa, 0, 0); g.globalCompositeOperation = 'source-in'; g.fillStyle = color; g.fillRect(0, 0, c.width, c.height);
  return c;
}
function trazaEstrella(g, x, y, r1, r2, n, giro = 0, alea = null) {
  g.beginPath();
  for (let i = 0; i < n * 2; i++) {
    const a = (i / (n * 2)) * Math.PI * 2 + giro, r = (i % 2 ? r2 : r1) * (alea ? 0.78 + alea() * 0.44 : 1);
    g.lineTo(x + Math.cos(a) * r, y + Math.sin(a) * r);
  }
  g.closePath();
}

const PINTA = {
  cielo(g, c, S) {
    const l = c.radial ? g.createRadialGradient(c.radial[0] * S.W, c.radial[1] * S.H, 0, c.radial[0] * S.W, c.radial[1] * S.H, c.radial[2] * S.W) : g.createLinearGradient(0, 0, 0, S.H);
    for (const [t, col] of c.colores) l.addColorStop(t, col);
    g.fillStyle = l; g.fillRect(0, 0, S.W, S.H);
  },
  /* sol naciente: gajos que salen de un punto (`colores` los va turnando) */
  rayos(g, c, S) {
    const [x, y] = S.punto(c.en), n = c.n || 14, L = Math.hypot(S.W, S.H);
    const tono = (col) => { const l = g.createRadialGradient(x, y, 0, x, y, (c.hasta || 0.7) * S.W); l.addColorStop(0, tinta(col, c.alfa ?? 0.35)); l.addColorStop(1, tinta(col, c.alfaFin ?? 0)); return l; };
    const tonos = (c.colores || [c.color]).map(tono);
    g.globalCompositeOperation = c.modo || 'source-over';
    for (let i = 0; i < n; i++) {
      g.fillStyle = tonos[i % tonos.length];
      const a = ((i + (c.giro || 0)) / n) * Math.PI * 2, b = (Math.PI / n) * (c.ancho || 1);
      g.beginPath(); g.moveTo(x, y); g.lineTo(x + Math.cos(a - b / 2) * L, y + Math.sin(a - b / 2) * L); g.lineTo(x + Math.cos(a + b / 2) * L, y + Math.sin(a + b / 2) * L); g.fill();
    }
  },
  /* rayas de velocidad hacia un punto, dejando libre el centro */
  velocidad(g, c, S) {
    const [x, y] = S.punto(c.en), r = azar(c.semilla || 3), L = Math.hypot(S.W, S.H) * 1.1;
    g.globalCompositeOperation = c.modo || 'source-over';
    for (let i = 0; i < (c.n || 60); i++) {
      const a = c.abanico ? (c.abanico[0] + (c.abanico[1] - c.abanico[0]) * r()) * Math.PI / 180 : r() * Math.PI * 2;
      const d = (c.dentro || 0.35) * S.W * (0.8 + r() * 0.7), w = (c.grosor || 0.012) * (0.25 + r()) * S.u;
      const k = [Math.cos(a), Math.sin(a) * (c.achata || 1)];
      const l = g.createLinearGradient(x + k[0] * d, y + k[1] * d, x + k[0] * L, y + k[1] * L);
      l.addColorStop(0, tinta(c.color || '#ffffff', 0)); l.addColorStop(0.35, tinta(c.color || '#ffffff', (c.alfa ?? 0.6) * (0.4 + r() * 0.6))); l.addColorStop(1, tinta(c.color || '#ffffff', c.alfa ?? 0.6));
      g.fillStyle = l; g.beginPath(); g.moveTo(x + k[0] * d, y + k[1] * d);
      g.lineTo(x + k[0] * L - Math.sin(a) * w * 1000, y + k[1] * L + Math.cos(a) * w * 1000); g.lineTo(x + k[0] * L + Math.sin(a) * w * 1000, y + k[1] * L - Math.cos(a) * w * 1000); g.fill();
    }
  },
  /* golpe de tebeo: estrella irregular con borde */
  estallido(g, c, S) {
    const [x, y] = S.punto(c.en), k = S.u;
    for (const [i, a] of (c.anillos || [{ r: 200, color: '#ffffff' }]).entries()) {
      trazaEstrella(g, x, y, a.r * k, a.r * k * (c.dentro ?? 0.52), c.puntas || 11, (c.giro || 0) + i * 0.05, azar(c.semilla || 5));
      if (a.borde) { g.lineJoin = 'round'; g.lineWidth = a.borde * k * 2; g.strokeStyle = a.bordeColor || '#231c33'; g.stroke(); }
      const l = g.createRadialGradient(x, y, 0, x, y, a.r * k);
      l.addColorStop(0, a.centro || a.color); l.addColorStop(1, a.color);
      g.fillStyle = l; g.globalAlpha = a.alfa ?? 1; g.fill(); g.globalAlpha = 1;
    }
  },
  halo(g, c, S) {
    const [x, y] = S.punto(c.en), r = c.r * S.u;
    g.globalCompositeOperation = c.modo || 'screen';
    g.save(); g.translate(x, y); g.scale(1, c.achata || 1);
    const l = g.createRadialGradient(0, 0, (c.dentro || 0) * r, 0, 0, r);
    l.addColorStop(0, tinta(c.color, c.alfa ?? 0.8)); l.addColorStop(0.45, tinta(c.color, (c.alfa ?? 0.8) * 0.38)); l.addColorStop(1, tinta(c.color, 0));
    g.fillStyle = l; g.fillRect(-r, -r, r * 2, r * 2); g.restore();
  },
  /* destellos de cuatro puntas */
  destellos(g, c, S) {
    const r = azar(c.semilla || 9);
    g.globalCompositeOperation = c.modo || 'lighter';
    const lista = c.puntos || Array.from({ length: c.n }, () => ({ en: [c.caja[0] + r() * c.caja[2], c.caja[1] + r() * c.caja[3]], r: c.r * (0.35 + r() * 0.9) }));
    for (const p of lista) {
      const [x, y] = S.punto(p.en), R = p.r * S.u, col = p.color || c.color || '#ffffff';
      const l = g.createRadialGradient(x, y, 0, x, y, R * 0.8); l.addColorStop(0, tinta(col, 0.75)); l.addColorStop(0.3, tinta(col, 0.22)); l.addColorStop(1, tinta(col, 0));
      g.fillStyle = l; g.fillRect(x - R, y - R, R * 2, R * 2);
      g.fillStyle = tinta('#ffffff', c.alfa ?? 0.95); g.save(); g.translate(x, y); g.rotate(p.giro || 0);
      g.beginPath();
      for (let i = 0; i < 4; i++) { const a = i * Math.PI / 2, b = a + Math.PI / 4; g.lineTo(Math.cos(a) * R, Math.sin(a) * R); g.quadraticCurveTo(Math.cos(b) * R * 0.09, Math.sin(b) * R * 0.09, Math.cos(a + Math.PI / 2) * R, Math.sin(a + Math.PI / 2) * R); }
      g.fill(); g.restore();
    }
  },
  /* Texto gordo: contornos, canto hacia abajo, degradado y brillo. Cada letra baila un poco. */
  texto(g, c, S) {
    const k = S.u, T = c.alto * k, [x, y] = S.punto(c.en);
    const familia = c.fuente || 'LuckiestGuy';
    g.save(); g.translate(x, y); g.rotate((c.giro || 0) * Math.PI / 180); if (c.sesga) g.transform(1, 0, -c.sesga, 1, 0, 0);
    g.font = `${T}px ${familia}`; g.textBaseline = 'alphabetic'; g.lineJoin = 'round'; g.textAlign = 'left';
    const letras = [...c.texto], sep = (c.separa || 0) * T;
    let ancho = 0; const pos = letras.map((l) => { const w = g.measureText(l).width; const p = ancho; ancho += w + sep; return [l, p, w]; }); ancho -= sep;
    if (c.anchoMax && ancho > c.anchoMax * k) { const f = c.anchoMax * k / ancho; g.scale(f, f); }
    const x0 = c.ancla === 'izq' ? 0 : c.ancla === 'der' ? -ancho : -ancho / 2;
    const r = azar(c.semilla || 4), baile = pos.map((_, i) => ({ dy: (c.baile || 0) * T * ((i % 2 ? 1 : -1) * 0.5 + (r() - 0.5) * 0.4), a: (c.baile || 0) * (r() - 0.5) * 0.9, arco: c.arco ? -Math.sin(((pos[i][1] + pos[i][2] / 2) / ancho) * Math.PI) * c.arco * T : 0 }));
    const cada = (fn) => pos.forEach(([l, px, w], i) => { g.save(); g.translate(x0 + px + w / 2, baile[i].dy + baile[i].arco); g.rotate(baile[i].a); fn(l, -w / 2); g.restore(); });
    const canto = (c.canto || 0) * k;
    const bordes = c.bordes || [];
    if (c.sombra) { g.save(); g.shadowColor = c.sombra.color; g.shadowBlur = c.sombra.r * k; g.shadowOffsetY = (c.sombra.y || 0) * k; g.fillStyle = c.sombra.color; g.strokeStyle = c.sombra.color; g.lineWidth = (bordes[0]?.px || 0) * 2 * k; cada((l, px) => { g.strokeText(l, px, canto); }); g.restore(); }
    for (const b of bordes) { g.lineWidth = b.px * 2 * k; g.strokeStyle = b.color; for (let d = b.sinCanto ? 0 : canto; d >= 0; d -= Math.max(1, k * 1.5)) cada((l, px) => g.strokeText(l, px, d)); }
    if (canto && c.cantoColor) for (let d = canto; d > 0; d -= Math.max(1, k * 1.5)) { g.fillStyle = c.cantoColor; cada((l, px) => g.fillText(l, px, d)); }
    const l = g.createLinearGradient(0, -T * 0.76, 0, T * 0.04);
    (c.relleno.length === 2 ? [[0, c.relleno[0]], [1, c.relleno[1]]] : c.relleno).forEach(([t, col]) => l.addColorStop(t, col));
    g.fillStyle = l; cada((q, px) => g.fillText(q, px, 0));
    if (c.brillo) { // media letra más clara, recortada con una curva
      const capa = hoja(S.W, S.H), h = capa.getContext('2d'); h.setTransform(g.getTransform()); h.font = g.font; h.textBaseline = 'alphabetic';
      pos.forEach(([q, px, w], i) => { h.save(); h.translate(x0 + px + w / 2, baile[i].dy + baile[i].arco); h.rotate(baile[i].a); h.fillStyle = '#fff'; h.fillText(q, -w / 2, 0); h.globalCompositeOperation = 'source-over'; h.restore(); });
      h.globalCompositeOperation = 'destination-in'; h.beginPath(); h.rect(x0 - T, -T * 1.6, ancho + T * 2, T * 1.22); h.fill();
      g.save(); g.setTransform(1, 0, 0, 1, 0, 0); g.globalAlpha = c.brillo; g.drawImage(capa, 0, 0); g.restore();
    }
    g.restore();
  },
  /* zona oscura o clara para que se lea el texto o destaque el centro */
  vineta(g, c, S) {
    const l = g.createRadialGradient(S.W * (c.en?.[0] ?? 0.5), S.H * (c.en?.[1] ?? 0.5), S.W * (c.desde ?? 0.35), S.W * (c.en?.[0] ?? 0.5), S.H * (c.en?.[1] ?? 0.5), S.W * (c.hasta ?? 0.75));
    l.addColorStop(0, tinta(c.color || '#0b0620', 0)); l.addColorStop(1, tinta(c.color || '#0b0620', c.alfa ?? 0.5));
    g.globalCompositeOperation = c.modo || 'source-over'; g.fillStyle = l; g.fillRect(0, 0, S.W, S.H);
  },
  tramo(g, c, S) {
    const [x0, y0, x1, y1] = c.eje, l = g.createLinearGradient(x0 * S.W, y0 * S.H, x1 * S.W, y1 * S.H);
    for (const [t, col, a] of c.colores) l.addColorStop(t, tinta(col, a));
    g.globalCompositeOperation = c.modo || 'source-over'; g.fillStyle = l; g.fillRect(0, 0, S.W, S.H);
  },
  /* cielo estrellado */
  estrellas(g, c, S) {
    const r = azar(c.semilla || 6), [x0, y0, w, h] = c.caja || [0, 0, 1, 0.6];
    for (let i = 0; i < (c.n || 150); i++) {
      const d = (0.8 + r() * r() * r() * 4.5) * S.u * (c.r || 1);
      g.fillStyle = tinta(c.colores ? c.colores[Math.floor(r() * c.colores.length)] : '#ffffff', 0.35 + r() * 0.65);
      g.beginPath(); g.arc((x0 + r() * w) * S.W, (y0 + r() * h) * S.H, d, 0, Math.PI * 2); g.fill();
    }
  },
  /* línea gorda (para partir la imagen en dos) */
  trazo(g, c, S) {
    g.lineJoin = 'miter'; g.lineCap = 'butt'; g.miterLimit = 6;
    for (const b of c.trazos) { g.beginPath(); c.puntos.forEach(([x, y]) => g.lineTo(x * S.W, y * S.H)); g.lineWidth = b.px * S.u; g.strokeStyle = b.color; g.stroke(); }
  },
  /* flecha gorda que apunta a la derecha (gírala con `giro`) */
  flecha(g, c, S) {
    const [x, y] = S.punto(c.en), a = c.largo * S.u, h = c.alto * S.u, m = h * 0.27, k = a * (c.cola ?? 0.45);
    const camino = () => { g.beginPath(); [[0, -m], [k, -m], [k, -h / 2], [a, 0], [k, h / 2], [k, m], [0, m]].forEach(([u, v]) => g.lineTo(u - a / 2, v)); g.closePath(); };
    g.translate(x, y); g.rotate((c.giro || 0) * Math.PI / 180); g.lineJoin = 'round';
    for (const b of c.bordes || []) { g.save(); if (b.y) g.translate(0, b.y * S.u); camino(); g.lineWidth = b.px * 2 * S.u; g.strokeStyle = b.color; g.stroke(); g.fillStyle = b.color; g.fill(); g.restore(); }
    const l = g.createLinearGradient(0, -h / 2, 0, h / 2); c.relleno.forEach((col, i) => l.addColorStop(i / (c.relleno.length - 1), col));
    camino(); g.fillStyle = l; g.fill();
  },
  libre(g, c, S) { c.pinta(g, S); },
};

/* Monta la imagen final. `f3d` = salida del motor ({ capas, proyecta, partes }) a tamaño W×H.
   `u` = píxeles reales por píxel de diseño (para que un borrador se vea igual que el final). */
export function monta(escena, f3d, W, H) {
  const c = hoja(W, H), g = c.getContext('2d'); g.imageSmoothingQuality = 'high';
  const S = {
    W, H, u: W / escena.talla[0],
    // un punto: fracción de la imagen [x, y] o del mundo { mundo:[x,y,z], dx, dy, parte }
    punto: (p) => { if (Array.isArray(p)) return [p[0] * W, p[1] * H]; const q = (p.parte ? f3d.partes[p.parte] : f3d.proyecta)(p.mundo); return [q[0] + (p.dx || 0) * W, q[1] + (p.dy || 0) * H]; },
  };
  const vistas = [];
  for (const capa of escena.capas) {
    g.save();
    if (capa.recorta) { g.beginPath(); capa.recorta.forEach(([x, y]) => g.lineTo(x * W, y * H)); g.clip(); }
    if (capa.tipo === '3d') {
      const datos = f3d.capas[capa.capa];
      if (datos) {
        const im = revela(datos, W, H, { ...escena.revelado, ...capa.revelado });
        if (capa.sombra) { g.save(); g.shadowColor = capa.sombra.color; g.shadowBlur = capa.sombra.r * S.u; g.shadowOffsetX = (capa.sombra.x || 0) * S.u; g.shadowOffsetY = (capa.sombra.y || 0) * S.u; g.drawImage(im, 0, 0); g.restore(); }
        for (const b of capa.contornos || []) {
          const s = silueta(im, b.color), n = Math.max(16, Math.round(b.px * S.u * 3));
          for (let i = 0; i < n; i++) { const a = (i / n) * Math.PI * 2; g.drawImage(s, Math.cos(a) * b.px * S.u, Math.sin(a) * b.px * S.u); }
          g.drawImage(s, 0, 0);
        }
        if (capa.desenfoque) g.filter = `blur(${capa.desenfoque * S.u}px)`;
        g.drawImage(im, 0, 0); g.filter = 'none';
        vistas.push(datos);
      }
    } else if (capa.tipo === 'resplandor') {
      if (vistas.length) { g.globalCompositeOperation = 'screen'; g.globalAlpha = capa.alfa ?? 1; g.drawImage(resplandor(vistas, W, H, capa.umbral ?? 1.05, capa.radios || [[10, 0.55], [34, 0.5], [90, 0.45]]), 0, 0, W, H); }
    } else PINTA[capa.tipo](g, capa, S);
    g.restore();
  }
  if (escena.final) {
    const f = hoja(W, H), h = f.getContext('2d'); h.filter = escena.final; h.drawImage(c, 0, 0); return f;
  }
  return c;
}
