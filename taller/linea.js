// Línea de tiempo y valores sueltos. Lo comparten la aplicación (app.js) y cada herramienta (puente.js).
// Una animación es { dur, fps, bucle, pistas: { clave: [{ t, v, c }] } }: a los `t` segundos vale `v`, y `c` es la curva hasta el siguiente punto.
const Linea = (() => {
  const CURVAS = { lineal: 'Constante', suave: 'Suave', salto: 'De golpe' }
  const nueva = () => ({ dur: 4, fps: 24, bucle: true, pistas: {} })
  const igual = (a, b) => a === b || (typeof a === 'object' && JSON.stringify(a) === JSON.stringify(b))
  const HEX = /^#[0-9a-f]{6}$/i
  function mezclar(a, b, k) {
    if (typeof a === 'number' && typeof b === 'number') return a + (b - a) * k
    if (HEX.test(a) && HEX.test(b)) return '#' + [1, 3, 5].map(i => { const x = parseInt(a.slice(i, i + 2), 16), y = parseInt(b.slice(i, i + 2), 16); return Math.round(x + (y - x) * k).toString(16).padStart(2, '0') }).join('')
    return a // listas y casillas: cambian al llegar al punto
  }
  function valor(puntos, t) {
    if (t <= puntos[0].t) return puntos[0].v
    const i = puntos.findLastIndex(p => p.t <= t + 1e-6), a = puntos[i], b = puntos[i + 1]
    if (!b || a.c === 'salto') return a.v
    const k = Math.max(0, (t - a.t) / (b.t - a.t)); return mezclar(a.v, b.v, a.c === 'suave' ? k * k * (3 - 2 * k) : k)
  }
  const evaluar = (anim, t) => Object.fromEntries(Object.entries(anim?.pistas ?? {}).filter(([, p]) => p.length).map(([k, p]) => [k, valor(p, t)]))
  /** Pone un punto; si ya había uno en ese momento, lo cambia. */
  function fijar(anim, clave, t, v, c = 'suave') {
    const p = anim.pistas[clave] ??= [], ya = p.find(x => Math.abs(x.t - t) < 1e-3)
    if (ya) ya.v = v; else { p.push({ t, v, c }); p.sort((a, b) => a.t - b.t) }
  }
  /** Quita los puntos que sobran de una grabación en vivo sin apartarse más de `margen`. */
  function simplificar(p, margen) {
    if (p.length < 3) return p
    const dista = (x, a, b) => {
      const m = mezclar(a.v, b.v, (x.t - a.t) / (b.t - a.t || 1))
      if (typeof m === 'number') return Math.abs(m - x.v) / (margen || 1)
      if (HEX.test(m) && HEX.test(x.v)) return Math.max(...[1, 3, 5].map(i => Math.abs(parseInt(m.slice(i, i + 2), 16) - parseInt(x.v.slice(i, i + 2), 16)))) / 6
      return m === x.v ? 0 : 9
    }
    const queda = new Set([0, p.length - 1]), pila = [[0, p.length - 1]]
    while (pila.length) {
      const [a, b] = pila.pop(); let peor = 1, cual = -1
      for (let i = a + 1; i < b; i++) { const d = dista(p[i], p[a], p[b]); if (d > peor) { peor = d; cual = i } }
      if (cual > 0) { queda.add(cual); pila.push([a, cual], [cual, b]) }
    }
    return p.filter((_, i) => queda.has(i))
  }
  // Una receta de modelo, como valores sueltos: 'r.alto', 'r.cuerpo.nariz', 'r.colores.pelo', 'r.piezas'…
  const aplanar = r => Object.fromEntries(Object.entries(r).flatMap(([k, v]) => k === 'cuerpo' || k === 'colores' ? Object.entries(v).map(([q, w]) => [`r.${k}.${q}`, w]) : [[`r.${k}`, v]]))
  function receta(valores, base = {}) {
    const r = { ...base, cuerpo: { ...base.cuerpo }, colores: { ...base.colores } }
    for (const [k, v] of Object.entries(valores)) { const [z, a, b] = k.split('.'); if (z !== 'r') continue; if (b) (r[a] ??= {})[b] = v; else r[a] = v }
    return r
  }
  const prefijar = (z, o) => Object.fromEntries(Object.entries(o).map(([k, v]) => [`${z}.${k}`, v]))
  const quitar = (z, o) => Object.fromEntries(Object.entries(o).filter(([k]) => k.startsWith(z + '.')).map(([k, v]) => [k.slice(z.length + 1), v]))
  return { CURVAS, nueva, igual, valor, evaluar, fijar, simplificar, aplanar, receta, prefijar, quitar }
})()
