// Plastilina: funde las piezas de un personaje en una sola piel redondeada que se dobla con sus huesos.
// Cada pieza es un volumen blando (su distancia a la superficie); se suman y se saca una malla continua de la suma.
// Script normal, no módulo. Lo usa taller/asset.js. Uso: const Pl = crearPlastilina(THREE)
globalThis.crearPlastilina = T => {
  const { sqrt, min, max, abs, exp, floor, ceil, hypot } = Math
  const une = (a, b, k) => { const h = max(k - abs(a - b), 0) / k; return min(a, b) - h * h * k * .25 }

  /** Apunta en una geometría qué volumen es y sigue sus movimientos, escalas incluidas. */
  function anotar(g, vol) {
    g.vol = vol; g.mat = new T.Matrix4()
    const mueve = g.applyMatrix4
    g.applyMatrix4 = function (m) { this.mat.premultiply(m); return mueve.call(this, m) }
    return g
  }

  // Anillos [y, radio x, radio z, desplazamiento z, desplazamiento x], unidos por una curva suave.
  function torneado(l) {
    const n = l.length, y = l.map(r => r[0]), alto = (y[n - 1] - y[0]) / 2, medio = (y[n - 1] + y[0]) / 2
    const canal = j => {
      const v = l.map(r => r[j] ?? 0), m = v.map((_, i) => { const a = max(0, i - 1), b = min(n - 1, i + 1); return (v[b] - v[a]) / max(1e-6, y[b] - y[a]) })
      return (i, t, h) => { const t2 = t * t, t3 = t2 * t, r = (2 * t3 - 3 * t2 + 1) * v[i] + (t3 - 2 * t2 + t) * h * m[i] + (3 * t2 - 2 * t3) * v[i + 1] + (t3 - t2) * h * m[i + 1]; return min(max(v[i], v[i + 1]), max(min(v[i], v[i + 1]), r)) }
    }
    const [rx, rz, dz, dx] = [1, 2, 3, 4].map(canal), ancho = max(...l.map(r => r[1])), fondo = max(...l.map(r => r[2]))
    const canto = min(alto, ancho, fondo) * .55
    return {
      medio: [ancho, alto, fondo], cajon: [[-1, 1].map(s => max(...l.map(r => s * (r[4] ?? 0) + r[1])) * s), [y[0], y[n - 1]], [-1, 1].map(s => max(...l.map(r => s * (r[3] ?? 0) + r[2])) * s)],
      d(px, py, pz) {
        const q = min(y[n - 1], max(y[0], py)); let i = 0; while (i < n - 2 && q > y[i + 1]) i++
        const h = max(1e-6, y[i + 1] - y[i]), t = (q - y[i]) / h, a = max(1e-4, rx(i, t, h)), b = max(1e-4, rz(i, t, h)), x = px - dx(i, t, h), z = pz - dz(i, t, h)
        const k0 = hypot(x / a, z / b), k1 = hypot(x / (a * a), z / (b * b)), c = min(canto, a, b)
        const dr = (k1 < 1e-6 ? -min(a, b) : k0 * (k0 - 1) / k1) + c, dy = abs(py - medio) - alto + c
        return min(max(dr, dy), 0) + hypot(max(dr, 0), max(dy, 0)) - c
      },
    }
  }
  function bloque(x, y, z, punta) {
    const c = min(x, y, z) * .6, m = max(1, punta)
    return {
      medio: [x, y, z], cajon: [[-x * m, x * m], [-y, y], [-z * m, z * m]],
      d(px, py, pz) {
        const k = 1 + (punta - 1) * min(1, max(0, py / y * .5 + .5)), a = abs(px) - max(c, x * k) + c, b = abs(py) - y + c, e = abs(pz) - max(c, z * k) + c
        return min(max(a, b, e), 0) + hypot(max(a, 0), max(b, 0), max(e, 0)) - c
      },
    }
  }
  const bola = (x, y, z, corta) => ({ medio: [x, y, z], cajon: [[-x, x], [-y, y], [-z, z]], d(a, b, c) { const k0 = hypot(a / x, b / y, c / z), k1 = hypot(a / x / x, b / y / y, c / z / z); const d = k1 < 1e-6 ? -min(x, y, z) : k0 * (k0 - 1) / k1; return corta ? max(d, -b) : d } })
  const aro = (R, r, sy) => ({ medio: [R + r, r * sy, R + r], cajon: [[-R - r, R + r], [-r * sy, r * sy], [-R - r, R + r]], d: (x, y, z) => hypot(hypot(x, z) - R, y / sy) - r })
  function volumen(v, [x, y, z]) {
    return v.tipo === 'anillos' ? torneado(v.l.map(r => [r[0] * y, r[1] * x, r[2] * z, (r[3] ?? 0) * z, (r[4] ?? 0) * x]))
      : v.tipo === 'caja' ? bloque(v.x / 2 * x, v.y / 2 * y, v.z / 2 * z, v.punta) : v.tipo === 'aro' ? aro(.4 * (x + z) / 2, .1 * (x + z) / 2, 2 * y / (x + z)) : bola(v.r * x, v.r * y, v.r * z, v.corta)
  }

  // Un volumen colocado en el mundo: su distancia en cualquier punto y la caja que lo contiene.
  function colocar(g, matriz) {
    const e = new T.Matrix4().multiplyMatrices(matriz, g.mat).elements, s = [0, 4, 8].map(i => max(1e-5, hypot(e[i], e[i + 1], e[i + 2])))
    const u = [0, 4, 8].map((i, j) => [e[i] / s[j], e[i + 1] / s[j], e[i + 2] / s[j]]), v = volumen(g.vol, s), lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9]
    for (const a of v.cajon[0]) for (const b of v.cajon[1]) for (const c of v.cajon[2]) for (let i = 0; i < 3; i++) { const w = e[12 + i] + u[0][i] * a + u[1][i] * b + u[2][i] * c; lo[i] = min(lo[i], w); hi[i] = max(hi[i], w) }
    const [a, b, c] = u, ox = e[12], oy = e[13], oz = e[14]
    return { lo, hi, medio: v.medio, engorda: 0, d(x, y, z) { x -= ox; y -= oy; z -= oz; return v.d(x * a[0] + y * a[1] + z * a[2], x * b[0] + y * b[1] + z * b[2], x * c[0] + y * c[1] + z * c[2]) - this.engorda } }
  }

  /** Malla de una suma de volúmenes. Dentro de un mismo color se funden mucho (`k1`); entre colores, menos (`k2`). */
  function tallar(vols, lado, k1, k2) {
    const borde = lado * 2.5, lo = [0, 1, 2].map(i => min(...vols.map(v => v.lo[i] - v.engorda)) - borde), hi = [0, 1, 2].map(i => max(...vols.map(v => v.hi[i] + v.engorda)) + borde)
    const [nx, ny, nz] = lo.map((v, i) => ceil((hi[i] - v) / lado) + 1), A = nx, B = nx * ny, F = new Float32Array(B * nz).fill(1), grupos = Map.groupBy ? Map.groupBy(vols, v => v.color) : vols.reduce((m, v) => m.set(v.color, [...(m.get(v.color) ?? []), v]), new Map())
    for (const l of grupos.values()) {
      const G = grupos.size > 1 ? new Float32Array(F.length).fill(1) : F
      for (const v of l) {
        const m = max(k1, k2) + lado * 2 + v.engorda, a = v.lo.map((x, i) => max(0, floor((x - m - lo[i]) / lado))), b = v.hi.map((x, i) => min([nx, ny, nz][i] - 1, ceil((x + m - lo[i]) / lado)))
        for (let z = a[2]; z <= b[2]; z++) for (let y = a[1]; y <= b[1]; y++) for (let x = a[0], i = x + y * A + z * B; x <= b[0]; x++, i++) G[i] = une(G[i], v.d(lo[0] + x * lado, lo[1] + y * lado, lo[2] + z * lado), k1)
      }
      if (G !== F) for (let i = 0; i < F.length; i++) if (G[i] < 1) F[i] = une(F[i], G[i], k2)
    }
    // Un punto por cada cubo que cruza la superficie, y una cara por cada arista que la cruza.
    const punto = new Int32Array(F.length).fill(-1), pos = [], caras = [], esq = [0, 1, A, A + 1, B, B + 1, A + B, A + B + 1]
    for (let z = 0; z < nz - 1; z++) for (let y = 0; y < ny - 1; y++) for (let x = 0; x < nx - 1; x++) {
      const i = x + y * A + z * B; let dentro = 0; for (let c = 0; c < 8; c++) if (F[i + esq[c]] < 0) dentro++
      if (!dentro || dentro === 8) continue
      let sx = 0, sy = 0, sz = 0, n = 0
      for (let c = 0; c < 8; c++) for (const bit of [1, 2, 4]) if (!(c & bit)) { const a = F[i + esq[c]], b = F[i + esq[c | bit]]; if (a < 0 !== b < 0) { const t = a / (a - b); sx += (c & 1) + (bit === 1 ? t : 0); sy += (c >> 1 & 1) + (bit === 2 ? t : 0); sz += (c >> 2 & 1) + (bit === 4 ? t : 0); n++ } }
      punto[i] = pos.length / 3; pos.push(lo[0] + (x + sx / n) * lado, lo[1] + (y + sy / n) * lado, lo[2] + (z + sz / n) * lado)
    }
    for (let z = 1; z < nz - 1; z++) for (let y = 1; y < ny - 1; y++) for (let x = 1; x < nx - 1; x++) {
      const i = x + y * A + z * B, d = F[i] < 0
      for (const [paso, u, v] of [[1, A, B], [A, B, 1], [B, 1, A]]) if (d !== F[i + paso] < 0) {
        const a = punto[i - u - v], b = punto[i - v], c = punto[i], e = punto[i - u]
        caras.push(...(d ? [a, b, c, a, c, e] : [a, c, b, a, e, c]))
      }
    }
    return { pos, caras }
  }

  /** `piezas`: [{ g, color, hueso, zona, junto, suelto, mezcla }], con los huesos ya en la postura de reposo. `junta` son los colores que siempre se funden.
      Cada zona es una malla con su grano: la cabeza, las manos y los pies lo llevan más fino. */
  const ZONAS = { cuerpo: [1 / 92, .028, .007], cabeza: [1 / 125, .011, .005], coleta: [1 / 90, .016, .006], mano: [1 / 240, .0045, .003], pie: [1 / 110, .013, .005] }
  function modelar(piezas, huesos, alto, junta) {
    const nombres = Object.keys(huesos), pos = [], nor = [], col = [], hue = [], pes = [], ind = [], zonas = new Map(), sueltas = new Map()
    const zonaDe = p => p.zona ?? (/^cabeza/.test(p.hueso) ? 'cabeza' : /^mano/.test(p.hueso) ? 'objeto' + p.hueso.at(-1) : 'cuerpo'), medidas = z => ZONAS[z] ?? ZONAS[z.replace(/[DI]$/, '')] ?? ZONAS.cuerpo
    piezas.forEach((p, i) => {
      if (p.corta) p.g.vol.corta = true
      const v = Object.assign(colocar(p.g, huesos[p.hueso].matrixWorld), { color: p.color, hueso: nombres.indexOf(p.hueso), rgb: new T.Color(p.color), mezcla: p.mezcla && { ...p.mezcla, con: nombres.indexOf(p.mezcla.con) } }), z = zonaDe(p), lado = alto * medidas(z)[0]
      const menudo = p.suelto || p.junto || p.pieza && max(...v.medio) < alto * .04 || !junta.has(p.color) && min(...v.medio) < lado && max(...v.medio) < lado * 7, m = menudo ? sueltas : zonas, k = menudo ? p.junto ?? i : z
      m.set(k, [...(m.get(k) ?? []), v])
    })
    function sumar(l, paso, k1, k2, roce) {
      const m = tallar(l, paso, k1, k2), base = pos.length / 3, n = m.pos.length / 3, ds = new Float32Array(l.length)
      for (let i = 0; i < n; i++) {
        const x = m.pos[i * 3], y = m.pos[i * 3 + 1], z = m.pos[i * 3 + 2], peso = {}, c = [0, 0, 0]; let cerca = 1e9, suma = 0
        l.forEach((v, j) => { ds[j] = v.d(x, y, z); cerca = min(cerca, ds[j]) })
        l.forEach((v, j) => {
          const w = exp((cerca - ds[j]) / (paso * .5)), h = exp((cerca - ds[j]) / roce), da = (b, k) => { if (k > .02) peso[b] = max(peso[b] ?? 0, k) }
          c[0] += v.rgb.r * w; c[1] += v.rgb.g * w; c[2] += v.rgb.b * w; suma += w
          if (v.mezcla) { let k = min(1, max(0, (y - v.mezcla.de) / (v.mezcla.a - v.mezcla.de))); k = k * k * (3 - 2 * k); da(v.hueso, h * (1 - k)); da(v.mezcla.con, h * k) } else da(v.hueso, h)
        })
        const cuatro = Object.entries(peso).sort((a, b) => b[1] - a[1]).slice(0, 4), t = cuatro.reduce((s, q) => s + q[1], 0)
        for (let j = 0; j < 4; j++) { hue.push(+(cuatro[j]?.[0] ?? 0)); pes.push((cuatro[j]?.[1] ?? 0) / t) }
        pos.push(x, y, z); col.push(...c.map(v => v / suma))
      }
      // La luz resbala por la superficie: cada punto promedia las caras que lo tocan y las de sus vecinos.
      const N = new Float32Array(n * 3), f = m.caras, P = m.pos
      for (let i = 0; i < f.length; i += 3) {
        const a = f[i] * 3, b = f[i + 1] * 3, c = f[i + 2] * 3, ux = P[b] - P[a], uy = P[b + 1] - P[a + 1], uz = P[b + 2] - P[a + 2], vx = P[c] - P[a], vy = P[c + 1] - P[a + 1], vz = P[c + 2] - P[a + 2]
        const w = [uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx]; for (const q of [a, b, c]) for (let j = 0; j < 3; j++) N[q + j] += w[j]
        ind.push(base + f[i], base + f[i + 1], base + f[i + 2])
      }
      const S = N.slice(); for (let i = 0; i < f.length; i += 3) for (let a = 0; a < 3; a++) for (let j = 0; j < 3; j++) S[f[i + a] * 3 + j] += (N[f[i + (a + 1) % 3] * 3 + j] + N[f[i + (a + 2) % 3] * 3 + j]) * .25
      for (let i = 0; i < n; i++) { const q = hypot(S[i * 3], S[i * 3 + 1], S[i * 3 + 2]) || 1; nor.push(S[i * 3] / q, S[i * 3 + 1] / q, S[i * 3 + 2] / q) }
    }
    for (const [z, l] of zonas) {
      const [g, k1, k2] = medidas(z), lado = alto * g
      // Lo que sería más fino que el grano de la malla se engorda: en plastilina no hay láminas.
      for (const v of l) v.engorda = max(0, lado * 1.15 - min(...v.medio))
      sumar(l, lado, alto * k1, alto * k2, lado * 1.6)
    }
    for (const l of sueltas.values()) { const ancho = max(...l.map(v => max(...v.medio))), paso = max(alto / 700, ancho / 6); for (const v of l) v.engorda = max(0, paso * .9 - min(...v.medio)); sumar(l, paso, paso, paso, l.some(v => v.hueso !== l[0].hueso) ? ancho * .5 : paso) }
    return geometria({ pos, nor, col, hue, pes, ind })
  }
  function geometria({ pos, nor, col, hue, pes, ind }) {
    const g = new T.BufferGeometry(), pon = (n, v, t) => g.setAttribute(n, new T.Float32BufferAttribute(v, t))
    pon('position', pos, 3); pon('normal', nor, 3); pon('color', col, 3); pon('skinWeight', pes, 4)
    g.setAttribute('skinIndex', new T.Uint16BufferAttribute(hue, 4)); g.setIndex(ind); return g
  }
  /** Piezas redondeadas, en el espacio de su hueso y sin peso: para lo que brilla. */
  function redondear(piezas, alto) {
    const g = modelar(piezas.map(p => ({ ...p, hueso: 'x', junto: 'x' })), { x: { matrixWorld: new T.Matrix4() } }, alto, new Set())
    g.deleteAttribute('skinIndex'); g.deleteAttribute('skinWeight'); return g
  }
  /** Suma a una geometría ya hecha las piezas de plastilina de otra, con los mismos huesos. */
  function unir(m, g) {
    const base = m.pos.length / 3, lista = (a, b) => { const r = Array.from(a); for (const v of b) r.push(v); return r }, de = n => g.getAttribute(n).array
    return geometria({ pos: lista(m.pos, de('position')), nor: lista(m.nor, de('normal')), col: lista(m.col, de('color')), hue: lista(m.hue, de('skinIndex')), pes: lista(m.pes, de('skinWeight')), ind: lista(m.ind, Array.from(g.index.array, i => i + base)) })
  }
  return { anotar, modelar, redondear, unir }
}
