// Personas con anatomía real: un cuerpo humano que se deforma por edad, sexo, peso, músculo y rasgos, con los huesos y las animaciones de persona.js.
// La ropa y el pelo salen de su propia superficie, así que siempre le quedan bien. El detalle va pintado en los vértices.
// Script normal, no módulo. Lo usa taller/asset.js. Los datos, en humano-datos.js. Medidas: decímetros del cuerpo base; k los pasa a metros.
globalThis.crearHumano = (T, { anillos, caja, bola }) => {
  const { sin, cos, PI, max, min, abs, sqrt, exp, floor, hypot, atan2 } = Math
  const LADOS = [['D', -1], ['I', 1]], V3 = (...a) => new T.Vector3(...a)
  const suave = (a, b, x) => { const t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t) }, mezcla = (a, b, t) => a + (b - a) * t
  const tabla = (l, x) => { let i = 0; while (i < l.length - 2 && x > l[i + 1][0]) i++; return mezcla(l[i][1], l[i + 1][1], min(1, max(0, (x - l[i][0]) / (l[i + 1][0] - l[i][0])))) }
  const azar = (x, y, z) => { const n = sin(x * 127.1 + y * 311.7 + z * 74.7) * 43758.5453; return n - floor(n) }
  function ruido(x, y, z) {
    const i = floor(x), j = floor(y), l = floor(z), s = v => v * v * (3 - 2 * v), u = s(x - i), v = s(y - j), w = s(z - l)
    const cara = d => mezcla(mezcla(azar(i, j, l + d), azar(i + 1, j, l + d), u), mezcla(azar(i, j + 1, l + d), azar(i + 1, j + 1, l + d), u), v)
    return mezcla(cara(0), cara(1), w)
  }

  // ───────── Datos
  let D
  function datos() {
    if (D) return D
    const d = globalThis.HUMANO_DATOS; if (!d) throw new Error('Falta cargar taller/humano-datos.js antes que asset.js')
    const s = atob(d.blob), b = new Uint8Array(s.length); for (let i = 0; i < s.length; i++) b[i] = s.charCodeAt(i)
    const de = (A, o, n) => new A(b.buffer, o, n), caras = {}, formas = {}
    for (const [n, [o, c]] of Object.entries(d.caras)) { const q = de(Uint16Array, o, c * 4); caras[n] = Array.from({ length: c }, (_, i) => [...q.subarray(i * 4, i * 4 + 4)]) }
    for (const [n, [o, p, c, k]] of Object.entries(d.formas)) formas[n] = { ix: de(Uint16Array, o, c), v: de(Int16Array, p, c * 3), c, k }
    return D = { ...d, caras, formas, base: de(Int16Array, d.base[0], d.total * 3), kb: d.base[1], hi: de(Uint8Array, d.pesos[0], d.n * 4), hp: de(Uint8Array, d.pesos[1], d.n * 4) }
  }

  // ───────── Forma del cuerpo
  const ROSTROS = { ovalado: 'head-oval', redondo: 'head-round', cuadrado: 'head-square', triangular: 'head-triangular', alargado: 'head-rectangular', diamante: 'head-diamond' }
  function forma(c) {
    const d = datos(), P = Float32Array.from(d.base, v => v * d.kb)
    const suma = (n, w) => { const f = d.formas[n]; if (!f || !w) return; for (let i = 0; i < f.c; i++) for (let j = 0; j < 3; j++) P[f.ix[i] * 3 + j] += f.v[i * 3 + j] * f.k * w }
    const par = (n, v) => suma(`${n}-${v < 0 ? 'decr' : 'incr'}`, abs(v))
    const e = c.edad, edades = { nino: e < 25 ? min(1, (25 - e) / 13) : 0, viejo: max(0, min(1, (e - 25) / 60)) }; edades.joven = 1 - edades.nino - edades.viejo
    const g = c.peso * 2 - 1, m0 = c.musculo * 2 - 1, m = m0 < .3 ? max(-1, m0 - max(0, g) * .8) : m0 // el peso sin músculo es el que engorda
    const mus = { flojo: max(0, -m), medio: 1 - abs(m), fuerte: max(0, m) }, pes = { delgado: max(0, -g), normal: 1 - abs(g), grueso: max(0, g) }
    for (const [s, ws] of [['M', 1 - c.sexo], ['H', c.sexo]]) for (const [ed, we] of Object.entries(edades)) {
      const w = ws * we, n = `-${s}-${ed}`; if (!w) continue
      suma(c.origen + n, w); for (const a in mus) for (const b in pes) suma(`${a}-${b}${n}`, w * mus[a] * pes[b])
    }
    suma(ROSTROS[c.rostro], .6)
    par('head-fat', min(1, max(-1, g * .5))); suma('head-age-incr', max(0, (e - 45) / 60)); suma('eye-bag-incr', max(0, min(.8, (e - 35) / 50))); suma('neck-double-incr', max(0, g - .2) * .8)
    par('torso-scale-horiz', c.ancho - 1); par('hip-scale-horiz', (c.ancho - 1) * .5); suma('stomach-pregnant-incr', c.barriga * .75); suma('stomach-tone-decr', c.barriga * .6)
    par('nose-scale-horiz', (c.nariz - 1) * .8); par('nose-scale-depth', (c.nariz - 1) * .7); par('nose-scale-vert', (c.nariz - 1) * .4); par('nose-hump', c.perfil)
    par('eye-scale', (c.ojos - 1) * 1.2); par('chin-width', c.mandibula); par('chin-bones', c.mandibula * .6); par('chin-prominent', c.mandibula * .3); par('cheek-bones', c.pomulos * .6); par('cheek-volume', -c.pomulos * .3)
    par('mouth-upperlip-volume', c.labios); par('mouth-lowerlip-volume', c.labios)
    return P
  }

  // ───────── Mallas: { p: [x,y,z,…], w: pesos por hueso, q: caras de cuatro lados }
  function sacar(P, W, nb, caras, cabe) {
    const q = [], p = [], w = [], nuevo = new Map(), de = []
    for (const f of caras) {
      const c = [0, 1, 2].map(j => (P[f[0] * 3 + j] + P[f[1] * 3 + j] + P[f[2] * 3 + j] + P[f[3] * 3 + j]) / 4); if (!cabe(c, f[0])) continue
      q.push(f.map(i => { if (!nuevo.has(i)) { nuevo.set(i, de.length); de.push(i); p.push(P[i * 3], P[i * 3 + 1], P[i * 3 + 2]); for (let b = 0; b < nb; b++) w.push(W[i * nb + b]) } return nuevo.get(i) }))
    }
    return { p, w, q, nb }
  }
  const unicos = f => f[2] === f[3] ? [f[0], f[1], f[2]] : f
  function aristas(m) {
    const E = new Map(); m.q.forEach((f, k) => { const u = unicos(f); u.forEach((a, i) => { const b = u[(i + 1) % u.length], n = a < b ? a * 1e6 + b : b * 1e6 + a; const e = E.get(n); e ? e.f.push(k) : E.set(n, { a, b, f: [k] }) }) }); return E
  }
  /** Una vuelta de subdivisión de Catmull-Clark: más vértices y formas más lisas. */
  function dividir(m) {
    const n = m.p.length / 3, nb = m.nb, E = aristas(m), p = [], w = []
    const media = (A, t, ix) => { const s = Array(t).fill(0); for (const i of ix) for (let j = 0; j < t; j++) s[j] += A[i * t + j] / ix.length; return s }
    const C = m.q.map(f => media(m.p, 3, unicos(f))), F = Array.from({ length: n }, () => []), R = Array.from({ length: n }, () => []), B = Array.from({ length: n }, () => [])
    m.q.forEach((f, k) => unicos(f).forEach(i => F[i].push(k)))
    for (const e of E.values()) { const c = [0, 1, 2].map(j => (m.p[e.a * 3 + j] + m.p[e.b * 3 + j]) / 2); e.c = c; for (const [i, o] of [[e.a, e.b], [e.b, e.a]]) { R[i].push(c); if (e.f.length === 1) B[i].push(o) } }
    for (let i = 0; i < n; i++) for (let j = 0; j < 3; j++) {
      const v = m.p[i * 3 + j], t = F[i].length
      p.push(B[i].length >= 2 ? v * .75 + (m.p[B[i][0] * 3 + j] + m.p[B[i][1] * 3 + j]) / 8 : t < 3 ? v : (F[i].reduce((s, k) => s + C[k][j], 0) / t + 2 * R[i].reduce((s, c) => s + c[j], 0) / R[i].length + (t - 3) * v) / t)
    }
    for (const v of m.w) w.push(v)
    let sig = n
    for (const e of E.values()) { e.i = sig++; p.push(...(e.f.length === 1 ? e.c : e.c.map((v, j) => (v * 2 + C[e.f[0]][j] + C[e.f[1]][j]) / 4))); w.push(...media(m.w, nb, [e.a, e.b])) }
    const q = []
    m.q.forEach((f, k) => { const u = unicos(f), c = sig++; p.push(...C[k]); w.push(...media(m.w, nb, u)); const ar = u.map((a, i) => { const b = u[(i + 1) % u.length]; return E.get(a < b ? a * 1e6 + b : b * 1e6 + a).i }); u.forEach((a, i) => q.push([a, ar[i], c, ar[(i + u.length - 1) % u.length]])) })
    return { p, w, q, nb }
  }
  function normales(m) {
    const N = new Float32Array(m.p.length), P = m.p
    for (const [a, b, c, d] of m.q) {
      const x = [0, 1, 2].map(j => P[c * 3 + j] - P[a * 3 + j]), y = [0, 1, 2].map(j => P[d * 3 + j] - P[b * 3 + j]), z = c === d ? [0, 1, 2].map(j => P[b * 3 + j] - P[a * 3 + j]) : null, [u, v] = z ? [z, x] : [x, y]
      const n = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]]; for (const i of new Set([a, b, c, d])) for (let j = 0; j < 3; j++) N[i * 3 + j] += n[j]
    }
    for (let i = 0; i < N.length; i += 3) { const l = hypot(N[i], N[i + 1], N[i + 2]) || 1; N[i] /= l; N[i + 1] /= l; N[i + 2] /= l }
    return N
  }
  /** Separa la superficie hacia fuera, lo que diga `cuanto(x, y, z, i)`. */
  function inflar(m, cuanto) { const N = normales(m); for (let i = 0; i < m.p.length; i += 3) { const g = typeof cuanto === 'number' ? cuanto : cuanto(m.p[i], m.p[i + 1], m.p[i + 2], i / 3); for (let j = 0; j < 3; j++) m.p[i + j] += N[i + j] * g } return m }
  /** Alisa: la tela no marca músculos ni dedos. Los bordes solo se alisan a lo largo de sí mismos, para que cuello y puños no salgan dentados. */
  function alisar(m, veces) {
    const E = [...aristas(m).values()], n = m.p.length / 3, borde = new Uint8Array(n); for (const e of E) if (e.f.length === 1) borde[e.a] = borde[e.b] = 1
    for (let v = 0; v < veces; v++) { const s = new Float32Array(n * 3), c = new Float32Array(n); for (const { a, b, f } of E) { if (f.length > 1 && (borde[a] || borde[b])) { if (!borde[a]) { c[a]++; for (let j = 0; j < 3; j++) s[a * 3 + j] += m.p[b * 3 + j] } if (!borde[b]) { c[b]++; for (let j = 0; j < 3; j++) s[b * 3 + j] += m.p[a * 3 + j] } continue } c[a]++; c[b]++; for (let j = 0; j < 3; j++) { s[a * 3 + j] += m.p[b * 3 + j]; s[b * 3 + j] += m.p[a * 3 + j] } } for (let i = 0; i < n; i++) if (c[i]) for (let j = 0; j < 3; j++) m.p[i * 3 + j] = mezcla(m.p[i * 3 + j], s[i * 3 + j] / c[i], .55) }
    return m
  }
  const dosCaras = m => { const n = m.p.length / 3, N = normales(m); return { nb: m.nb, p: [...m.p, ...m.p.map((v, i) => v - N[i] * .06)], w: [...m.w, ...m.w], q: [...m.q, ...m.q.map(([a, b, c, d]) => [d + n, c + n, b + n, a + n])] } }

  // ───────── Lo que se pinta: cada función devuelve cuánto se multiplica el color, por canal
  const T3 = (v, k) => [1 - v * (1 - k[0]), 1 - v * (1 - k[1]), 1 - v * (1 - k[2])], por = (...l) => l.reduce((a, b) => a.map((v, i) => v * b[i])), gota = (x, y, a, b) => exp(-(x * x) / (a * a) - (y * y) / (b * b))
  const tela = (x, y, z) => { const pl = 1 - abs(ruido(x * 1.25 + y * .3, y * .6 - abs(x) * .7, z * 1.25) * 2 - 1), k = (1 - .3 * pl ** 5) * (.76 + .4 * ruido(x * 1.6, y * .5, z * 1.6)) * (.9 + .16 * ruido(x * .4, y * .4, z * .4)); return [k, k, k] }
  const cuero = (x, y, z) => { const k = .68 + .6 * ruido(x * 2.2, y * 2.2, z * 2.2); return [k, k * .97, k * .93] }
  const hebra = (a, y) => .32 + 1.3 * (ruido(a * 9, y * .7, 3) * .6 + ruido(a * 25, y * 1.1, 9) * .4)

  function construir(r, M) {
    const c = r.cuerpo, q = r.colores, d = datos(), P = forma(c), J = n => { const i = d.puntos[n] * 3; return V3(P[i], P[i + 1], P[i + 2]) }, col = x => { const t = new T.Color(x); return [t.r, t.g, t.b] }, tono = (x, f) => '#' + new T.Color(x).multiplyScalar(f).getHexString()

    // ── Esqueleto. En el cuerpo base los brazos van abiertos; en reposo, todos los huesos miran abajo y al frente, como en persona.js.
    const cad = J('upper-legD').add(J('upper-legI')).multiplyScalar(.5), at = { raiz: [V3(), new T.Quaternion()] }
    const marco = (dir, z) => { const Y = dir.clone().normalize().negate(), Z = z.clone().addScaledVector(Y, -z.dot(Y)).normalize(), X = V3().crossVectors(Y, Z); return new T.Quaternion().setFromRotationMatrix(new T.Matrix4().makeBasis(X, Y, Z)) }
    const Lm = J('upper-legI').distanceTo(J('kneeI')), Le = J('kneeI').distanceTo(J('ankleI')), tob = J('ankleI').y - J('ground').y, alza = Lm + Le + tob
    let techo = -99; for (const f of d.caras.cuerpo) for (const i of f) techo = max(techo, P[i * 3 + 1])
    const k = r.alto / (alza + techo - cad.y) // de decímetros del cuerpo base a metros de este personaje
    const pon = (n, padre, pos, giro = new T.Quaternion()) => {
      at[n] = [pos, giro]; const [pp, pg] = padre === 'raiz' ? [V3(0, cad.y - alza, cad.z), new T.Quaternion()] : at[padre], v = pos.clone().sub(pp).applyQuaternion(pg.clone().invert()).multiplyScalar(k)
      M.hueso(n, padre, v.x, v.y, v.z); M.postura[n] = pg.clone().invert().multiply(giro)
    }
    M.postura = {}; M.hueso('raiz')
    pon('cadera', 'raiz', cad); pon('torso', 'cadera', J('spine-4').lerp(cad, .4)); pon('pecho', 'torso', J('spine-2')); pon('cuello', 'pecho', J('neck').lerp(J('spine-1'), .25)); pon('cabeza', 'cuello', J('head'))
    for (const [s, l] of LADOS) {
      const ho = J('shoulder' + s), co = J('elbow' + s), ma = J('hand' + s), n1 = J('finger-3-1' + s), sup = co.clone().sub(ho), inf = ma.clone().sub(co)
      const g1 = marco(sup, inf), X = V3(1, 0, 0).applyQuaternion(g1), Y2 = inf.clone().normalize().negate(), g2 = marco(inf, V3().crossVectors(X, Y2)), g3 = marco(n1.clone().sub(ma), J('finger-2-1' + s).sub(J('finger-5-1' + s)))
      pon('hombro' + s, 'pecho', J('clavicle' + s).setX(l * .4)); pon('brazo' + s, 'hombro' + s, ho, g1); pon('antebrazo' + s, 'brazo' + s, co, g2); pon('mano' + s, 'antebrazo' + s, ma, g3)
      pon('indice' + s, 'mano' + s, J('finger-2-1' + s), g3); pon('dedos' + s, 'mano' + s, J('finger-3-1' + s).lerp(J('finger-4-1' + s), .5), g3); pon('pulgar' + s, 'mano' + s, J('finger-1-1' + s), g3)
      const ca = J('upper-leg' + s), ro = J('knee' + s), to = J('ankle' + s), Z = V3(0, 0, 1); pon('pierna' + s, 'cadera', ca, marco(ro.clone().sub(ca), Z)); pon('espinilla' + s, 'pierna' + s, ro, marco(to.clone().sub(ro), Z)); pon('pie' + s, 'espinilla' + s, to)
      const oj = J('eye' + s); pon('ojo' + s, 'cabeza', oj); pon('parpado' + s, 'cabeza', oj.clone()); pon('ceja' + s, 'cabeza', J('ceja' + s))
    }
    const e = c.encorvado, giros = { torso: [e * .25, 0, 0], pecho: [e * .3, 0, 0], cuello: [e * .1, 0, 0], cabeza: [-e * .5, 0, 0] }; for (const [s, l] of LADOS) giros['brazo' + s] = [-e * .3, 0, l * .18]
    for (const n in giros) M.huesos[n].userData.rot = giros[n]
    const oj = J('eyeI'), la = J('labioAlto'), lb = J('labioBajo'), yb = (la.y + lb.y) / 2, me = J('jaw'), nu = J('head'), alto = techo - me.y, bocaX = J('comisuraI').x + .09
    pon('boca', 'cabeza', V3(0, mezcla(yb, oj.y, .35), nu.z + .45)); for (const [s, l] of LADOS) pon('comisura' + s, 'cabeza', V3(l * bocaX, yb, J('comisuraI').z))

    // ── Pesos por vértice, con las comisuras repartidas por cercanía
    const nombres = Object.keys(M.huesos), nb = nombres.length, W = new Float32Array(d.n * nb)
    for (let i = 0; i < d.n; i++) {
      for (let j = 0; j < 4; j++) if (d.hp[i * 4 + j]) W[i * nb + nombres.indexOf(d.huesos[d.hi[i * 4 + j]])] += d.hp[i * 4 + j] / 255
      const x = P[i * 3], y = P[i * 3 + 1], z = P[i * 3 + 2], s = x < 0 ? 'D' : 'I', co = at['comisura' + s][0], w = z > co.z - .5 && y > 6 ? .8 * exp(-((x - co.x) ** 2 + (y - co.y) ** 2 + (z - co.z) ** 2) / .04) : 0
      if (w > .01) { for (let b = 0; b < nb; b++) W[i * nb + b] *= 1 - w; W[i * nb + nombres.indexOf('comisura' + s)] += w }
    }
    // Dónde cae un punto: a lo largo del brazo (0 hombro, 1 codo, 2 muñeca) o de la pierna (0 cadera, 1 rodilla, 2 tobillo).
    const idx = l => l.flatMap(n => ['D', 'I'].map(s => nombres.indexOf(n + s))), BR = idx(['brazo', 'antebrazo', 'mano', 'indice', 'dedos', 'pulgar']), MA = idx(['mano', 'indice', 'dedos', 'pulgar']), PI_ = idx(['pierna', 'espinilla', 'pie'])
    const peso = (i, l) => l.reduce((s, b) => s + W[i * nb + b], 0)
    const tramo = (p, a, b, f) => { const u = f.clone().sub(b), v = b.clone().sub(a), t2 = p.clone().sub(b).dot(u) / u.lengthSq(), t1 = p.clone().sub(a).dot(v) / v.lengthSq(); return t2 > 0 ? 1 + t2 : min(1, t1) }
    const enBrazo = ([x, y, z], i) => peso(i, BR) < .5 ? -1 : peso(i, MA) > .85 ? 3 : tramo(V3(x, y, z), J('shoulder' + (x < 0 ? 'D' : 'I')), J('elbow' + (x < 0 ? 'D' : 'I')), J('hand' + (x < 0 ? 'D' : 'I')))
    const enPierna = ([x, y, z], i) => { const s = x < 0 ? 'D' : 'I', a = J('ankle' + s); if (y < a.y + .15) return 2 + max(0, a.y - y); return peso(i, PI_) < .4 && y > cad.y - .6 ? -1 : tramo(V3(x, y, z), J('upper-leg' + s), J('knee' + s), a) }

    // ── Montaje de la malla final
    const S = { pos: [], nor: [], col: [], hue: [], pes: [], ind: [] }
    function echar(m, pinta) {
      const N = normales(m), base = S.pos.length / 3
      for (let i = 0; i < m.p.length / 3; i++) {
        const x = m.p[i * 3], y = m.p[i * 3 + 1], z = m.p[i * 3 + 2]; S.pos.push(x * k, (y - cad.y + alza) * k, (z - cad.z) * k); S.nor.push(N[i * 3], N[i * 3 + 1], N[i * 3 + 2]); S.col.push(...pinta(x, y, z, i, N).map(v => min(1, max(0, v))))
        const l = []; for (let b = 0; b < nb; b++) if (m.w[i * nb + b] > .004) l.push([b, m.w[i * nb + b]]); l.sort((a, b) => b[1] - a[1]); const t = l.slice(0, 4).reduce((s, v) => s + v[1], 0) || 1
        for (let j = 0; j < 4; j++) { S.hue.push(l[j]?.[0] ?? 0); S.pes.push((l[j]?.[1] ?? 0) / t) }
      }
      for (const [a, b, c2, d2] of m.q) { S.ind.push(base + a, base + b, base + c2); if (d2 !== c2) S.ind.push(base + a, base + c2, base + d2) }
      return m
    }
    // Una pieza suelta de plastilina, colocada en decímetros del cuerpo base.
    const pega = (hueso, g, color, p, rot = [0, 0, 0], esc = [1, 1, 1], extra) => { const v = p.clone().sub(at[hueso][0]).applyQuaternion(at[hueso][1].clone().invert()).multiplyScalar(k); M.pon(hueso, g, color, [v.x, v.y, v.z], rot, esc.map(x => x * k), false, { suelto: true, ...extra }) }

    // ── Piel: cabeza, cuello y manos, y lo que la ropa deje al aire
    const largoFalda = c.arriba === 'abrigo' ? 1.12 : c.arriba === 'tunica' ? 1.8 : c.arriba === 'vestido' ? 1 : c.abajo === 'falda' ? .92 : 0, aire = c.arriba === 'vestido' || c.abajo === 'falda' && !largoFalda || c.abajo === 'falda' && c.arriba !== 'abrigo' && c.arriba !== 'tunica'
    const botas = c.calzado === 'botas', descalzo = c.calzado === 'descalzo', yCuello = J('neck').y
    const piel = sacar(P, W, nb, d.caras.cuerpo, (v, i) => { const b = enBrazo(v, i); if (b >= 0) return b > 1.86; if (v[1] > yCuello - .75 && abs(v[0]) < .95) return true; const l = enPierna(v, i); return l >= 2 ? descalzo : l > .6 && (aire || c.abajo === 'corto') })

    let ax = 0, zd = -9, zt = 9; for (const f of d.caras.cuerpo) { const i = f[0] * 3; if (P[i + 1] > oj.y + .4) { ax = max(ax, abs(P[i])); zd = max(zd, P[i + 2]); zt = min(zt, P[i + 2]) } }
    // Pelo y barba: la propia piel de la cabeza, separada hacia fuera y pintada a mechones.
    const cz = nu.z, cubre = c.sombrero !== 'ninguno', ang = (x, z) => atan2(abs(x), z - cz) * 180 / PI, frente = techo - oj.y
    const linea = [[0, oj.y + frente * .6], [34, oj.y + frente * .56], [48, oj.y + frente * .36], [60, oj.y + .16], [74, oj.y - .22], [88, oj.y - .2], [100, oj.y - .1], [118, oj.y - .45], [180, me.y + .1]]
    const yn = mezcla(oj.y, yb, .66), cuantoPelo = (x, y, z) => { if (c.pelo === 'calvo' || y < me.y - .2) return 0; const a = ang(x, z); let yl = tabla(linea, a); if (c.flequillo) yl = min(yl, a < 50 ? oj.y + .36 : yl); return suave(-.05, .07, y - yl + (ruido(x * 7, 1, z * 7) - .5) * .1) }
    const oreja = (x, y, z) => suave(ax * .98, ax * 1.05, abs(x)) * suave(oj.y - .75, oj.y - .6, y) * (1 - suave(oj.y + .16, oj.y + .3, y)) * (1 - suave(.75, .95, z)) // no crece pelo en las orejas
    const barbas = (x, y, z) => { if (c.barba === 'ninguna' || y > oj.y - .15 || y < me.y - .35 || z < cz + .1) return 0; const X = abs(x), bi = suave(.42, .3, X) * suave(la.y + .03, la.y + .09, y) * suave(yn + .02, yn - .06, y); if (c.barba === 'bigote') return bi; const labio = gota(X, y - yb, .3, .16) > .42 ? 0 : 1; return max(bi, labio * suave(la.y + .1, la.y - .05, y - max(0, X - .35) * 1.1) * suave(me.y - .32, me.y - .15, y) * suave(cz + .15, cz + .35, z)) }
    const gordo = { calvo: 0, rapado: .035, corto: .16, media: .15, largo: .15, mono: .12, coleta: .12, rizado: .34 }[c.pelo] * (cubre ? .7 : 1)
    const alPelo = [], base0 = piel.p.slice()
    inflar(piel, (x, y, z, i) => {
      const a = cuantoPelo(x, y, z) * (1 - oreja(x, y, z)), b = barbas(x, y, z); alPelo[i] = [a, b]
      const arriba = .75 + .5 * suave(oj.y + .3, techo, y), riz = c.pelo === 'rizado' ? .55 + .9 * ruido(x * 3.2, y * 3.2, z * 3.2) : .8 + .4 * ruido(atan2(x, z - cz) * 6, y * .8, 2)
      return a * gordo * arriba * riz + b * (c.barba === 'larga' ? .2 : c.barba === 'corta' ? .07 : .07) * (.7 + .6 * ruido(x * 9, y * 2, 5))
    })
    const cP = col(q.piel), cH = col(q.pelo), cL = [cP[0] * .62, cP[1] * .27, cP[2] * .27], vieja = max(0, (c.edad - 40) / 45), hecho = suave(8, 20, c.edad), gc = { finas: .55, normales: .85, pobladas: 1.35 }[c.cejas], cy = J('cejaI').y
    const pinceles = (x0, y, z) => {
      const x = abs(x0), lisa = T3(ruido(x0 * 3, y * 3, z * 3) * .2, [.55, .4, .35]); if (y < me.y - .5 || z < cz + .5) return por(cP, lisa)
      const dOjo = hypot(x - oj.x, y - oj.y, z - oj.z), ro = .155 * (1 + (c.ojos - 1) * .5)
      let v = por(cP, lisa,
        T3(gota(x - oj.x, y - oj.y - .06, .27, .17) * mezcla(.22, .55, hecho), [.42, .3, .32]), T3(gota(x - oj.x + .02, y - oj.y + .21, .2, .07) * (.25 * hecho + vieja * .35), [.45, .28, .32]), // cuencas y ojeras
        T3(gota(x - .16, mezcla(oj.y, yn, .5) - y, .05, .3) * .3, [.5, .36, .32]), T3(gota(x - .09, y - yn + .02, .075, .04) * .75, [.3, .18, .17]), // lados de la nariz y sus agujeros
        T3(gota(x - .55, y - yb - .12, .16, .28) * (.3 * hecho + max(0, c.pomulos) * .3), [.5, .36, .34]), T3(gota(x - .45, y - yn, .17, .12) * .22, [1, .58, .52]), // hueco de la mejilla y rubor
        T3(gota(x - mezcla(.2, .36, min(1, max(0, (yn - y) / .3))), y - mezcla(yn, yb, .5), .035, .17) * (.12 + vieja * .55), [.4, .3, .28]), T3(gota(y - oj.y - .62, 0, .03, 1) * vieja * .4 * suave(.5, .2, x), [.45, .33, .3]), // surcos de la edad
        T3(gota(x, y - yb + .19, .16, .045) * .35, [.45, .33, .3]), T3(suave(me.y + .06, me.y - .12, y) * .4, [.42, .3, .28]))
      const borde = suave(bocaX * 1.12, bocaX * .92, x), labio = borde * suave(la.y + .05 - x * .12, la.y + .005 - x * .12, y) * suave(lb.y - .13 + x * .2, lb.y - .08 + x * .2, y); v = v.map((a, i) => mezcla(a, cL[i], labio * mezcla(.4, .7, hecho))); v = por(v, T3(gota(0, y - yb, 1, .016) * borde, [.22, .12, .12]))
      const u = (x - .13) / .44, arco = cy + .02 + .07 * sin(min(1, max(0, u)) * 2.4) - .05 * max(0, u - .6), ce = suave(-.06, .12, u) * suave(1.08, .75, u) * suave(.062 * gc, .03 * gc, abs(y - arco)) * (.65 + .5 * ruido(x0 * 26 + y * 12, y * 6, 1)); v = v.map((a, i) => mezcla(a, cH[i] * .7, min(1, ce)))
      return por(v, T3(suave(ro * 1.42, ro * 1.12, dOjo) * mezcla(.6, .9, hecho), [.16, .1, .1])) // línea de las pestañas
    }
    const manos = (x, y, z, i, N) => por(cP, T3(ruido(x * 5, y * 5, z * 5) * .3, [.6, .42, .38]))
    echar(piel, (x, y, z, i) => {
      const [a, b] = alPelo[i], X = base0[i * 3], Y = base0[i * 3 + 1], Z = base0[i * 3 + 2]; let v = Y > yCuello - .9 && abs(X) < 1.2 ? pinceles(X, Y, Z) : manos(x, y, z)
      const p = min(1, max(a, b)); if (p > 0) { const f = b > a ? hebra(x * 1.2, y * .5) : c.pelo === 'rizado' ? .4 + 1.1 * ruido(x * 6, y * 6, z * 6) : hebra(atan2(x, z - cz), y); v = v.map((t, j) => mezcla(t, cH[j] * f, c.pelo === 'rapado' && a >= b ? p * .7 : p)) }
      return v
    })
    // Ojos
    const cO = col(q.ojos)
    for (const [s] of LADOS) { const o = J('eye' + s); let m = sacar(P, W, nb, d.caras['ojo' + s], () => true); m = dividir(dividir(m)); const hacia = V3(0, 0, 1); echar(m, (x, y, z) => { const a = V3(x, y, z).sub(o).normalize().dot(hacia), an = Math.acos(min(1, a)); return an < .17 ? [.01, .01, .01] : an < .4 ? cO.map(v => v * (an > .35 ? .4 : 1.15)) : [.6, .54, .47] }) }

    // ── Ropa: el molde ceñido del cuerpo, separado y alisado
    const cintura = J('spine-4').y + .15, molde = (cabe, veces, grueso, liso) => { let m = sacar(P, W, nb, d.caras.malla, cabe); alisar(m, liso); m = inflar(m, grueso); for (let i = 0; i < veces; i++) m = dividir(m); return m }
    const G = { camisa: .1, jersey: .16, chaqueta: .2, abrigo: .24, vestido: .09, tunica: .2 }[c.arriba], abierta = c.arriba === 'chaqueta' || c.arriba === 'abrigo', metida = c.arriba === 'camisa' || largoFalda > 0 && c.abajo === 'falda' && c.arriba !== 'chaqueta'
    const bajo = metida || largoFalda && c.arriba !== 'chaqueta' && c.arriba !== 'jersey' ? cintura - .25 : cad.y - .15, cuelloY = { camisa: yCuello - .02, jersey: yCuello + .12, chaqueta: yCuello + .04, abrigo: yCuello + .06, vestido: yCuello - .2, tunica: yCuello - .05 }[c.arriba]
    const arriba = molde((v, i) => { const b = enBrazo(v, i); return b >= 0 ? b < 1.9 : v[1] > bajo && v[1] < cuelloY }, 2, (x, y) => G * (1 + (abierta ? .5 : .15) * suave(yCuello - .5, yCuello, y) + (c.arriba === 'camisa' ? .4 : .25) * suave(J('shoulderI').x + .2, J('elbowI').x, abs(x))), abierta ? 9 : c.arriba === 'vestido' ? 3 : 6)
    const cA = col(q.arriba), cI = col(q.interior), cB = col(q.abajo), cC = col(q.calzado), pico = cintura + .55
    const brazoDe = (x, y, z) => { const s = x < 0 ? 'D' : 'I', p = V3(x, y, z); return abs(x) > J('shoulderI').x - .1 ? tramo(p, J('shoulder' + s), J('elbow' + s), J('hand' + s)) : -1 }
    const ribete = (v, a, b) => suave(a - .02, a + .02, v) * suave(b + .02, b - .02, v)
    echar(arriba, (x, y, z) => {
      let v = por(cA, tela(x, y, z)); const X = abs(x), del = z > .2, b = brazoDe(x, y, z)
      if (b > 1.72) v = v.map(t => t * (b < 1.75 ? .35 : .72))
      if (abierta && del) {
        const vx = (y - pico) * .2; if (y > pico - .1) { const a = suave(vx + .05, vx - .05, X), dentro = por(cI, tela(x * 1.4, y, z), T3(suave(vx - .25, vx, X) * .65, [.35, .35, .35])), sol = suave(vx + .46, vx + .36, X); v = v.map((t, i) => mezcla(t * (1 + .14 * sol) * (1 - .55 * gota(X - vx - .42, 0, .06, 1)), dentro[i], a)) } else v = v.map(t => t * (1 - .6 * gota(x - .04, 0, .05, 1)))
        const yb2 = cintura - .1; const bx = abs(X - .8) / .3, by = abs(y - yb2 + .3) / .3, bo = max(bx, by); v = v.map(t => t * (1 - .5 * exp(-(((bo - 1) / .14) ** 2)) + (bo < .9 ? .06 : 0)))
      }
      if (c.arriba === 'camisa' && del) { if (abs(x) < .06) v = v.map(t => t * (abs(x) > .04 ? .5 : 1.05)); if (y > yCuello - .55 && X < .45) v = por(cI, tela(x, y, z)) }
      if (c.arriba === 'jersey') { const t = .86 + .2 * sin(atan2(x, z) * 60); if (y < bajo + .35 || y > cuelloY - .3) v = v.map(u => u * t * .8) }
      if ((c.arriba === 'vestido' || c.arriba === 'tunica') && del && y > yCuello - .75 && X < (y - yCuello + .75) * .7) v = por(cI, tela(x, y, z))
      if (c.cinturon && !metida && ribete(y, cintura - .12, cintura + .1)) v = cC.map(t => t * 1.1)
      return por(v, T3(suave(1.9, .9, X) * suave(yCuello - 1.6, yCuello - 2.4, y) * suave(yCuello - 3, yCuello - 2.2, y) * suave(.9, 1.5, X) * .6, [.5, .5, .5]))
    })
    // z del pecho en un punto, para apoyar botones e insignias
    const frenteEn = (x, y) => { let z = -9, m = 9; for (let i = 0; i < arriba.p.length; i += 3) if (arriba.p[i + 2] > .1) { const u = (arriba.p[i] - x) ** 2 + (arriba.p[i + 1] - y) ** 2; if (u < m) { m = u; z = arriba.p[i + 2] } } return z }
    const boton = tono(q.interior, .75)
    if (abierta || c.arriba === 'camisa') for (let i = 0; i < (abierta ? 3 : 5); i++) { const y = (abierta ? pico - .15 : yCuello - .85) - i * (abierta ? .5 : .62); if (y > bajo + .15) pega(y > at.pecho[0].y ? 'pecho' : 'torso', bola(abierta ? .06 : .04), boton, V3(abierta ? .1 : 0, y, frenteEn(.08, y) + .02), [0, 0, 0], [1, 1, .6]) }

    if (!aire) {
      const fin = botas ? 1.5 : c.abajo === 'corto' ? .86 : 1.9, pant = molde((v, i) => { if (enBrazo(v, i) >= 0) return false; const l = enPierna(v, i); return l < 0 ? v[1] < cintura + .1 : l < fin && v[1] < cintura + .1 }, 1, (x, y) => (metida ? .16 : .11) + (c.abajo === 'corto' ? .12 : botas ? .1 : .17) * suave(cad.y, J('kneeI').y, y), 7)
      echar(pant, (x, y, z) => { if (c.cinturon && y > cintura - .14) return cC.map(t => t * 1.1); let v = por(cB, tela(x, y, z)); const ro = J('kneeI').y; v = por(v, T3(gota(0, y - ro - .1, 1, .3) * .25, [1.5, 1.5, 1.5]), T3(suave(.25, .05, abs(x)) * suave(ro, cad.y, y) * .5, [.5, .5, .5])); return v })
    }
    if (c.cinturon) { const z = (() => { let m = 0; for (let i = 0; i < S.pos.length; i += 3) if (abs(S.pos[i]) < .02 * k * 10 && abs(S.pos[i + 1] / k + cad.y - alza - cintura) < .12) m = max(m, S.pos[i + 2] / k + cad.z); return m })(); pega('torso', caja(.3, .24, .08), '#d3b05c', V3(0, cintura, z + .01)) }
    if (largoFalda) {
      const s0 = J('kneeI').y, yf = largoFalda <= 1 ? mezcla(cad.y, s0, largoFalda) : mezcla(s0, J('ankleI').y, largoFalda - 1), alto0 = c.arriba === 'jersey' || c.arriba === 'chaqueta' ? cintura : cintura - .2, prenda = c.abajo === 'falda' && !['abrigo', 'vestido', 'tunica'].includes(c.arriba) ? cB : cA
      let m = sacar(P, W, nb, d.caras.falda, v => v[1] > yf && v[1] < alto0 + .5); alisar(m, 1); inflar(m, (x, y) => (prenda === cA ? G : .06) + .02); m = dividir(dividir(m)); m = dosCaras(m)
      echar(m, (x, y, z) => { const a = atan2(x, z), t = prenda === cB || c.arriba === 'vestido' ? .62 + .5 * (.5 + .5 * sin(a * 24)) ** .7 : 1; let v = por(prenda, tela(x, y, z)).map(u => u * t * (y < yf + .16 ? .7 : 1)); if (c.arriba === 'abrigo' && z > 0 && abs(x - .04) < .03) v = v.map(u => u * .3); if (c.cinturon && y > cintura - .14 && prenda === cB) v = cC; return v })
    }
    if (!descalzo) {
      const caña = botas ? 1.42 : 1.9, suela = J('ground').y; let m = sacar(P, W, nb, d.caras.malla, (v, i) => enBrazo(v, i) < 0 && enPierna(v, i) > caña); alisar(m, 3); inflar(m, (x, y) => botas ? .17 + .1 * suave(J('ankleI').y + .8, J('ankleI').y + 1.4, y) : .08); m = dividir(m)
      for (let i = 1; i < m.p.length; i += 3) if (m.p[i] < suela + .14) m.p[i] = mezcla(m.p[i], suela - .02, .75)
      echar(m, (x, y, z) => { if (y < suela + .13) return cC.map(t => t * .35); let v = por(cC, cuero(x, y, z)); const an = J('ankleI'); if (z > an.z + .35 && z < an.z + 1.1 && y > suela + .5 && abs(abs(x) - an.x) < .2) v = v.map(t => t * (sin((y + z * .6) * 32) > .2 ? 1.9 : .6)); if (botas && y > an.y + 1.75) v = v.map(t => t * 1.4); return v })
    }

    // ── Melena, coleta, moño, barba larga, gafas y sombreros
    // Torneado alrededor de la cabeza: [altura, radio x, radio z, centro z], de abajo arriba.
    const cabeza = (l, color, pinta = tela) => {
      const n = 32, m = { p: [], w: [], q: [], nb }, iC = nombres.indexOf('cabeza'), cT = col(color), filas = [[l[0][0], l[0][1] * .5, l[0][2] * .5, l[0][3]], l[0], ...l, [l.at(-1)[0] + .03, .02, .02, l.at(-1)[3]]]
      filas.forEach(([y, rx, rz, z = 0], a) => { for (let b = 0; b < n; b++) { const g = b / n * 2 * PI; m.p.push(cos(g) * rx, y, z + sin(g) * rz); for (let h = 0; h < nb; h++) m.w.push(+(h === iC)); if (a < filas.length - 1) { const o = a * n + b, u = a * n + (b + 1) % n; m.q.push([o, o + n, u + n, u]) } } })
      echar(m, (x, y, z) => por(cT, pinta(x, y, z)))
    }
    if (['media', 'largo'].includes(c.pelo) && c.sombrero !== 'capucha') {
      const fin = c.pelo === 'media' ? me.y - .1 : me.y - 1.9; let m = sacar(P, W, nb, d.caras.melena, v => v[1] > fin && v[1] < (cubre ? oj.y + .35 : 99) && !(v[2] > cz + .35 && v[1] < oj.y + frente * .62 && abs(v[0]) < .78)); inflar(m, .03); m = dividir(dividir(m)); inflar(m, (x, y, z) => (hebra(atan2(x, z - cz), y) - .9) * .07); m = dosCaras(m)
      echar(m, (x, y, z) => { const f = hebra(atan2(x, z - cz), y); return cH.map(v => v * f) })
    }
    const zc = (zd + zt) / 2, az = (zd - zt) / 2, gp = gordo * .5 + .05, A = (y, f, g = f, z = 0) => [y, (ax + gp) * f, (az + gp) * g, zc + z]
    if (c.pelo === 'mono' && c.sombrero !== 'capucha') pega('cabeza', bola(.36), q.pelo, V3(0, cubre ? oj.y - .1 : techo - .25, zt - .12), [0, 0, 0], [1, .95, .85], { suelto: false, zona: 'cabeza' })
    if (c.pelo === 'coleta') {
      const o = V3(0, oj.y + .1, zt - .02); pon('coleta', 'cabeza', o); const C = l => anillos(l.map(x => x.map(v => v * k)), 6), Z = { zona: 'coleta' }
      M.pon('coleta', C([[-1.9, .05, .05, -.1], [-1.2, .17, .15, -.2], [-.5, .2, .18, -.18], [.05, .11, .11, 0]]), q.pelo, [0, 0, 0], [0, 0, 0], undefined, false, Z); M.pon('coleta', C([[-.12, .14, .14, -.05], [0, .14, .14, -.02]]), tono(q.arriba, .7), [0, 0, 0], [0, 0, 0], undefined, false, Z)
    }
    if (c.barba === 'larga') cabeza([[me.y - 1.05, .1, .08, me.z - .1], [me.y - .55, .33, .2, me.z - .16], [me.y + .1, .42, .26, me.z - .26]], q.pelo, (x, y) => { const f = hebra(x * 1.4, y * .5); return [f, f, f] })
    if (c.gafas) { const zg = oj.z + .52, R = .3, neg = '#22222a', aro = { aro: true, suelto: true }; for (const [, l] of LADOS) { pega('cabeza', new T.TorusGeometry(.4, .045, 6, 16).rotateX(PI / 2), neg, V3(l * oj.x * 1.03, oj.y - .02, zg), [PI / 2, 0, 0], [R / .5, .45, R / .5], aro); pega('cabeza', caja(.04, .05, 1.1), neg, V3(l * (ax + .02), oj.y + .05, zg - .58), [0, l * -.1, 0]) } pega('cabeza', caja(.16, .04, .04), neg, V3(0, oj.y + .03, zg + .02)) }
    const s0 = q.sombrero, banda = tono(s0, .45), y0 = oj.y + .42
    if (c.sombrero === 'gorro') { cabeza([A(y0 - .12, 1.1), A(y0 + .16, 1.12)], tono(s0, .7)); cabeza([A(y0 + .1, 1.07), A(techo - .1, .92), A(techo + .22, .55), A(techo + .34, .2)], s0) }
    if (c.sombrero === 'ala') { cabeza([A(y0 + .06, 1.68, 1.52), A(y0 + .02, 1.76, 1.6), A(y0 + .07, 1.74, 1.58), A(y0 + .12, 1.1)], s0); cabeza([A(y0, 1.07), A(techo + .05, 1, .98), A(techo + .22, .9), A(techo + .3, .6, .68)], s0); cabeza([A(y0 + .08, 1.1), A(y0 + .26, 1.09)], banda) }
    if (c.sombrero === 'gorra') { cabeza([A(y0 - .05, 1.07), A(techo - .15, 1.02), A(techo + .16, .55)], s0); pega('cabeza', caja(1.15, .07, .9, .9), banda, V3(0, y0 + .05, zd + .32), [.16, 0, 0], undefined, { suelto: false, zona: 'cabeza' }) }
    if (c.sombrero === 'capucha') {
      // Arcos alrededor de la cara, del borde delantero a la nuca.
      const n = 24, f = 14, m = { p: [], w: [], q: [], nb }, bajoY = yCuello - .25, iC = nombres.indexOf('cabeza'), iU = nombres.indexOf('cuello'), iP = nombres.indexOf('pecho')
      for (let a = 0; a <= f; a++) for (let b = 0; b <= n; b++) {
        const t = a / f, g = b / n * PI, redondo = sqrt(max(0, 1 - max(0, (t - .3) / .7) ** 2.4)), an = (ax + .3) * (.92 + .1 * sin(min(1, t * 2) * PI / 2)) * max(.06, redondo), al = techo + .22 + .1 * sin(t * PI) - bajoY, ca = cos(g), se = sin(g)
        const x = -Math.sign(ca) * abs(ca) ** .62 * an, y = bajoY + se ** .7 * al * (1 - .42 * max(0, (t - .3) / .7) ** 2.2), z = mezcla(zd - .02, zt - .42, t) - .25 * (1 - se) * (1 - t), w = suave(yCuello - .1, me.y + .25, y)
        m.p.push(x, y, z + (ruido(x * 2, y * 2, t * 5) - .5) * .06); for (let h = 0; h < nb; h++) m.w.push(h === iC ? w : h === iU ? (1 - w) * .5 : h === iP ? (1 - w) * .5 : 0)
        if (a < f && b < n) { const o = a * (n + 1) + b; m.q.push([o, o + n + 1, o + n + 2, o + 1]) }
      }
      const cS = col(s0); echar(dosCaras(m), (x, y, z) => por(cS, tela(x, y, z), T3(suave(zd - .2, zd - .02, z) * .35, [.4, .4, .4])))
    }

    // ── Anclas de las piezas sueltas. Las de la cabeza se escriben para una cabeza grande: aquí encogen.
    const ancla = (hueso, p) => { const v = p.clone().sub(at[hueso][0]).applyQuaternion(at[hueso][1].clone().invert()).multiplyScalar(k); return [hueso, v.x, v.y, v.z] }, ym = J('spine-1').y - .5, palma = s => { const v = J('finger-3-1' + s).add(J('finger-5-1' + s)).multiplyScalar(.5).lerp(J('hand' + s), .25), l = s === 'D' ? -1 : 1; return v.add(V3(-l, 0, 0).applyQuaternion(at['mano' + s][1]).multiplyScalar(.2)) }
    const espalda = (() => { let z = 9; for (let i = 0; i < arriba.p.length; i += 3) if (abs(arriba.p[i]) < .4 && abs(arriba.p[i + 1] - ym) < .4) z = min(z, arriba.p[i + 2]); return z })()
    M.anclas = {
      suelo: ['raiz', 0, 0, 0], cabeza: ancla('cabeza', V3(0, (techo + me.y) / 2, zc)), cara: ancla('cabeza', V3(0, mezcla(yn, oj.y, .3), zd)), coronilla: ancla('cabeza', V3(0, techo + (cubre ? .3 : .05), zc)), cuello: ancla('cuello', V3(0, yCuello, J('neck').z)),
      pecho: ancla('pecho', V3(0, ym, frenteEn(.4, ym))), espalda: ancla('pecho', V3(0, ym, espalda)), cintura: ancla('torso', V3(0, cintura, cad.z)), hombroD: ancla('pecho', J('shoulderD').add(V3(0, .4, 0))), hombroI: ancla('pecho', J('shoulderI').add(V3(0, .4, 0))), manoD: ancla('manoD', palma('D')), manoI: ancla('manoI', palma('I')),
    }
    const kc = .66, chica = x => ['cabeza', 'cara', 'coronilla'].includes(x.en) ? { ...x, pos: x.pos.map(v => v * kc), tam: x.tam.map(v => v * kc), ...(x.repite && { repite: x.repite.paso ? { ...x.repite, paso: x.repite.paso.map(v => v * kc) } : { ...x.repite, radio: x.repite.radio * kc } }) } : x
    M.piezas(r.piezas.map(chica), r.alto / 1.7)
    const agarra = Object.fromEntries(LADOS.map(([s]) => [s, r.piezas.some(x => x.en === 'mano' + s)]))
    M.medidas = { h: alto * k, p: alza * k, u: r.alto / 1.0, humano: true, agarra, libre: agarra.I && !agarra.D ? 'D' : 'I' }
    M.malla = S
    return r.alto / 1.7
  }
  return { construir, forma, ROSTROS }
}
