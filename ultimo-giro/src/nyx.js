/* =====================================================================
   NYX — retrato animado, dibujado 100 % con Canvas 2D (sin imágenes).
   Trasplantado del proyecto anterior del autor: casco con orejas de gata,
   visor de pulso, cuernos de carnero, melena rosa y traje de circuitos.
   Expone window.NYXART = { mount, unmount, setState, talk }.
   ===================================================================== */
(function () {
  'use strict';
  const $ = (id) => document.getElementById(String(id).replace(/^#/, ''));
  const SET = { get reduce() { return !!(window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches); } };
  const SIDES = [-1, 1], SPARK_ANGLES = [0, 1.05, 2.1, 3.14, 4.2, 5.25];
  const ICE_FLAKES = [[-30, -28], [-16, -31], [8, -30], [26, -27]];
  const SHOULDER_X = [-44, -20, 20, 44], HAND_SPARKS = [[-3, -4], [1, -5], [4, -2]];
  const GLOVE_WIDTHS = [6.6, 4.2];
  // Cómo viste a Nyx cada clima: tinte, objeto, intemperie y color del aura.
  const NYX_WX = {
    despejado: { tint: 'rgba(255,214,150,.08)', prop: 'none', air: 'glint' },
    calor: { tint: 'rgba(255,150,60,.16)', prop: 'gafas', air: 'calor', aura: 'rgba(255,150,40,' },
    lluvia: { tint: 'rgba(60,120,190,.22)', prop: 'paraguas', air: 'lluvia', aura: 'rgba(70,140,220,' },
    niebla: { tint: 'rgba(150,170,200,.20)', prop: 'none', air: 'niebla', aura: 'rgba(150,175,215,' },
    nieve: { tint: 'rgba(150,210,255,.20)', prop: 'bufanda', air: 'nieve', aura: 'rgba(140,200,255,' },
    ventisca: { tint: 'rgba(120,180,255,.26)', prop: 'escafandra', air: 'ventisca', aura: 'rgba(120,180,255,' },
    tormenta: { tint: 'rgba(120,90,190,.24)', prop: 'pararrayos', air: 'tormenta', aura: 'rgba(160,120,255,' },
    viento: { tint: 'rgba(170,240,210,.18)', prop: 'melena', air: 'viento', aura: 'rgba(140,235,200,' },
    granizo: { tint: 'rgba(150,215,255,.22)', prop: 'hielo', air: 'granizo', aura: 'rgba(160,220,255,' },
    tornado: { tint: 'rgba(45,212,191,.18)', prop: 'melena', air: 'giro', aura: 'rgba(45,212,191,' },
    calma: { tint: 'rgba(200,215,235,.10)', prop: 'none', air: 'calma', aura: 'rgba(190,205,225,' },
    acida: { tint: 'rgba(150,220,60,.18)', prop: 'paraguas', air: 'acida', aura: 'rgba(163,230,53,' },
    aurora: { tint: 'rgba(120,230,255,.16)', prop: 'none', air: 'aurora', aura: 'rgba(103,232,249,' },
    marea: { tint: 'rgba(56,189,248,.18)', prop: 'none', air: 'marea', aura: 'rgba(56,189,248,' },
    eclipse: { tint: 'rgba(70,30,110,.30)', prop: 'corona', air: 'eclipse', aura: 'rgba(150,110,255,' },
    vendaval: { tint: 'rgba(30,190,205,.20)', prop: 'melena', air: 'vendaval', aura: 'rgba(34,211,238,' },
    asfalto: { tint: 'rgba(255,80,55,.17)', prop: 'gafas', air: 'brasas', aura: 'rgba(255,110,60,' },
    supercelula: { tint: 'rgba(110,110,240,.24)', prop: 'pararrayos', air: 'supercelula', aura: 'rgba(129,140,248,' },
    mareanegra: { tint: 'rgba(10,90,140,.30)', prop: 'mascarilla', air: 'mareaNegra', aura: 'rgba(14,165,233,' },
    ceniza: { tint: 'rgba(150,150,160,.26)', prop: 'mascarilla', air: 'ceniza', aura: 'rgba(170,170,185,' },
  };
  function nyxWxCfg(id) { return NYX_WX[id] || null; }
  // azar estable por índice: cada lienzo tiene su propia intemperie
  function wxRnd(i, seed) {
    const x = Math.sin(i * 127.1 + seed * 31.7) * 43758.5453;
    return x - Math.floor(x);
  }

  /* ---------------- intemperie en el lienzo (espacio de pantalla) ---------------- */
  function nyxWeatherAir(ctx, id, k, W, H, seed) {
    const R = (i) => wxRnd(i, seed);
    ctx.save();
    if (id === 'lluvia' || id === 'tormenta') {
      const col = id === 'tormenta' ? 'rgba(196,178,255,.6)' : 'rgba(150,205,255,.5)';
      ctx.strokeStyle = col; ctx.lineWidth = 1.5;
      for (let i = 0; i < 30; i++) {
        const sp = 280 + R(i) * 220;
        const x = R(i + 40) * (W + 60) - 30 + Math.sin(k * 0.7 + i) * 4;
        const y = ((k * sp + R(i + 80) * (H + 80)) % (H + 60)) - 30;
        const len = 8 + R(i + 120) * 12;
        ctx.beginPath(); ctx.moveTo(x, y); ctx.lineTo(x - 5, y + len); ctx.stroke();
      }
      if (id === 'tormenta') {
        // rayo: aparece a golpes, no siempre
        const beat = Math.sin(k * 2.1) * Math.sin(k * 0.73);
        if (beat > 0.72) {
          const bx = W * (0.1 + 0.08 * R(3)), by = 2;
          ctx.strokeStyle = 'rgba(255,252,220,.98)'; ctx.lineWidth = 3.2;
          ctx.shadowColor = 'rgba(255,240,150,.95)'; ctx.shadowBlur = 18;
          ctx.beginPath(); ctx.moveTo(bx, by);
          ctx.lineTo(bx + 22, by + 34); ctx.lineTo(bx + 6, by + 40);
          ctx.lineTo(bx + 30, by + 82); ctx.lineTo(bx + 12, by + 86); ctx.lineTo(bx + 40, by + 132);
          ctx.stroke();
          if (R(9) > 0.55) {
            const bx2 = W * 0.84;
            ctx.beginPath(); ctx.moveTo(bx2, by);
            ctx.lineTo(bx2 - 16, by + 30); ctx.lineTo(bx2 - 2, by + 36); ctx.lineTo(bx2 - 22, by + 74);
            ctx.stroke();
          }
          ctx.shadowBlur = 0;
          ctx.fillStyle = 'rgba(210,200,255,.06)'; ctx.fillRect(0, 0, W, H);
        }
      }
    } else if (id === 'nieve' || id === 'ventisca') {
      const fast = id === 'ventisca';
      const n = fast ? 46 : 30;
      for (let i = 0; i < n; i++) {
        const sp = fast ? 300 + R(i) * 240 : 40 + R(i) * 55;
        const dr = fast ? 120 + R(i + 10) * 90 : 18 + R(i + 10) * 26;
        const x = ((R(i + 20) * (W + 80) + k * dr + Math.sin(k * 1.4 + i) * (fast ? 6 : 12)) % (W + 80)) - 40;
        const y = ((k * sp + R(i + 60) * (H + 60)) % (H + 60)) - 30;
        const rr = fast ? 1 + R(i + 90) * 1.5 : 1.4 + R(i + 90) * 1.8;
        ctx.fillStyle = 'rgba(235,248,255,' + (fast ? 0.55 : 0.72) + ')';
        ctx.beginPath(); ctx.arc(x, y, rr, 0, 6.283); ctx.fill();
      }
      if (fast) {                                   // rachas horizontales
        ctx.strokeStyle = 'rgba(220,240,255,.28)'; ctx.lineWidth = 1.2;
        for (let i = 0; i < 8; i++) {
          const y = R(i + 7) * H;
          const x = (W - ((k * 420 + R(i) * W * 2) % (W + 120))) + 60;
          ctx.beginPath(); ctx.moveTo(x, y); ctx.lineTo(x + 46, y + 4); ctx.stroke();
        }
      }
    } else if (id === 'granizo') {
      for (let i = 0; i < 16; i++) {
        const sp = 420 + R(i) * 260;
        const x = ((R(i + 30) * (W + 40) + Math.sin(k * 2 + i) * 3) % (W + 40)) - 20;
        const y = ((k * sp + R(i + 70) * (H + 60)) % (H + 60)) - 24;
        ctx.fillStyle = 'rgba(226,244,255,.85)';
        ctx.beginPath(); ctx.arc(x, y, 2 + R(i + 5) * 1.6, 0, 6.283); ctx.fill();
        ctx.strokeStyle = 'rgba(160,215,255,.5)'; ctx.lineWidth = 1;
        ctx.beginPath(); ctx.moveTo(x, y - 3); ctx.lineTo(x, y - 10); ctx.stroke();
      }
    } else if (id === 'niebla') {
      for (let i = 0; i < 5; i++) {
        const y = H * (0.22 + i * 0.16) + Math.sin(k * 0.5 + i) * 5;
        const x = ((k * (14 + i * 6) + R(i) * W) % (W + 160)) - 80;
        const g = ctx.createLinearGradient(x - 70, y, x + 70, y);
        g.addColorStop(0, 'rgba(200,215,235,0)');
        g.addColorStop(0.5, 'rgba(200,215,235,.22)');
        g.addColorStop(1, 'rgba(200,215,235,0)');
        ctx.fillStyle = g;
        ctx.beginPath(); ctx.ellipse(x, y, 95, 15 + i * 2, 0, 0, 6.283); ctx.fill();
      }
    } else if (id === 'calor') {
      ctx.strokeStyle = 'rgba(255,170,80,.32)'; ctx.lineWidth = 1.6;
      for (let i = 0; i < 7; i++) {                 // ondulación de calor
        const x0 = R(i + 11) * W;
        ctx.beginPath();
        for (let y = H; y > H * 0.1; y -= 6) {
          const xx = x0 + Math.sin(y * 0.06 + k * 2.4 + i) * 6;
          if (y === H) ctx.moveTo(xx, y); else ctx.lineTo(xx, y);
        }
        ctx.stroke();
      }
      const sx = W * 0.84, sy = H * 0.16;           // sol duro
      ctx.globalCompositeOperation = 'lighter';
      const sg = ctx.createRadialGradient(sx, sy, 2, sx, sy, 50);
      sg.addColorStop(0, 'rgba(255,246,205,.95)');
      sg.addColorStop(0.35, 'rgba(255,196,80,.42)');
      sg.addColorStop(1, 'rgba(255,150,40,0)');
      ctx.fillStyle = sg; ctx.beginPath(); ctx.arc(sx, sy, 50, 0, 6.283); ctx.fill();
      ctx.globalCompositeOperation = 'source-over';
    } else if (id === 'viento') {
      ctx.strokeStyle = 'rgba(190,240,220,.34)'; ctx.lineWidth = 1.6;
      for (let i = 0; i < 11; i++) {
        const y = R(i + 3) * H;
        const x = (W - ((k * (360 + R(i) * 320) + R(i + 9) * W * 2) % (W + 160))) + 40;
        const len = 26 + R(i + 33) * 54;
        ctx.beginPath(); ctx.moveTo(x, y);
        ctx.quadraticCurveTo(x + len * 0.5, y - 4, x + len, y);
        ctx.stroke();
      }
    } else if (id === 'giro') {
      // tornado: escombros girando en espiral
      for (let i = 0; i < 26; i++) {
        const ph = k * (1.1 + R(i) * 0.8) + R(i + 4) * 6.283;
        const rr = (0.1 + R(i + 12) * 0.55) * Math.min(W, H) * 1.4;
        const y = H * 0.5 + Math.sin(ph * 0.7 + i) * rr * 0.55;
        const x = W / 2 + Math.cos(ph) * rr;
        const sz = 1.4 + R(i + 30) * 2.6;
        ctx.save();
        ctx.translate(x, y); ctx.rotate(ph);
        ctx.fillStyle = 'rgba(160,255,235,' + (0.18 + R(i + 7) * 0.35) + ')';
        ctx.fillRect(-sz, -sz * 0.35, sz * 2, sz * 0.7);
        ctx.restore();
      }
    } else if (id === 'calma') {
      for (let i = 0; i < 14; i++) {                 // motas casi quietas
        const x = R(i + 2) * W + Math.sin(k * 0.35 + i) * 3;
        const y = R(i + 22) * H + Math.cos(k * 0.3 + i) * 2;
        ctx.fillStyle = 'rgba(225,235,250,' + (0.1 + R(i + 40) * 0.22) + ')';
        ctx.beginPath(); ctx.arc(x, y, 1 + R(i + 9) * 1.3, 0, 6.283); ctx.fill();
      }
    } else if (id === 'acida') {
      ctx.strokeStyle = 'rgba(170,240,80,.45)'; ctx.lineWidth = 1.6;
      for (let i = 0; i < 24; i++) {                 // gotas corrosivas
        const sp = 240 + R(i) * 200;
        const x = R(i + 18) * (W + 40) - 20;
        const y = ((k * sp + R(i + 66) * (H + 60)) % (H + 60)) - 30;
        ctx.beginPath(); ctx.moveTo(x, y); ctx.lineTo(x - 2, y + 12 + R(i) * 8); ctx.stroke();
      }
      const vgA = ctx.createLinearGradient(0, H, 0, H * 0.4);
      vgA.addColorStop(0, 'rgba(140,220,60,.16)');
      vgA.addColorStop(1, 'rgba(120,200,50,0)');
      ctx.fillStyle = vgA; ctx.fillRect(0, 0, W, H);
    } else if (id === 'aurora') {
      for (let b = 0; b < 4; b++) {                  // cintas de luz
        const yy = H * (0.12 + b * 0.09);
        const g = ctx.createLinearGradient(0, yy, W, yy + 26);
        g.addColorStop(0, 'rgba(103,232,249,0)');
        g.addColorStop(0.35, 'rgba(103,232,249,' + (0.1 + 0.06 * b) + ')');
        g.addColorStop(0.6, 'rgba(180,120,255,' + (0.1 + 0.05 * b) + ')');
        g.addColorStop(1, 'rgba(120,255,210,0)');
        ctx.fillStyle = g;
        ctx.beginPath();
        ctx.moveTo(0, yy);
        for (let x = 0; x <= W; x += 12) {
          ctx.lineTo(x, yy + Math.sin(x * 0.03 + k * (0.7 + b * 0.2) + b) * (10 + b * 4));
        }
        ctx.lineTo(W, yy + 30); ctx.lineTo(0, yy + 30); ctx.closePath();
        ctx.fill();
      }
    } else if (id === 'marea' || id === 'mareaNegra') {
      const dark = id === 'mareaNegra';
      const lvl = H * (0.78 + 0.03 * Math.sin(k * 0.8));
      const col = dark ? '10,60,95' : '56,189,248';
      const g2 = ctx.createLinearGradient(0, lvl, 0, H);
      g2.addColorStop(0, 'rgba(' + col + ',' + (dark ? 0.5 : 0.35) + ')');
      g2.addColorStop(1, 'rgba(' + col + ',' + (dark ? 0.85 : 0.6) + ')');
      ctx.fillStyle = g2;
      ctx.beginPath(); ctx.moveTo(0, H);
      for (let x = 0; x <= W; x += 8) {
        ctx.lineTo(x, lvl + Math.sin(x * 0.05 + k * 2.2) * 4 + Math.sin(x * 0.013 + k) * 3);
      }
      ctx.lineTo(W, H); ctx.closePath(); ctx.fill();
      ctx.strokeStyle = dark ? 'rgba(120,210,255,.55)' : 'rgba(190,240,255,.75)';
      ctx.lineWidth = 1.6;
      ctx.beginPath();
      for (let x = 0; x <= W; x += 8) {
        const y = lvl + Math.sin(x * 0.05 + k * 2.2) * 4;
        if (x === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
      }
      ctx.stroke();
      if (dark) {                                   // brillo de crudo
        for (let i = 0; i < 6; i++) {
          const x = ((k * 30 + R(i) * W) % (W + 60)) - 30, y = lvl + 12 + R(i + 5) * (H - lvl - 12);
          ctx.fillStyle = 'rgba(140,220,255,' + (0.12 + R(i) * 0.2) + ')';
          ctx.beginPath(); ctx.ellipse(x, y, 10 + R(i + 3) * 14, 2.4, 0, 0, 6.283); ctx.fill();
        }
      }
    } else if (id === 'supercelula') {
      // dos frentes de lluvia cruzados + rayos dobles
      ctx.strokeStyle = 'rgba(200,190,255,.42)'; ctx.lineWidth = 1.6;
      for (let i = 0; i < 26; i++) {
        const sp = 300 + R(i) * 240;
        const x = R(i + 40) * (W + 60) - 30;
        const y = ((k * sp + R(i + 80) * (H + 80)) % (H + 60)) - 30;
        const dx = i % 2 ? 6 : -6;
        ctx.beginPath(); ctx.moveTo(x, y); ctx.lineTo(x + dx, y + 14); ctx.stroke();
      }
      const beat = Math.sin(k * 2.4) * Math.sin(k * 0.9);
      if (beat > 0.2) {
        ctx.strokeStyle = 'rgba(235,230,255,.95)'; ctx.lineWidth = 2.6;
        ctx.shadowColor = 'rgba(190,180,255,.95)'; ctx.shadowBlur = 16;
        for (const bx of [W * 0.2, W * 0.78]) {
          ctx.beginPath(); ctx.moveTo(bx, 0);
          ctx.lineTo(bx + 14, H * 0.16); ctx.lineTo(bx + 2, H * 0.2);
          ctx.lineTo(bx + 20, H * 0.3); ctx.lineTo(bx + 8, H * 0.34);
          ctx.stroke();
        }
        ctx.shadowBlur = 0;
        ctx.fillStyle = 'rgba(200,195,255,.07)'; ctx.fillRect(0, 0, W, H);
      }
    } else if (id === 'eclipse') {
      // corona de eclipse: anillo oscuro con borde de luz y chispas
      const ex = W * 0.8, ey = H * 0.2, er = Math.min(W, H) * 0.12;
      const cg2 = ctx.createRadialGradient(ex, ey, er * 0.6, ex, ey, er * 1.9);
      cg2.addColorStop(0, 'rgba(150,110,255,0)');
      cg2.addColorStop(0.45, 'rgba(190,150,255,.35)');
      cg2.addColorStop(1, 'rgba(120,60,220,0)');
      ctx.fillStyle = cg2; ctx.beginPath(); ctx.arc(ex, ey, er * 1.9, 0, 6.283); ctx.fill();
      ctx.fillStyle = 'rgba(6,4,12,.92)';
      ctx.beginPath(); ctx.arc(ex, ey, er, 0, 6.283); ctx.fill();
      ctx.strokeStyle = 'rgba(235,215,255,' + (0.5 + 0.35 * Math.sin(k * 1.4)) + ')';
      ctx.lineWidth = 2.2;
      ctx.beginPath(); ctx.arc(ex, ey, er, 0, 6.283); ctx.stroke();
      for (let i = 0; i < 9; i++) {                 // chispas de la corona
        const a2 = R(i) * 6.283 + k * 0.25;
        const rr = er * (1.05 + R(i + 30) * 0.5);
        ctx.fillStyle = 'rgba(220,200,255,' + (0.25 + 0.5 * Math.abs(Math.sin(k * 2 + i))) + ')';
        ctx.fillRect(ex + Math.cos(a2) * rr, ey + Math.sin(a2) * rr, 2, 2);
      }
      // oscuridad en los bordes
      const dg = ctx.createLinearGradient(0, 0, 0, H);
      dg.addColorStop(0, 'rgba(4,2,10,.55)');
      dg.addColorStop(1, 'rgba(4,2,10,.12)');
      ctx.fillStyle = dg; ctx.fillRect(0, 0, W, H);
    } else if (id === 'vendaval') {
      ctx.strokeStyle = 'rgba(190,250,255,.3)'; ctx.lineWidth = 1.6;
      for (let i = 0; i < 16; i++) {
        const y = R(i + 5) * H;
        const x = (W - ((k * (900 + R(i) * 700) + R(i + 21) * W * 2) % (W + 220))) + 60;
        const len = 40 + R(i + 44) * 90;
        ctx.beginPath(); ctx.moveTo(x, y);
        ctx.quadraticCurveTo(x + len * 0.5, y - 9, x + len, y - 2);
        ctx.stroke();
      }
      for (let i = 0; i < 7; i++) {                 // escombros girando
        const a2 = k * (1.6 + R(i) * 1.4) + i;
        const rr = (0.16 + R(i + 60) * 0.42) * Math.min(W, H) * 1.5;
        const x = W / 2 + Math.cos(a2) * rr, y = H * 0.55 + Math.sin(a2) * rr * 0.42;
        ctx.save();
        ctx.translate(x, y); ctx.rotate(a2 * 1.7);
        ctx.fillStyle = 'rgba(215,250,255,.55)';
        ctx.fillRect(-4, -1.6, 8, 3.2);
        ctx.restore();
      }
    } else if (id === 'brasas') {
      ctx.globalCompositeOperation = 'lighter';
      for (let i = 0; i < 22; i++) {
        const sp = 60 + R(i) * 110;
        const x = R(i + 12) * W + Math.sin(k * 1.6 + i) * 8;
        const y = H - ((k * sp + R(i + 55) * H) % (H + 40));
        const a2 = 0.25 + 0.55 * Math.abs(Math.sin(k * 3 + i * 1.7));
        ctx.fillStyle = 'rgba(255,' + (110 + Math.round(90 * R(i))) + ',40,' + a2 + ')';
        ctx.beginPath(); ctx.arc(x, y, 1.2 + R(i + 90) * 1.8, 0, 6.283); ctx.fill();
      }
      ctx.globalCompositeOperation = 'source-over';
      const fgl = ctx.createLinearGradient(0, H, 0, H * 0.35);
      fgl.addColorStop(0, 'rgba(255,90,30,.28)');
      fgl.addColorStop(1, 'rgba(255,60,20,0)');
      ctx.fillStyle = fgl; ctx.fillRect(0, 0, W, H);
    } else if (id === 'ceniza') {
      for (let i = 0; i < 34; i++) {
        const sp = 22 + R(i) * 40;
        const x = ((R(i + 14) * (W + 60) + Math.sin(k * 0.9 + i) * 14) % (W + 60)) - 30;
        const y = ((k * sp + R(i + 48) * (H + 40)) % (H + 40)) - 20;
        ctx.fillStyle = 'rgba(190,190,198,' + (0.25 + R(i + 7) * 0.45) + ')';
        ctx.beginPath(); ctx.arc(x, y, 0.9 + R(i + 33) * 1.6, 0, 6.283); ctx.fill();
      }
      const vg3 = ctx.createLinearGradient(0, 0, 0, H);
      vg3.addColorStop(0, 'rgba(120,120,126,.22)');
      vg3.addColorStop(1, 'rgba(80,78,84,.06)');
      ctx.fillStyle = vg3; ctx.fillRect(0, 0, W, H);
    } else {                                        // despejado: destellos
      for (let i = 0; i < 4; i++) {
        const x = W * (0.16 + 0.22 * i) + Math.sin(k * 0.9 + i) * 6;
        const y = H * (0.2 + 0.13 * ((i * 3) % 4)) + Math.cos(k * 0.7 + i) * 5;
        const a = 0.25 + 0.35 * Math.abs(Math.sin(k * 1.6 + i * 2));
        ctx.strokeStyle = 'rgba(255,240,200,' + a + ')'; ctx.lineWidth = 1.4;
        ctx.beginPath(); ctx.moveTo(x - 4, y); ctx.lineTo(x + 4, y);
        ctx.moveTo(x, y - 4); ctx.lineTo(x, y + 4); ctx.stroke();
      }
    }
    ctx.restore();
  }

  /* ---------------- objetos del modelo (espacio de la figura) ---------------- */
  function nyxWeatherProp(ctx, id, k, dead) {
    const INK = '#1c0f26';
    const sway = Math.sin(k * 1.7) * 2;
    if (id === 'calor') {                                    // gafas de sol
      ctx.save();
      for (const sd of SIDES) {
        ctx.beginPath(); ctx.ellipse(sd * 14, -12, 12.4, 8.8, sd * 0.1, 0, 6.283);
        const lg = ctx.createLinearGradient(sd * 14 - 8, -20, sd * 14 + 8, -4);
        lg.addColorStop(0, dead ? 'rgba(90,80,90,.7)' : 'rgba(150,225,255,.55)');
        lg.addColorStop(0.45, dead ? 'rgba(40,32,40,.9)' : 'rgba(26,14,34,.96)');
        lg.addColorStop(1, dead ? 'rgba(60,50,60,.8)' : 'rgba(10,6,16,.98)');
        ctx.fillStyle = lg; ctx.fill();
        ctx.strokeStyle = INK; ctx.lineWidth = 3.4; ctx.stroke();
        ctx.strokeStyle = dead ? 'rgba(190,180,190,.5)' : 'rgba(255,186,92,.95)';
        ctx.lineWidth = 2.2;
        ctx.beginPath(); ctx.ellipse(sd * 14, -12, 12.4, 8.8, sd * 0.1, 0, 6.283); ctx.stroke();
        ctx.strokeStyle = 'rgba(255,255,255,.85)'; ctx.lineWidth = 2.6; ctx.lineCap = 'round';
        ctx.beginPath(); ctx.moveTo(sd * 14 - 5.5, -16); ctx.lineTo(sd * 14 + 1.5, -8.5); ctx.stroke();
      }
      ctx.strokeStyle = INK; ctx.lineWidth = 3.4;
      ctx.beginPath(); ctx.moveTo(-2.5, -13); ctx.lineTo(2.5, -13); ctx.stroke();
      ctx.beginPath(); ctx.moveTo(-26, -15); ctx.lineTo(-33, -20); ctx.moveTo(26, -15); ctx.lineTo(33, -20); ctx.stroke();
      ctx.restore();
    } else if (id === 'lluvia') {                             // paraguas
      ctx.save();
      const hx = 38, hy = -46 + sway * 0.35, rad = 43;
      ctx.rotate(-0.12);
      ctx.strokeStyle = '#000'; ctx.lineWidth = 5;
      ctx.beginPath(); ctx.moveTo(52, 46); ctx.lineTo(hx, hy - 4); ctx.stroke();
      ctx.strokeStyle = '#93a9c6'; ctx.lineWidth = 2.2;
      ctx.beginPath(); ctx.moveTo(52, 46); ctx.lineTo(hx, hy - 4); ctx.stroke();
      ctx.beginPath();                                     // copa con festón
      ctx.moveTo(hx - rad, hy);
      ctx.quadraticCurveTo(hx - rad * 0.72, hy - 40, hx, hy - 42);
      ctx.quadraticCurveTo(hx + rad * 0.72, hy - 40, hx + rad, hy);
      for (let i = 3; i >= 0; i--) {
        const x1 = hx - rad + i * (rad / 2), x2 = x1 + rad / 2;
        ctx.quadraticCurveTo((x1 + x2) / 2, hy + 12, x1, hy);
      }
      ctx.closePath();
      const ug = ctx.createLinearGradient(0, hy - 44, 0, hy + 10);
      ug.addColorStop(0, dead ? '#443c4a' : '#3a2450');
      ug.addColorStop(1, dead ? '#171419' : '#0d0816');
      ctx.fillStyle = ug; ctx.fill();
      ctx.strokeStyle = '#000'; ctx.lineWidth = 3.4; ctx.stroke();
      ctx.strokeStyle = dead ? 'rgba(170,150,170,.45)' : 'rgba(255,120,190,.85)';
      ctx.lineWidth = 2;
      for (let i = 1; i < 4; i++) {                        // varillas
        const x = hx - rad + i * (rad / 2);
        ctx.beginPath(); ctx.moveTo(hx, hy - 42);
        ctx.quadraticCurveTo((hx + x) / 2, hy - 24, x, hy); ctx.stroke();
      }
      ctx.strokeStyle = dead ? 'rgba(200,220,235,.35)' : 'rgba(190,225,255,.75)';
      ctx.lineWidth = 1.6;
      ctx.beginPath(); ctx.moveTo(hx - rad, hy); ctx.quadraticCurveTo(hx, hy - 46, hx + rad, hy); ctx.stroke();
      ctx.fillStyle = 'rgba(200,230,255,.75)';             // gotas resbalando
      for (let i = 0; i < 3; i++) {
        const t = ((k * 0.6 + i * 0.33) % 1);
        ctx.beginPath(); ctx.arc(hx - rad + 18 + i * 14, hy + 2 + t * 26, 1.6, 0, 6.283); ctx.fill();
      }
      ctx.restore();
    } else if (id === 'nieve') {                             // bufanda + nieve en las orejas
      ctx.save();
      ctx.beginPath();
      ctx.moveTo(-30, 25); ctx.quadraticCurveTo(0, 38, 30, 25);
      ctx.lineTo(29, 40); ctx.quadraticCurveTo(0, 52, -29, 40); ctx.closePath();
      const bg = ctx.createLinearGradient(0, 24, 0, 52);
      bg.addColorStop(0, dead ? '#7b7180' : '#ff9ec6');
      bg.addColorStop(1, dead ? '#463c4a' : '#b4124f');
      ctx.fillStyle = bg; ctx.fill(); ctx.strokeStyle = INK; ctx.lineWidth = 3; ctx.stroke();
      ctx.beginPath();                                       // cola al viento
      ctx.moveTo(-24, 38);
      ctx.bezierCurveTo(-38 + sway, 56, -34 + sway, 74, -20 + sway * 0.6, 86);
      ctx.lineTo(-8, 80);
      ctx.bezierCurveTo(-18, 68, -16, 54, -10, 40);
      ctx.closePath();
      ctx.fillStyle = bg; ctx.fill(); ctx.strokeStyle = INK; ctx.lineWidth = 2.8; ctx.stroke();
      ctx.strokeStyle = dead ? 'rgba(200,190,200,.45)' : 'rgba(255,255,255,.7)';
      ctx.lineWidth = 2.2;
      for (let i = 0; i < 3; i++) {                          // rayas de la bufanda
        const y = 29 + i * 5.5;
        ctx.beginPath(); ctx.moveTo(-22, y); ctx.quadraticCurveTo(0, y + 6, 22, y); ctx.stroke();
      }
      ctx.fillStyle = 'rgba(242,250,255,.95)';               // nieve posada
      ctx.beginPath(); ctx.ellipse(-17, -66, 7, 4, -0.2, 0, 6.283); ctx.fill();
      ctx.beginPath(); ctx.ellipse(17, -66, 7, 4, 0.2, 0, 6.283); ctx.fill();
      ctx.beginPath(); ctx.ellipse(-24, -48, 4.5, 2.6, -0.4, 0, 6.283); ctx.fill();
      ctx.restore();
    } else if (id === 'ventisca') {                          // escafandra de ventisca
      ctx.save();
      ctx.beginPath();
      if (ctx.roundRect) ctx.roundRect(-36, -30, 72, 32, 13); else ctx.rect(-36, -30, 72, 32);
      ctx.fillStyle = dead ? '#20242c' : '#0d1220'; ctx.fill();
      ctx.strokeStyle = '#000'; ctx.lineWidth = 3; ctx.stroke();
      for (const sd of SIDES) {
        ctx.beginPath(); ctx.arc(sd * 14, -14, 9.8, 0, 6.283);
        const lg = ctx.createRadialGradient(sd * 14 - 3, -18, 1, sd * 14, -14, 10);
        lg.addColorStop(0, dead ? 'rgba(150,170,190,.5)' : 'rgba(205,240,255,.9)');
        lg.addColorStop(1, dead ? 'rgba(60,70,85,.7)' : 'rgba(50,110,205,.9)');
        ctx.fillStyle = lg; ctx.fill();
        ctx.strokeStyle = '#000'; ctx.lineWidth = 2.6; ctx.stroke();
        ctx.strokeStyle = 'rgba(255,255,255,.6)'; ctx.lineWidth = 1.8;
        ctx.beginPath(); ctx.moveTo(sd * 14 - 5, -19); ctx.lineTo(sd * 14 + 3, -11); ctx.stroke();
      }
      ctx.strokeStyle = dead ? 'rgba(160,150,170,.5)' : 'rgba(140,200,255,.8)';
      ctx.lineWidth = 3;                                     // correa
      ctx.beginPath(); ctx.moveTo(-36, -16); ctx.lineTo(-44, -22); ctx.moveTo(36, -16); ctx.lineTo(44, -22); ctx.stroke();
      ctx.fillStyle = 'rgba(240,250,255,.9)';               // escarcha
      for (const p of ICE_FLAKES) {
        ctx.beginPath(); ctx.arc(p[0], p[1], 2.6, 0, 6.283); ctx.fill();
      }
      ctx.restore();
    } else if (id === 'tormenta') {                          // pararrayos en el casco
      ctx.save();
      ctx.strokeStyle = '#000'; ctx.lineWidth = 4;
      ctx.beginPath(); ctx.moveTo(0, -48); ctx.lineTo(0, -76); ctx.stroke();
      ctx.strokeStyle = dead ? 'rgba(190,180,200,.65)' : '#e0d2ff'; ctx.lineWidth = 2;
      ctx.beginPath(); ctx.moveTo(0, -48); ctx.lineTo(0, -76); ctx.stroke();
      ctx.beginPath(); ctx.moveTo(-9, -68); ctx.lineTo(9, -68); ctx.stroke();
      const glow = 0.5 + 0.5 * Math.sin(k * 6.2);
      const gg = ctx.createRadialGradient(0, -80, 1, 0, -80, 12);
      gg.addColorStop(0, dead ? 'rgba(210,200,220,.5)' : 'rgba(255,245,170,' + (0.6 + glow * 0.4) + ')');
      gg.addColorStop(1, 'rgba(255,220,120,0)');
      ctx.fillStyle = gg; ctx.beginPath(); ctx.arc(0, -80, 12, 0, 6.283); ctx.fill();
      ctx.fillStyle = dead ? 'rgba(215,205,220,.8)' : 'rgba(255,250,190,.95)';
      ctx.beginPath(); ctx.arc(0, -80, 3.6, 0, 6.283); ctx.fill();
      ctx.strokeStyle = dead ? 'rgba(210,200,220,.55)' : 'rgba(255,240,150,.9)';
      ctx.lineWidth = 1.8;
      ctx.beginPath(); ctx.moveTo(-11, -86); ctx.lineTo(-4, -80); ctx.lineTo(-10, -74); ctx.stroke();
      ctx.beginPath(); ctx.moveTo(11, -86); ctx.lineTo(4, -80); ctx.lineTo(10, -74); ctx.stroke();
      ctx.restore();
    } else if (id === 'eclipse') {                           // corona de eclipse
      ctx.save();
      ctx.translate(0, -46);
      const gl = 0.55 + 0.45 * Math.sin(k * 1.6);
      const rg = ctx.createLinearGradient(0, -34, 0, 12);
      rg.addColorStop(0, dead ? 'rgba(180,170,200,.5)' : 'rgba(245,235,255,' + (0.75 + gl * 0.25) + ')');
      rg.addColorStop(1, 'rgba(150,110,255,0)');
      ctx.strokeStyle = rg; ctx.lineWidth = 5;
      ctx.beginPath(); ctx.arc(0, 0, 34, Math.PI * 0.08, Math.PI * 0.92, true); ctx.stroke();
      ctx.strokeStyle = 'rgba(255,255,255,' + (0.35 + gl * 0.4) + ')'; ctx.lineWidth = 1.6;
      ctx.beginPath(); ctx.arc(0, 0, 40, Math.PI * 0.1, Math.PI * 0.9, true); ctx.stroke();
      ctx.fillStyle = 'rgba(250,245,255,.95)';
      for (let i = -2; i <= 2; i++) {                        // puntas de la corona
        const a2 = Math.PI * (0.5 + i * 0.17);
        const x = Math.cos(a2) * 34, y = -Math.sin(a2) * 34;
        ctx.beginPath(); ctx.arc(x, y, 2.6, 0, 6.283); ctx.fill();
      }
      ctx.restore();
    } else if (id === 'ceniza') {                            // mascarilla de filtro
      ctx.save();
      ctx.beginPath();
      if (ctx.roundRect) ctx.roundRect(-19, 6, 38, 20, 9); else ctx.rect(-19, 6, 38, 20);
      const mg = ctx.createLinearGradient(0, 6, 0, 26);
      mg.addColorStop(0, dead ? '#4a464e' : '#27242c');
      mg.addColorStop(1, dead ? '#2a262c' : '#121016');
      ctx.fillStyle = mg; ctx.fill();
      ctx.strokeStyle = INK; ctx.lineWidth = 2.8; ctx.stroke();
      for (const sd of SIDES) {                            // cartuchos
        ctx.beginPath(); ctx.arc(sd * 13, 16, 5.2, 0, 6.283);
        ctx.fillStyle = dead ? '#3a3640' : '#1b1820'; ctx.fill();
        ctx.strokeStyle = '#000'; ctx.lineWidth = 2; ctx.stroke();
        ctx.strokeStyle = dead ? 'rgba(180,175,190,.4)' : 'rgba(200,205,215,.55)';
        ctx.lineWidth = 1.2;
        for (let r0 = 1; r0 <= 3; r0++) { ctx.beginPath(); ctx.arc(sd * 13, 16, r0 * 1.6, 0, 6.283); ctx.stroke(); }
      }
      ctx.strokeStyle = 'rgba(190,195,205,.5)'; ctx.lineWidth = 1.6;
      for (let i = 0; i < 5; i++) {                          // rejilla
        ctx.beginPath(); ctx.moveTo(-14 + i * 7, 8); ctx.lineTo(-14 + i * 7, 24); ctx.stroke();
      }
      ctx.restore();
    } else if (id === 'viento') {                            // melena al viento
      ctx.save();
      ctx.lineCap = 'round';
      for (let i = 0; i < 4; i++) {
        const y0 = -40 + i * 11 + (i % 2 ? 3 : 0);
        const bend = Math.sin(k * 3.2 + i * 1.3) * 4 + (i % 2 ? 5 : -3);
        const xx = 62 + i * 7;
        const path = () => {
          ctx.beginPath(); ctx.moveTo(34, y0);
          ctx.bezierCurveTo(50, y0 - 9 + bend, xx - 4, y0 - 7 + bend, xx + 12, y0 + 2 + bend);
        };
        ctx.strokeStyle = '#000'; ctx.lineWidth = 6.4 - i * 0.5; path(); ctx.stroke();
        ctx.strokeStyle = dead ? 'rgba(186,172,188,.65)' : (i % 2 ? '#ffc4e2' : '#f79ecb');
        ctx.lineWidth = 3.9 - i * 0.35; path(); ctx.stroke();
      }
      ctx.strokeStyle = dead ? 'rgba(150,135,155,.35)' : 'rgba(217,103,174,.7)';
      ctx.lineWidth = 1.6;
      for (let i = 0; i < 3; i++) {
        const y0 = -30 + i * 14;
        ctx.beginPath(); ctx.moveTo(30, y0);
        ctx.quadraticCurveTo(48, y0 + Math.sin(k * 3.6 + i) * 6, 66, y0 + 12);
        ctx.stroke();
      }
      ctx.restore();
    } else if (id === 'granizo') {                           // costra de hielo + impactos
      ctx.save();
      ctx.beginPath();                                       // costra sobre el casco
      ctx.moveTo(-33, -40);
      for (let i = 0; i <= 6; i++) {
        const x = -33 + i * 11;
        ctx.lineTo(x, -40 - (i % 2 ? 9 : 4));
      }
      ctx.lineTo(33, -40); ctx.lineTo(30, -32); ctx.lineTo(-30, -32);
      ctx.closePath();
      const ig = ctx.createLinearGradient(0, -52, 0, -30);
      ig.addColorStop(0, 'rgba(255,255,255,.98)');
      ig.addColorStop(1, 'rgba(176,226,255,.9)');
      ctx.fillStyle = ig; ctx.fill();
      ctx.strokeStyle = 'rgba(70,150,215,.95)'; ctx.lineWidth = 2; ctx.stroke();
      ctx.fillStyle = 'rgba(214,244,255,.95)';               // carámbanos
      for (let i = 0; i < 5; i++) {
        const x = -26 + i * 13, ln = 8 + (i % 3) * 5;
        ctx.beginPath(); ctx.moveTo(x - 3, -32); ctx.lineTo(x, -32 + ln); ctx.lineTo(x + 3, -32);
        ctx.closePath(); ctx.fill();
      }
      for (let i = 0; i < 3; i++) {                          // piedras rebotando
        const ph = (k * 3.1 + i * 1.7) % 2.4;
        if (ph > 1.1) continue;
        const x = -40 + i * 36, y = -86 + ph * 28;
        ctx.fillStyle = 'rgba(240,252,255,.95)';
        ctx.beginPath(); ctx.arc(x, y, 2.8, 0, 6.283); ctx.fill();
        if (ph > 0.75) {
          ctx.strokeStyle = 'rgba(255,255,255,' + (1.1 - ph) + ')'; ctx.lineWidth = 1.5;
          for (const a of SPARK_ANGLES) {
            ctx.beginPath(); ctx.moveTo(x + Math.cos(a) * 4, y + Math.sin(a) * 4);
            ctx.lineTo(x + Math.cos(a) * 9, y + Math.sin(a) * 9); ctx.stroke();
          }
        }
      }
      ctx.restore();
    }
  }

  // Nyx narra el cambio de música: ella es la que lleva el reloj
  const NYX = { list: [], raf: 0, seed: Math.random() * 100, talkUntil: 0, sayExpr: null,
    tilt: 0, blinkAt: 0, blinkUntil: 0, lookX: 0, lookY: 0,
    pending: null, pendingAt: 0 };
  // ---------- expresiones ----------
  const NYX_EXPR = {
    neutral: { eye: 'almond', brow: 0, mouth: 'none', tilt: -2, lash: 1.0, blush: 0.18, glow: 1 },
    taunt: { eye: 'almond', brow: -5, mouth: 'smirk', tilt: -7, lash: 1.5, blush: 0.24, glow: 1.1 },
    laugh: { eye: 'arc', brow: -8, mouth: 'open', tilt: 5, lash: 2.4, blush: 0.34, glow: 1.2 },
    angry: { eye: 'narrow', brow: -16, mouth: 'teeth', tilt: -4, lash: 2.8, blush: 0, glow: 1.4, visor: 1 },
    hurt: { eye: 'wide', brow: 13, mouth: 'open', tilt: 9, lash: 0.7, blush: 0.16, glow: 0.75 },
    shock: { eye: 'wide', brow: 7, mouth: 'open', tilt: 2, lash: 1.8, blush: 0.28, glow: 1.2 },
    wink: { eye: 'wink', brow: -4, mouth: 'smirk', tilt: -9, lash: 1.2, blush: 0.5, glow: 1.1 },
    smug: { eye: 'almond', brow: -9, mouth: 'smirk', tilt: -3, lash: 1.1, blush: 0.3, glow: 1 },
    dead: { eye: 'dead', brow: 0, mouth: 'none', tilt: 11, lash: 0.15, blush: 0, glow: 0.35, crack: true, visor: 1 },
  };
  function exprFor(state) {
    if (NYX_EXPR[state]) return state; // admite directamente el nombre de la expresión
    return ({ taunt: 'taunt', punish: 'angry', hurt: 'hurt', win: 'dead', neutral: 'neutral', defeat: 'dead' })[state] || 'neutral';
  }
  // ---------- registro de lienzos ----------
  function nyxMount(cvId, state, variant, opts) {
    nyxUnmount(cvId);
    const cv = $(cvId);
    if (!cv || !cv.getContext) return;
    const dims = variant === 'mini' ? [112, 112] : variant === 'set' ? [150, 150]
      : variant === 'eyes' ? [104, 62] : variant === 'hero' ? [360, 270]
      : variant === 'big' ? [420, 320] : [290, 205];
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    cv.width = Math.round(dims[0] * dpr); cv.height = Math.round(dims[1] * dpr);
    cv.style.width = dims[0] + 'px'; cv.style.height = dims[1] + 'px';
    const wxIn = opts && opts.weather;
    const entry = { id: cvId, cv: cv, ctx: cv.getContext('2d'), w: dims[0], h: dims[1], dpr: dpr,
      state: state || 'taunt', variant: variant || 'full', seed: Math.random() * 100, t0: performance.now(),
      intro: false, face: false,
      weather: wxIn ? (typeof wxIn === 'string' ? wxIn : wxIn.id || null) : null };
    if (opts) Object.assign(entry, opts);
    NYX.list.push(entry);
    nyxFrame();
    nyxStart();
  }
  function nyxUnmount(id) {
    if (id) NYX.list = NYX.list.filter((o) => o.id !== id);
    else NYX.list = [];
    if (!NYX.list.length && NYX.raf) { cancelAnimationFrame(NYX.raf); NYX.raf = 0; }
  }
  function nyxSetState(state, id) {
    NYX.list.forEach((o) => { if (!id || o.id === id) o.state = state; });
    nyxFrame();
  }
  function nyxStart() {
    if (NYX.raf || SET.reduce) return;
    const loop = () => {
      NYX.raf = requestAnimationFrame(loop);
      if (!NYX.list.length) { cancelAnimationFrame(NYX.raf); NYX.raf = 0; return; }
      nyxFrame();
    };
    NYX.raf = requestAnimationFrame(loop);
  }
  function nyxFrame() {
    const ms = performance.now();
    // suelta lienzos que ya no están en el documento (overlays que se cerraron)
    let detached = false;
    for (let i = 0; i < NYX.list.length; i++) if (!NYX.list[i].cv || NYX.list[i].cv.isConnected === false) { detached = true; break; }
    if (detached) {
      NYX.list = NYX.list.filter((o) => o.cv && o.cv.isConnected !== false);
      if (!NYX.list.length && NYX.raf) { cancelAnimationFrame(NYX.raf); NYX.raf = 0; return; }
    }
    // parpadeo esporádico (rápido: 90 ms)
    if (!NYX.blinkAt) NYX.blinkAt = ms + 2200 + Math.random() * 3000;
    if (ms > NYX.blinkAt && NYX.blinkUntil < ms) { NYX.blinkUntil = ms + 90; NYX.blinkAt = ms + 2400 + Math.random() * 3800; }
    for (let i = 0; i < NYX.list.length; i++) { const o = NYX.list[i]; nyxPaint(o, ms - o.t0, ms); }
  }

  /* ---------------- pintor ----------------
     Nyx, waifu-creepy: cara pálida con mentón afilado, ojos grandes de
     depredadora, melena de cable con mechones, cuernos asimétricos, traje
     de piloto con gargantilla y núcleo rojo. El visor sólo aparece cuando
     está caída (modo 'dead'), como chatarra.                            */
  /* ---------------- boca del visor (matriz de puntos) ----------------
     Devuelve fn(fila, col) -> encendido. 4 filas x 7 columnas.        */
  function visorMouth(expr, talking, k) {
    if (expr === 'dead') return () => false;
    if (expr === 'angry') return (r, c) => ((r === 1 || r === 2) && c !== 3) || (r === 0 && (c === 0 || c === 6));
    if (expr === 'shock') return (r, c) => c >= 2 && c <= 4 && (r === 1 || r === 3 || c !== 3);
    if (expr === 'hurt') return (r, c) => (r === 2 && c >= 1 && c <= 5) || (r === 1 && (c === 2 || c === 4));
    if (expr === 'laugh' || (talking && expr !== 'smug' && expr !== 'wink')) {
      const h = 1 + Math.round(Math.abs(Math.sin(k * 13)) * 2);
      return (r, c) => c >= 1 && c <= 5 && r >= 4 - h && r <= 3;
    }
    const row = (expr === 'smug' || expr === 'wink') ? [3, 2, 2, 1, 1, 0, 0] : [1, 2, 3, 3, 3, 2, 1];
    return (r, c) => r === row[c];
  }

  /* ---------------- pintor v14 · TRON ----------------
     Nyx según los conceptos: melena rosa, casco con orejas de gata y
     VISOR DE PULSO (electrocardiograma ámbar como ojos + boca de matriz
     de puntos), heterocromía hipnótica (espiral / estrella rosa),
     colmillos, cuernos de carnero segmentados y traje negro con líneas
     de circuito rojas y violetas.
     Regla de lectura: visor CERRADO = máquina (furiosa, caída, vigía);
     visor LEVANTADO = la cara del demonio. En la cinemática el casco se
     levanta solo: primero el pulso, luego los dientes.
     -------------------------------------------------- */
  function nyxPaint(o, ms, nowMs) {
    const ctx = o.ctx;
    if (!ctx) return;
    const W = o.w, H = o.h, variant = o.variant;
    const full = variant === 'full' || variant === 'hero' || variant === 'big';
    const eyesOnly = variant === 'eyes';
    const k = ms / 1000;
    const talking = nowMs < NYX.talkUntil;
    const exprName = talking && NYX.sayExpr ? NYX.sayExpr : exprFor(o.state);
    const E = NYX_EXPR[exprName] || NYX_EXPR.neutral;
    const dead = exprName === 'dead';
    const faceMode = !!o.face && !E.visor;   // sin visor: sólo en la ficha
    const visorMode = !faceMode || eyesOnly;
    const blink = nowMs < NYX.blinkUntil && !dead;
    NYX.tilt += ((E.tilt + (talking ? Math.sin(k * 9) * 2.4 : 0)) - NYX.tilt) * 0.12;
    const sc = variant === 'big' ? 1.42 : variant === 'hero' ? 1.26 : variant === 'mini' ? 0.52
      : variant === 'set' ? 0.66 : eyesOnly ? 0.5 : 0.9;
    ctx.setTransform(o.dpr, 0, 0, o.dpr, 0, 0);
    ctx.clearRect(0, 0, W, H);
    const cx = W / 2, cy = H * (full ? 0.46 : eyesOnly ? 0.62 : 0.5);
    // v23 · el clima tiñe su aura y le pone modelo
    const WXC = nyxWxCfg(o.weather);
    const AC = (WXC && WXC.aura) || 'rgba(138,0,255,';
    const pulse = 0.5 + 0.5 * Math.sin(k * (visorMode ? 8 : 3.1));
    const breathe = Math.sin(k * 1.9) * 1.4;
    const sway = Math.sin(k * 1.3) * 3 + (talking ? Math.sin(k * 8) * 1.4 : 0);

    // casco: p=0 visor cerrado (por defecto) · p=1 gorra echada atrás (ficha)
    const p = faceMode ? 1 : 0;
    // arranque del visor en la cinemática: plano -> chisporroteo -> pulso
    let bootAmp = 1, bootMouth = true;
    if (o.intro) {
      if (k < 0.85) { bootAmp = 0; bootMouth = false; }
      else if (k < 1.45) {
        bootAmp = (0.35 + 0.65 * Math.abs(Math.sin(k * 25))) * ((k - 0.85) / 0.6);
        bootMouth = Math.sin(k * 18) > -0.3;
      }
    }

    // paleta
    const HAIR_A = dead ? '#c9b6c4' : '#ffc4e2', HAIR_B = dead ? '#77607a' : '#d967ae';
    const HAIR_C = dead ? '#e0d3dd' : '#ffe2f1';
    const SKIN_A = dead ? '#d8ccd6' : '#fff1f6', SKIN_B = dead ? '#9c8b9c' : '#f2c3d9';
    const INK = '#1c0f26';
    const LINE = dead ? 'rgba(150,120,140,.5)' : '#ff2244';
    const VIO = dead ? 'rgba(140,110,150,.5)' : '#c44bff';
    const AMB = dead ? 'rgba(200,190,160,.8)' : '#ffb300';

    // ---------------- aura + partículas ----------------
    const auraR = (eyesOnly ? 40 : 92) * sc + pulse * 9;
    const ag = ctx.createRadialGradient(cx, cy, 6, cx, cy, auraR);
    ag.addColorStop(0, AC + (dead ? 0.08 : 0.24 + pulse * 0.16) + ')');
    ag.addColorStop(0.62, AC + (dead ? 0.05 : 0.11) + ')');
    ag.addColorStop(1, AC + '0)');
    ctx.fillStyle = ag; ctx.beginPath(); ctx.arc(cx, cy, auraR, 0, 6.283); ctx.fill();
    if (!eyesOnly) {
      const nd = full ? 46 : 16;
      for (let i = 0; i < nd; i++) {
        const a2 = (i / nd) * 6.283 + k * 0.35;
        const rr = (48 + ((i * 37 + o.seed) % 34)) * sc;
        ctx.fillStyle = 'rgba(190,90,255,' + (dead ? 0.07 : 0.16 + ((i % 5) * 0.04)) + ')';
        ctx.fillRect(Math.round(cx + Math.cos(a2) * rr), Math.round(cy + Math.sin(a2) * rr * 0.82), 3, 3);
      }
    }
    if (!dead && full) {
      ctx.lineWidth = 3;
      for (let i = 0; i < 6; i++) {
        const yy = cy - 66 * sc + i * (23 * sc);
        const len = (20 + ((i * 13 + Math.floor(k * 60)) % 26)) * sc;
        ctx.strokeStyle = 'rgba(255,0,60,' + (0.14 + pulse * 0.3) + ')';
        ctx.beginPath(); ctx.moveTo(cx - 132 * sc, yy); ctx.lineTo(cx - 132 * sc + len, yy); ctx.stroke();
        ctx.beginPath(); ctx.moveTo(cx + 132 * sc, yy); ctx.lineTo(cx + 132 * sc - len, yy); ctx.stroke();
      }
    }

    ctx.save();
    ctx.translate(cx, cy + breathe * sc);
    ctx.scale(sc, sc);
    ctx.rotate((NYX.tilt * Math.PI) / 180 + Math.sin(k * 0.7) * 0.012);

    // ---------------- estelas de luz (cintas TRON) ----------------
    if (!eyesOnly) {
      for (const sd of SIDES) {
        const ph = k * 2.2 + sd;
        ctx.save();
        ctx.strokeStyle = dead ? 'rgba(150,120,140,.25)' : 'rgba(255,34,68,.5)';
        ctx.lineWidth = 3; ctx.shadowColor = ctx.strokeStyle; ctx.shadowBlur = 8;
        ctx.beginPath();
        ctx.moveTo(sd * 46, 88);
        ctx.bezierCurveTo(sd * 84, 66 + Math.sin(ph) * 6, sd * 98, 20 + Math.cos(ph * 1.3) * 8,
          sd * 106, -26 + Math.sin(ph * 0.8) * 10);
        ctx.stroke();
        ctx.restore();
      }
    }

    // ---------------- melena rosa de fondo ----------------
    if (!eyesOnly) {
      ctx.beginPath();
      ctx.moveTo(-26, -50);
      ctx.bezierCurveTo(-62, -44, -70, 2, -61, 40);
      ctx.lineTo(-66, 54 + sway * 0.4); ctx.lineTo(-53, 50);
      ctx.lineTo(-56, 72 + sway * 0.6); ctx.lineTo(-44, 62);
      ctx.lineTo(-44, 84 + sway); ctx.lineTo(-33, 70);
      ctx.lineTo(-26, 86 + sway); ctx.lineTo(-17, 72);
      ctx.lineTo(16, 72);
      ctx.lineTo(25, 86 + sway); ctx.lineTo(31, 70);
      ctx.lineTo(42, 84 + sway); ctx.lineTo(42, 62);
      ctx.lineTo(54, 72 + sway * 0.6); ctx.lineTo(51, 50);
      ctx.lineTo(64, 54 + sway * 0.4); ctx.lineTo(60, 40);
      ctx.bezierCurveTo(70, 2, 60, -44, 26, -50);
      ctx.closePath();
      const hb = ctx.createLinearGradient(0, -56, 0, 96);
      hb.addColorStop(0, HAIR_C); hb.addColorStop(0.45, HAIR_A); hb.addColorStop(1, HAIR_B);
      ctx.fillStyle = hb; ctx.fill();
      ctx.strokeStyle = INK; ctx.lineWidth = 3; ctx.stroke();
      ctx.strokeStyle = dead ? 'rgba(90,70,90,.5)' : 'rgba(216,90,160,.55)';
      ctx.lineWidth = 2;
      for (const gx of SHOULDER_X) {
        ctx.beginPath(); ctx.moveTo(gx * 0.8, -20);
        ctx.quadraticCurveTo(gx * 1.15, 24, gx + sway * 0.4, 62);
        ctx.stroke();
      }
    }

    // ---------------- traje con líneas de circuito ----------------
    if (!eyesOnly) {
      ctx.fillStyle = faceMode ? SKIN_B : '#171120'; ctx.fillRect(-7, 26, 14, 14);   // cuello
      ctx.beginPath();
      ctx.moveTo(-56, 108);
      ctx.bezierCurveTo(-54, 72, -42, 54, -24, 48);
      ctx.lineTo(24, 48);
      ctx.bezierCurveTo(42, 54, 54, 72, 56, 108);
      ctx.closePath();
      const sg = ctx.createLinearGradient(0, 48, 0, 108);
      sg.addColorStop(0, dead ? '#241d26' : '#241b2e');
      sg.addColorStop(1, '#0a0810');
      ctx.fillStyle = sg; ctx.fill();
      ctx.strokeStyle = '#000'; ctx.lineWidth = 3; ctx.stroke();
      for (const sd of SIDES) {                              // hombreras
        ctx.beginPath();
        ctx.moveTo(sd * 22, 52);
        ctx.bezierCurveTo(sd * 40, 50, sd * 50, 60, sd * 52, 76);
        ctx.lineTo(sd * 40, 80);
        ctx.bezierCurveTo(sd * 36, 64, sd * 30, 58, sd * 20, 58);
        ctx.closePath();
        ctx.fillStyle = dead ? '#1a151c' : '#191320'; ctx.fill();
        ctx.strokeStyle = '#000'; ctx.lineWidth = 2.4; ctx.stroke();
        ctx.save();
        ctx.strokeStyle = VIO; ctx.lineWidth = 2; ctx.shadowColor = VIO; ctx.shadowBlur = 7;
        ctx.beginPath(); ctx.arc(sd * 40, 70, 5.5, 0, 6.283); ctx.stroke();
        ctx.restore();
      }
      ctx.save();                                              // circuitos
      ctx.strokeStyle = LINE; ctx.lineWidth = 2; ctx.shadowColor = LINE; ctx.shadowBlur = 8;
      ctx.beginPath();
      ctx.moveTo(0, 56); ctx.lineTo(0, 78);
      ctx.moveTo(0, 64); ctx.lineTo(-13, 70); ctx.lineTo(-13, 92);
      ctx.moveTo(0, 64); ctx.lineTo(13, 70); ctx.lineTo(13, 92);
      ctx.moveTo(-24, 62); ctx.lineTo(-30, 74); ctx.lineTo(-30, 96);
      ctx.moveTo(24, 62); ctx.lineTo(30, 74); ctx.lineTo(30, 96);
      ctx.stroke();
      ctx.restore();
      ctx.save();                                              // carbono del pecho
      ctx.beginPath(); ctx.moveTo(-16, 56); ctx.lineTo(16, 56); ctx.lineTo(20, 98); ctx.lineTo(-20, 98); ctx.closePath();
      ctx.clip();
      ctx.strokeStyle = 'rgba(255,255,255,.06)'; ctx.lineWidth = 1;
      for (let hx = -26; hx < 26; hx += 4) { ctx.beginPath(); ctx.moveTo(hx, 54); ctx.lineTo(hx - 12, 100); ctx.stroke(); }
      ctx.restore();
      ctx.save();                                              // piping violeta
      ctx.strokeStyle = VIO; ctx.lineWidth = 1.6; ctx.shadowColor = VIO; ctx.shadowBlur = 5;
      ctx.beginPath();
      ctx.moveTo(-19, 52); ctx.quadraticCurveTo(-25, 72, -23, 98);
      ctx.moveTo(19, 52); ctx.quadraticCurveTo(25, 72, 23, 98);
      ctx.stroke();
      ctx.restore();
      ctx.save();                                              // núcleo
      const cg = ctx.createRadialGradient(0, 86, 1, 0, 86, 7);
      cg.addColorStop(0, dead ? '#8a7a86' : '#ff8fa5'); cg.addColorStop(1, dead ? '#3a2f38' : '#8a0020');
      ctx.fillStyle = cg; ctx.shadowColor = dead ? 'rgba(150,120,140,.5)' : 'rgba(255,40,80,.9)';
      ctx.shadowBlur = 12;
      ctx.beginPath(); ctx.arc(0, 86, 5.4, 0, 6.283); ctx.fill();
      ctx.restore();
      ctx.beginPath();                                         // cuello alto
      if (ctx.roundRect) ctx.roundRect(-16, 38, 32, 14, 5); else ctx.rect(-16, 38, 32, 14);
      ctx.fillStyle = dead ? '#1c161e' : '#171120'; ctx.fill();
      ctx.strokeStyle = '#000'; ctx.lineWidth = 2.2; ctx.stroke();
      ctx.strokeStyle = LINE; ctx.lineWidth = 1.4;
      ctx.beginPath(); ctx.moveTo(0, 40); ctx.lineTo(0, 50); ctx.stroke();
    }

    // ---------------- cabeza ----------------
    if (!eyesOnly && p > 0.02) {
      for (const sd of SIDES) {                              // orejas élficas
        ctx.beginPath();
        ctx.moveTo(sd * 30, -4); ctx.lineTo(sd * 45, -13); ctx.lineTo(sd * 31, 8);
        ctx.closePath();
        ctx.fillStyle = SKIN_A; ctx.fill();
        ctx.strokeStyle = INK; ctx.lineWidth = 2.4; ctx.stroke();
      }
      ctx.beginPath();
      ctx.moveTo(-31, -14);
      ctx.bezierCurveTo(-33, 6, -26, 22, -12, 28);
      ctx.bezierCurveTo(-5, 31, 5, 31, 12, 28);
      ctx.bezierCurveTo(26, 22, 33, 6, 31, -14);
      ctx.bezierCurveTo(30, -34, 18, -44, 0, -44);
      ctx.bezierCurveTo(-18, -44, -30, -34, -31, -14);
      ctx.closePath();
      const fg = ctx.createLinearGradient(0, -44, 0, 30);
      fg.addColorStop(0, SKIN_A); fg.addColorStop(1, SKIN_B);
      ctx.fillStyle = fg; ctx.fill();
      ctx.strokeStyle = INK; ctx.lineWidth = 3; ctx.stroke();
    }

    // ---------------- cara (heterocromía + colmillos) ----------------
    if (!eyesOnly && p > 0.02) {
      ctx.save(); ctx.globalAlpha = Math.min(1, p);
      const EX = 14.5, EY = -8;
      ctx.strokeStyle = dead ? '#8a7a88' : '#d8699f'; ctx.lineWidth = 2.4; ctx.lineCap = 'round';
      for (const sd of SIDES) {                              // cejas
        ctx.beginPath();
        ctx.moveTo(sd * 7, EY - 12 + (E.brow < 0 ? -E.brow * 0.45 : -E.brow * 0.5));
        ctx.lineTo(sd * 22, EY - 15 + (E.brow > 0 ? -E.brow * 0.35 : E.brow * 0.15));
        ctx.stroke();
      }
      const lid = exprName === 'smug' ? 0.6 : 1;
      for (const sd of SIDES) {
        const ex = sd * EX, ey = EY;
        const wide = E.eye === 'wide' ? 1.22 : 1;
        if (E.eye === 'arc' || (exprName === 'wink' && sd === 1)) {
          ctx.strokeStyle = INK; ctx.lineWidth = 3; ctx.lineCap = 'round';
          ctx.beginPath(); ctx.arc(ex, ey + 4, 8.5, Math.PI * 1.15, Math.PI * 1.85); ctx.stroke();
          ctx.beginPath(); ctx.moveTo(ex + sd * 8, ey); ctx.lineTo(ex + sd * 12, ey - 3); ctx.stroke();
          continue;
        }
        const rh = 9.5 * wide * (blink ? 0.12 : lid);
        ctx.beginPath(); ctx.ellipse(ex, ey, 8.6 * wide, rh, 0, 0, 6.283);
        ctx.fillStyle = '#fff6fb'; ctx.fill();
        ctx.strokeStyle = INK; ctx.lineWidth = 2.6; ctx.stroke();
        if (rh > 2.2) {
          ctx.save();
          ctx.beginPath(); ctx.ellipse(ex, ey, 8.6 * wide, rh, 0, 0, 6.283); ctx.clip();
          if (sd === -1) {
            // ojo hipnótico: espiral girando
            const spin = k * (E.eye === 'wide' ? 5 : 1.6);
            ctx.strokeStyle = dead ? '#6f5f70' : '#241238'; ctx.lineWidth = 2.1;
            ctx.beginPath();
            for (let a = 0; a < 6.283 * 2.35; a += 0.22) {
              const rr = 0.8 + a * 1.15;
              const xx = ex + Math.cos(a + spin) * rr;
              const yy = ey + Math.sin(a + spin) * rr * 0.92;
              if (a === 0) ctx.moveTo(xx, yy); else ctx.lineTo(xx, yy);
            }
            ctx.stroke();
          } else {
            // iris rosa con pupila de estrella
            const ig = ctx.createRadialGradient(ex, ey, 1, ex, ey, 8);
            ig.addColorStop(0, dead ? '#9c8b9c' : '#ff8fc0');
            ig.addColorStop(1, dead ? '#5c4c5c' : '#c2186b');
            ctx.fillStyle = ig;
            ctx.beginPath(); ctx.arc(ex, ey, 7.4 * (E.eye === 'wide' ? 0.82 : 1), 0, 6.283); ctx.fill();
            const pr = E.eye === 'wide' ? 3.4 : 4.6;
            ctx.fillStyle = dead ? '#2f2530' : '#33081f';
            ctx.beginPath();
            ctx.moveTo(ex, ey - pr * 1.5); ctx.quadraticCurveTo(ex + 1.2, ey - 1.2, ex + pr * 1.5, ey);
            ctx.quadraticCurveTo(ex + 1.2, ey + 1.2, ex, ey + pr * 1.5);
            ctx.quadraticCurveTo(ex - 1.2, ey + 1.2, ex - pr * 1.5, ey);
            ctx.quadraticCurveTo(ex - 1.2, ey - 1.2, ex, ey - pr * 1.5);
            ctx.fill();
            ctx.fillStyle = 'rgba(255,255,255,.95)';
            ctx.beginPath(); ctx.arc(ex - 2.4, ey - 2.6, 1.5, 0, 6.283); ctx.fill();
          }
          ctx.restore();
        }
        ctx.strokeStyle = INK; ctx.lineWidth = 3.2; ctx.lineCap = 'round';
        ctx.beginPath(); ctx.arc(ex, ey + 1, 9.4 * wide, Math.PI * 1.08, Math.PI * 1.92); ctx.stroke();
        ctx.beginPath(); ctx.moveTo(ex + sd * 8.6, ey - 2.5); ctx.lineTo(ex + sd * 13, ey - 6); ctx.stroke();
        if (lid < 1 && !blink) {
          ctx.strokeStyle = INK; ctx.lineWidth = 2.2;
          ctx.beginPath(); ctx.moveTo(ex - 9 * wide, ey - rh + 0.4); ctx.lineTo(ex + 9 * wide, ey - rh + 0.4); ctx.stroke();
        }
      }
      if (E.blush > 0.02) {
        ctx.fillStyle = 'rgba(255,90,150,' + E.blush + ')';
        for (const sd of SIDES) { ctx.beginPath(); ctx.ellipse(sd * 22, 4, 6.5, 3.4, sd * 0.25, 0, 6.283); ctx.fill(); }
      }
      ctx.strokeStyle = 'rgba(28,15,38,.4)'; ctx.lineWidth = 1.5;   // nariz
      ctx.beginPath(); ctx.moveTo(0, 4); ctx.lineTo(1.6, 7.5); ctx.stroke();
      const my = 16 + (talking ? Math.sin(k * 22) * 0.8 : 0);       // boca
      ctx.strokeStyle = INK; ctx.lineWidth = 2.6; ctx.lineCap = 'round';
      const m = E.mouth;
      if (m === 'open' || (talking && m !== 'smirk')) {
        const oh = 5.5 + (talking ? Math.abs(Math.sin(k * 14)) * 4 : 2);
        ctx.beginPath(); ctx.ellipse(0, my + 2, 8, oh, 0, 0, 6.283);
        ctx.fillStyle = dead ? '#4a3a48' : '#5c0f2c'; ctx.fill(); ctx.stroke();
        ctx.fillStyle = dead ? '#6f5f6c' : '#ff6f9f';
        ctx.beginPath(); ctx.ellipse(0, my + 3 + oh * 0.45, 5, oh * 0.5, 0, 0, 6.283); ctx.fill();
        ctx.fillStyle = '#fff';
        ctx.beginPath(); ctx.moveTo(-5.5, my - 3.4); ctx.lineTo(-3.2, my + 1.6); ctx.lineTo(-1.4, my - 3.2); ctx.closePath(); ctx.fill();
        ctx.beginPath(); ctx.moveTo(5.5, my - 3.4); ctx.lineTo(3.2, my + 1.6); ctx.lineTo(1.4, my - 3.2); ctx.closePath(); ctx.fill();
      } else if (m === 'smirk') {
        ctx.beginPath(); ctx.moveTo(-7, my); ctx.quadraticCurveTo(2, my + 6, 8, my - 2); ctx.stroke();
        ctx.fillStyle = '#fff';
        ctx.beginPath(); ctx.moveTo(6.4, my - 1.4); ctx.lineTo(8.6, my + 3.4); ctx.lineTo(9.4, my - 2.2); ctx.closePath(); ctx.fill();
      } else {
        ctx.beginPath(); ctx.moveTo(-5, my + 1); ctx.quadraticCurveTo(0, my + 3, 5, my + 1); ctx.stroke();
        ctx.fillStyle = '#fff';
        ctx.beginPath(); ctx.moveTo(4, my + 0.6); ctx.lineTo(5.6, my + 4); ctx.lineTo(6.6, my + 0.2); ctx.closePath(); ctx.fill();
      }
      ctx.restore();
    }

    // ---------------- flequillo y mechones ----------------
    if (!eyesOnly) {
      ctx.beginPath();
      ctx.moveTo(-32, -12);
      ctx.bezierCurveTo(-34, -36, -20, -48, 0, -48);
      ctx.bezierCurveTo(20, -48, 34, -36, 32, -12);
      ctx.lineTo(26, -16); ctx.lineTo(22, -6); ctx.lineTo(17, -16);
      ctx.lineTo(12, -8); ctx.lineTo(6, -18); ctx.lineTo(0, -7);
      ctx.lineTo(-6, -18); ctx.lineTo(-12, -8); ctx.lineTo(-17, -16);
      ctx.lineTo(-22, -6); ctx.lineTo(-26, -16);
      ctx.closePath();
      const bg2 = ctx.createLinearGradient(0, -48, 0, -4);
      bg2.addColorStop(0, HAIR_C); bg2.addColorStop(1, HAIR_A);
      ctx.fillStyle = bg2; ctx.fill();
      ctx.strokeStyle = INK; ctx.lineWidth = 2.6; ctx.stroke();
      for (const sd of SIDES) {
        ctx.beginPath();
        ctx.moveTo(sd * 30, -18);
        ctx.bezierCurveTo(sd * 38, -6, sd * 37, 16, sd * 32, 34 + sway * 0.3);
        ctx.lineTo(sd * 26, 26);
        ctx.bezierCurveTo(sd * 29, 10, sd * 28, -6, sd * 24, -16);
        ctx.closePath();
        ctx.fillStyle = HAIR_A; ctx.fill();
        ctx.strokeStyle = INK; ctx.lineWidth = 2.4; ctx.stroke();
      }
    }

    // ---------------- cuernos de carnero segmentados ----------------
    {
      for (const sd of SIDES) {
        const pts = [[sd * 28, -32]];
        const q = (a, c, b, n) => {
          for (let i = 1; i <= n; i++) {
            const t2 = i / n, u = 1 - t2;
            pts.push([u * u * a[0] + 2 * u * t2 * c[0] + t2 * t2 * b[0],
              u * u * a[1] + 2 * u * t2 * c[1] + t2 * t2 * b[1]]);
          }
        };
        q([sd * 30, -36], [sd * 62, -44], [sd * 68, -18], 6);
        q([sd * 68, -18], [sd * 72, 8], [sd * 52, 12], 6);
        q([sd * 52, 12], [sd * 40, 14], [sd * 38, 0], 5);
        const hg2 = ctx.createLinearGradient(sd * 30, -36, sd * 52, 12);
        hg2.addColorStop(0, dead ? '#4a3c48' : '#463444');
        hg2.addColorStop(1, dead ? '#1c161c' : '#150e16');
        ctx.lineCap = 'round';
        for (let i = 1; i < pts.length; i++) {                  // sombra
          const w = 13 * (1 - i / pts.length) + 2.5;
          ctx.strokeStyle = 'rgba(0,0,0,.75)'; ctx.lineWidth = w + 3;
          ctx.beginPath(); ctx.moveTo(pts[i - 1][0], pts[i - 1][1]); ctx.lineTo(pts[i][0], pts[i][1]); ctx.stroke();
        }
        for (let i = 1; i < pts.length; i++) {                  // cuerpo
          const w = 13 * (1 - i / pts.length) + 2.5;
          ctx.strokeStyle = hg2; ctx.lineWidth = w;
          ctx.beginPath(); ctx.moveTo(pts[i - 1][0], pts[i - 1][1]); ctx.lineTo(pts[i][0], pts[i][1]); ctx.stroke();
        }
        ctx.strokeStyle = dead ? 'rgba(150,120,140,.45)' : 'rgba(165,120,150,.75)';
        ctx.lineWidth = 1.3;
        for (let i = 2; i < pts.length - 1; i += 2) {           // anillos
          const dx = pts[i + 1][0] - pts[i - 1][0], dy = pts[i + 1][1] - pts[i - 1][1];
          const L = Math.hypot(dx, dy) || 1, nx = -dy / L, ny = dx / L;
          const w = (13 * (1 - i / pts.length) + 2.5) * 0.48;
          ctx.beginPath();
          ctx.moveTo(pts[i][0] + nx * w, pts[i][1] + ny * w);
          ctx.lineTo(pts[i][0] - nx * w, pts[i][1] - ny * w);
          ctx.stroke();
        }
      }
    }

    // ---------------- mano enguantada saludando ----------------
    if (!eyesOnly && variant !== 'mini') {
      const wave = Math.sin(k * (talking ? 9 : 3)) * 0.12;
      ctx.save();
      ctx.lineCap = 'round';
      ctx.strokeStyle = '#000'; ctx.lineWidth = 13;              // antebrazo
      ctx.beginPath(); ctx.moveTo(48, 78); ctx.lineTo(57, 44); ctx.stroke();
      ctx.strokeStyle = dead ? '#241d26' : '#191320'; ctx.lineWidth = 9;
      ctx.beginPath(); ctx.moveTo(48, 78); ctx.lineTo(57, 44); ctx.stroke();
      ctx.save();
      ctx.strokeStyle = LINE; ctx.lineWidth = 1.6; ctx.shadowColor = LINE; ctx.shadowBlur = 6;
      ctx.beginPath(); ctx.moveTo(52.5, 60); ctx.lineTo(59, 57); ctx.stroke();
      ctx.restore();
      ctx.translate(58, 36); ctx.rotate(-0.15 + wave);
      const GLOVE = dead ? '#241d26' : '#1b1424';
      for (let f = 0; f < 5; f++) {                              // dedos
        const a2 = f === 4 ? -0.15 : -2.45 + f * 0.55;
        const ln = f === 4 ? 13 : 17 - Math.abs(f - 1.4) * 2;
        for (let wi = 0; wi < GLOVE_WIDTHS.length; wi++) {
          ctx.lineWidth = GLOVE_WIDTHS[wi]; ctx.strokeStyle = wi ? GLOVE : '#000';
          ctx.beginPath(); ctx.moveTo(Math.cos(a2) * 6, -2 + Math.sin(a2) * 6);
          ctx.lineTo(Math.cos(a2) * ln, -2 + Math.sin(a2) * ln); ctx.stroke();
        }
      }
      ctx.beginPath(); ctx.ellipse(0, -1, 8, 9, 0, 0, 6.283);    // palma
      ctx.fillStyle = GLOVE; ctx.fill();
      ctx.strokeStyle = '#000'; ctx.lineWidth = 2.2; ctx.stroke();
      ctx.save();
      ctx.fillStyle = VIO; ctx.shadowColor = VIO; ctx.shadowBlur = 5;
      for (const kd of HAND_SPARKS) { ctx.beginPath(); ctx.arc(kd[0], kd[1], 1.4, 0, 6.283); ctx.fill(); }
      ctx.restore();
      ctx.restore();
    }

    // ---------------- casco + visor de pulso ----------------
    {
      // --- gorra echada atrás (cara visible) ---
      if (p > 0.02 && !eyesOnly) {
        ctx.save(); ctx.globalAlpha = Math.min(1, p);
        ctx.translate(0, -2); ctx.rotate(-0.22); ctx.translate(0, -36); ctx.scale(1.12, 1.12);
        ctx.beginPath();
        ctx.moveTo(-30, 4);
        ctx.bezierCurveTo(-33, -16, -18, -26, 0, -26);
        ctx.bezierCurveTo(18, -26, 33, -16, 30, 4);
        ctx.quadraticCurveTo(0, 12, -30, 4);
        ctx.closePath();
        const cg2 = ctx.createLinearGradient(0, -26, 0, 10);
        cg2.addColorStop(0, dead ? '#2a2430' : '#2b2135');
        cg2.addColorStop(1, '#0b0810');
        ctx.fillStyle = cg2; ctx.fill();
        ctx.strokeStyle = '#000'; ctx.lineWidth = 3; ctx.stroke();
        for (const sd of SIDES) {
          ctx.beginPath();
          ctx.moveTo(sd * 8, -22); ctx.lineTo(sd * 14, -42); ctx.lineTo(sd * 20, -20);
          ctx.closePath();
          ctx.fillStyle = dead ? '#221c26' : '#1b1424'; ctx.fill();
          ctx.strokeStyle = '#000'; ctx.lineWidth = 2.2; ctx.stroke();
          ctx.save();
          ctx.strokeStyle = LINE; ctx.lineWidth = 1.6; ctx.shadowColor = LINE; ctx.shadowBlur = 6;
          ctx.beginPath(); ctx.moveTo(sd * 10, -22); ctx.lineTo(sd * 14, -38); ctx.stroke();
          ctx.restore();
        }
        ctx.save();
        ctx.strokeStyle = LINE; ctx.lineWidth = 2; ctx.shadowColor = LINE; ctx.shadowBlur = 8;
        ctx.beginPath();
        ctx.moveTo(-24, -2); ctx.quadraticCurveTo(0, -14, 24, -2);
        ctx.moveTo(0, -24); ctx.lineTo(0, -12);
        ctx.stroke();
        ctx.restore();
        ctx.restore();
      }
      // --- casco cerrado con visor ---
      ctx.save();
      const baseA = eyesOnly ? 1 : Math.max(0, 1 - p);
      ctx.globalAlpha = Math.min(1, baseA + 0.001);
      ctx.translate(0, -6 - p * 10);
      ctx.beginPath();
      ctx.moveTo(-35, 4);
      ctx.bezierCurveTo(-37, -30, -20, -50, 0, -50);
      ctx.bezierCurveTo(20, -50, 37, -30, 35, 4);
      ctx.lineTo(28, 8); ctx.lineTo(-28, 8);
      ctx.closePath();
      const hg = ctx.createLinearGradient(0, -50, 0, 8);
      hg.addColorStop(0, dead ? '#2a2430' : '#2b2135');
      hg.addColorStop(1, '#0b0810');
      ctx.fillStyle = hg; ctx.fill();
      ctx.strokeStyle = '#000'; ctx.lineWidth = 3; ctx.stroke();
      for (const sd of SIDES) {                               // orejas de gata
        ctx.beginPath();
        ctx.moveTo(sd * 8, -46); ctx.lineTo(sd * 17, -70); ctx.lineTo(sd * 24, -42);
        ctx.closePath();
        ctx.fillStyle = dead ? '#221c26' : '#1b1424'; ctx.fill();
        ctx.strokeStyle = '#000'; ctx.lineWidth = 2.4; ctx.stroke();
        ctx.save();
        ctx.strokeStyle = LINE; ctx.lineWidth = 1.8; ctx.shadowColor = LINE; ctx.shadowBlur = 6;
        ctx.beginPath(); ctx.moveTo(sd * 10, -46); ctx.lineTo(sd * 17, -66); ctx.stroke();
        ctx.restore();
      }
      ctx.save();                                               // trim rojo
      ctx.strokeStyle = LINE; ctx.lineWidth = 2; ctx.shadowColor = LINE; ctx.shadowBlur = 8;
      ctx.beginPath();
      ctx.moveTo(0, -48); ctx.lineTo(0, -34);
      ctx.moveTo(0, -40); ctx.lineTo(-14, -34); ctx.lineTo(-20, -22);
      ctx.moveTo(0, -40); ctx.lineTo(14, -34); ctx.lineTo(20, -22);
      ctx.stroke();
      ctx.fillStyle = LINE;
      ctx.fillRect(-30, -18, 5, 3); ctx.fillRect(25, -18, 5, 3);
      ctx.restore();
      const va = baseA;
      if (va > 0.02) {
        ctx.save(); ctx.globalAlpha = va;
        ctx.beginPath();
        if (ctx.roundRect) ctx.roundRect(-29, -30, 58, 42, 10); else ctx.rect(-29, -30, 58, 42);
        ctx.fillStyle = '#07060c'; ctx.fill();
        ctx.strokeStyle = '#000'; ctx.lineWidth = 2.6; ctx.stroke();
        ctx.save(); ctx.clip();
        ctx.fillStyle = 'rgba(255,190,60,.07)';                 // malla
        for (let yy = -28; yy < 12; yy += 3) for (let xx = -27; xx < 28; xx += 3) ctx.fillRect(xx, yy, 1.2, 1.2);
        const WV = {
          dead:  { amp: 0.14, fq: 0.7, sp: 3,  col: 'rgba(200,190,160,.75)', noise: 0.4 },
          angry: { amp: 2.1,  fq: 2.6, sp: 26, col: '#ff2244' },
          shock: { amp: 1.8,  fq: 1.5, sp: 20, col: '#ffd76a' },
          laugh: { amp: 1.25, fq: 1.7, sp: 15, col: AMB },
          hurt:  { amp: 1.3,  fq: 2.2, sp: 18, col: AMB, noise: 0.9 },
          wink:  { amp: 1.1,  fq: 1.2, sp: 12, col: AMB, winkL: 1 },
          smug:  { amp: 0.75, fq: 0.6, sp: 8,  col: AMB },
          taunt: { amp: 1.15, fq: 1.3, sp: 13, col: AMB },
        }[exprName] || { amp: 1, fq: 1, sp: 11, col: AMB };
        const amp = WV.amp * (blink ? 0.15 : 1) * (talking ? 1.25 : 1) * bootAmp;
        const wcol = WV.col;
        ctx.strokeStyle = wcol; ctx.lineWidth = 2; ctx.shadowColor = wcol; ctx.shadowBlur = 9;
        ctx.beginPath();                                        // pulso (ojos)
        for (let xx = -26; xx <= 26; xx += 1.5) {
          const g1 = Math.exp(-((xx + 13) * (xx + 13)) / 26);
          const g2 = Math.exp(-((xx - 13) * (xx - 13)) / 26);
          const sp = Math.sin(xx * 1.9 * WV.fq + k * WV.sp);
          const yy = -14 + (g1 * (WV.winkL ? 0.12 : 1) + g2) * sp * 7 * amp +
            (WV.noise ? Math.sin(xx * 7 + k * 40) * WV.noise : 0);
          if (xx === -26) ctx.moveTo(xx, yy); else ctx.lineTo(xx, yy);
        }
        ctx.stroke();
        const mo = visorMouth(exprName, talking, k);            // boca de puntos
        ctx.shadowBlur = 5; ctx.shadowColor = wcol; ctx.fillStyle = wcol;
        for (let r = 0; r < 4; r++) for (let c = 0; c < 7; c++) {
          if (!bootMouth || !mo(r, c)) continue;
          ctx.globalAlpha = va * (0.6 + 0.4 * Math.sin(k * 7 + c + r));
          ctx.beginPath(); ctx.arc((c - 3) * 3.6, -1 + r * 3.4, 1.25, 0, 6.283); ctx.fill();
        }
        ctx.globalAlpha = va;
        ctx.shadowBlur = 0;                                     // brillo del cristal
        ctx.fillStyle = 'rgba(255,255,255,.05)';
        ctx.beginPath(); ctx.moveTo(-29, -30); ctx.lineTo(6, -30); ctx.lineTo(-14, 12); ctx.lineTo(-29, 12);
        ctx.closePath(); ctx.fill();
        ctx.restore();
        if (dead) {
          ctx.strokeStyle = 'rgba(255,255,255,.5)'; ctx.lineWidth = 1.4;
          ctx.beginPath();
          ctx.moveTo(-16, -28); ctx.lineTo(-8, -14); ctx.lineTo(-14, -2); ctx.lineTo(-4, 10);
          ctx.moveTo(14, -24); ctx.lineTo(6, -8); ctx.lineTo(16, 4);
          ctx.stroke();
        }
        ctx.restore();
      }
      if (va > 0.5 && !eyesOnly) {                              // mentonera
        ctx.beginPath();
        if (ctx.roundRect) ctx.roundRect(-22, 10, 44, 14, 6); else ctx.rect(-22, 10, 44, 14);
        ctx.fillStyle = '#120d18'; ctx.fill();
        ctx.strokeStyle = '#000'; ctx.lineWidth = 2.2; ctx.stroke();
        ctx.save();
        ctx.strokeStyle = LINE; ctx.lineWidth = 1.6; ctx.shadowColor = LINE; ctx.shadowBlur = 6;
        ctx.beginPath(); ctx.moveTo(-14, 17); ctx.lineTo(14, 17); ctx.stroke();
        ctx.restore();
      }
      ctx.restore();
    }

    // v23 · modelo del clima: gafas, paraguas, bufanda, escafandra, hielo…
    if (WXC && WXC.prop && WXC.prop !== 'none' && !eyesOnly) nyxWeatherProp(ctx, o.weather, k, dead);

    ctx.restore();

    // ---------------- glitch de castigo ----------------
    if (exprName === 'angry' && !SET.reduce && full) {
      const gy = Math.floor((k * 110) % 44) - 22;
      try { ctx.drawImage(o.cv, 0, (cy + gy) * o.dpr, o.cv.width, 3 * o.dpr, 3, cy + gy, W - 6, 3); } catch (e) {}
    }
    // ---------------- v23 · el cielo de Nyx ----------------
    if (WXC) {
      if (WXC.tint && WXC.tint !== 'none') {          // tinte sólo sobre la figura
        ctx.save();
        ctx.globalCompositeOperation = 'source-atop';
        ctx.fillStyle = WXC.tint;
        ctx.fillRect(0, 0, W, H);
        ctx.restore();
      }
      if (WXC.air) nyxWeatherAir(ctx, WXC.air, k, W, H, o.seed);
    }
    // ---------------- viñeta ----------------
    const vg2 = ctx.createRadialGradient(cx, cy, (full ? 70 : 32) * sc, cx, cy, (full ? 150 : 60) * sc);
    vg2.addColorStop(0, 'rgba(0,0,0,0)'); vg2.addColorStop(1, 'rgba(3,1,6,0.3)');
    ctx.fillStyle = vg2; ctx.fillRect(0, 0, W, H);
  }


  window.NYXART = {
    mount: nyxMount, unmount: nyxUnmount, setState: nyxSetState,
    setWeather(id) { NYX.list.forEach((o) => { o.weather = id || null; }); },
    talk(expr, ms) { NYX.sayExpr = expr || 'taunt'; NYX.talkUntil = performance.now() + (ms || 2200); },
    EXPR: NYX_EXPR,
  };
})();
