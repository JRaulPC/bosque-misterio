// Tramado: convierte una imagen en puntos de pocas tintas. Sin navegador: recibe y devuelve píxeles RGBA.
// Lo usa tramado.html. Los ajustes son [clave, nombre, tipo, opciones, valor de partida, nota], como en pixel.js.
function crearTramado() {
  const GRUPOS = [
    ['Imagen', [
      ['ancho', 'Puntos de ancho', 'n', [80, 960, 2], 480, 'Menos puntos, píxel más grande. En una imagen vertical cuenta el alto.'],
      ['formato', 'Formato', 'lista', { original: 'El de la imagen', '16:9': '16:9, pantalla', '4:3': '4:3', '1:1': 'Cuadrado', '3:4': '3:4, retrato', '9:16': '9:16, vertical' }, 'original'],
    ]],
    ['Luz', [
      ['niveles', 'Ajustar la luz sola', 'si', 0, true, 'Lo más oscuro pasa a negro y lo más claro a blanco.'],
      ['brillo', 'Brillo', 'n', [-1, 1, .02], 0],
      ['contraste', 'Contraste', 'n', [.2, 5, .05], 1.6, 'Alto deja sombras en negro puro.'],
      ['medios', 'Tonos medios', 'n', [-2, 2, .05], 0, 'Aclara u oscurece los grises sin tocar el blanco ni el negro.'],
      ['nitidez', 'Nitidez', 'n', [0, 4, .1], 1],
      ['contorno', 'Contornos', 'n', [0, 2, .05], 0, 'Dibuja en oscuro los bordes de las cosas.'],
      ['invertir', 'Negativo', 'si', 0, false],
    ]],
    ['Trama', [
      ['patron', 'Dibujo de la trama', 'lista', { rejilla8: 'Rejilla fina', rejilla4: 'Rejilla media', rejilla2: 'Rejilla basta', puntos: 'Puntos de imprenta', lineas: 'Líneas', ruido: 'Ruido', floyd: 'Difusión suave', atkinson: 'Difusión con contraste' }, 'rejilla8'],
      ['fuerza', 'Cantidad de trama', 'n', [0, 1, .05], 1, '0 = manchas planas, sin puntos.'],
      ['tamano', 'Tamaño de la trama', 'n', [1, 6, 1], 1, 'No cambia las difusiones.'],
      ['grano', 'Grano', 'n', [0, 1, .02], 0, 'Puntos sueltos, como una fotocopia.'],
    ]],
    ['Color', [
      ['modo', 'Tipo de color', 'lista', { tintas: 'Tintas elegidas', puros: 'Colores puros' }, 'tintas', 'Tintas: de la más oscura a la más clara. Puros: rojo, verde y azul encendidos o apagados.'],
      ['tintas', 'Cuántas tintas', 'n', [2, 4, 1], 2, 'Solo con tintas elegidas.'],
      ['tinta1', 'Tinta 1, sombras', 'color', 0, '#000000'],
      ['tinta2', 'Tinta 2', 'color', 0, '#ffffff'],
      ['tinta3', 'Tinta 3', 'color', 0, '#ffffff'],
      ['tinta4', 'Tinta 4', 'color', 0, '#ffffff'],
      ['saturacion', 'Color de la foto', 'n', [0, 4, .05], .4, 'Solo con colores puros. 0 = se ignora el color original.'],
      ['cruzar', 'Separar verde y magenta', 'si', 0, true, 'Solo con colores puros. Los grises salen de puntos verdes y magenta.'],
      ['tirar', 'Tirar a magenta o a verde', 'n', [-1, 1, .02], 0, 'Solo con colores puros. Negativo, magenta; positivo, verde.'],
      ['desfase', 'Desfase de color', 'n', [0, 12, 1], 0, 'Solo con colores puros. Rojo y azul se separan, como una pantalla rota.'],
    ]],
  ]
  const INICIOS = {
    'Blanco y negro': { ancho: 640, contraste: 1.7 },
    'Verde y magenta': { ancho: 426, modo: 'puros', contraste: 1.7, saturacion: .4 },
    'Magenta en lo oscuro': { ancho: 426, contraste: 1.9, medios: -.5, tinta2: '#ff00ff' },
    'Pantalla rota': { ancho: 360, modo: 'puros', saturacion: 1, desfase: 5, contraste: 2, grano: .1 },
    Bosque: { ancho: 480, tintas: 4, contraste: 1.3, tinta1: '#0d1a16', tinta2: '#24513f', tinta3: '#c9803c', tinta4: '#f3ecd9' },
    'Sueño rojo': { ancho: 400, tintas: 3, contraste: 1.6, patron: 'rejilla4', tinta1: '#12040a', tinta2: '#d8202f', tinta3: '#ffe9d0' },
    Imprenta: { ancho: 720, patron: 'puntos', contraste: 1.3, tinta1: '#1b1a24', tinta2: '#efe6d0' },
    Grabado: { ancho: 640, patron: 'lineas', contraste: 1.4, contorno: .6, tinta1: '#1b1a24', tinta2: '#efe6d0' },
    Fotocopia: { ancho: 560, patron: 'atkinson', contraste: 1.8, grano: .3 },
  }
  const LISTA = GRUPOS.flatMap(g => g[1])
  const BASE = Object.fromEntries(LISTA.map(c => [c[0], c[4]]))

  // Acepta cualquier cosa y devuelve ajustes válidos: lo que falte o no valga toma el valor de partida.
  function sanear(x) {
    const e = { ...BASE }
    if (!x || typeof x !== 'object') return e
    for (const [k, , tipo, r] of LISTA) {
      const v = x[k]
      if (tipo === 'n' && Number.isFinite(v)) e[k] = Math.min(r[1], Math.max(r[0], r[2] >= 1 ? r[0] + Math.round((v - r[0]) / r[2]) * r[2] : v))
      else if (tipo === 'si' && typeof v === 'boolean') e[k] = v
      else if (tipo === 'color' && /^#[0-9a-f]{6}$/i.test(v)) e[k] = v
      else if (tipo === 'lista' && Object.hasOwn(r, v)) e[k] = v
    }
    return e
  }

  /** Puntos [ancho, alto] del resultado para una imagen de w × h. */
  function medidas(e, w, h) {
    const [a, b] = e.formato === 'original' ? [w, h] : e.formato.split(':').map(Number)
    const k = e.ancho / Math.max(a, b)
    return [Math.max(1, Math.round(a * k)), Math.max(1, Math.round(b * k))]
  }

  // Umbrales de cada dibujo, de 0 a 1
  const rejilla = n => { let m = [[0]]; while (m.length < n) { const l = m.length, p = m; m = Array.from({ length: l * 2 }, (_, y) => Array.from({ length: l * 2 }, (_, x) => 4 * p[y % l][x % l] + [[0, 2], [3, 1]][+(y >= l)][+(x >= l)])) } return (x, y) => (m[y % n][x % n] + .5) / (n * n) }
  // Ordena las casillas de un dibujo por su altura, para que cada gris tenga su cantidad justa de puntos.
  const ordenar = (n, alto) => { const c = Array.from({ length: n * n }, (_, i) => i).sort((a, b) => alto(a % n, a / n | 0) - alto(b % n, b / n | 0) || a - b), u = []; c.forEach((i, k) => { u[i] = (k + .5) / (n * n) }); return (x, y) => u[(y % n) * n + x % n] }
  const suelto = (x, y, s = 0) => { let t = Math.imul(x + 1, 374761393) ^ Math.imul(y + 1, 668265263) ^ Math.imul(s + 1, 1274126177); t = Math.imul(t ^ (t >>> 13), 1274126177); return ((t ^ (t >>> 16)) >>> 0) / 4294967296 }
  const PATRONES = {
    rejilla2: rejilla(2), rejilla4: rejilla(4), rejilla8: rejilla(8), ruido: (x, y) => suelto(x, y),
    puntos: ordenar(8, (x, y) => Math.cos((x + y) * Math.PI / 4) + Math.cos((x - y) * Math.PI / 4)),
    lineas: ordenar(6, (x, y) => Math.abs(y - 2.6) + ((x * 5 + y) % 6) * .08),
  }
  const DIFUSION = {
    floyd: [[1, 0, 7 / 16], [-1, 1, 3 / 16], [0, 1, 5 / 16], [1, 1, 1 / 16]],
    atkinson: [[1, 0, 1 / 8], [2, 0, 1 / 8], [-1, 1, 1 / 8], [0, 1, 1 / 8], [1, 1, 1 / 8], [0, 2, 1 / 8]],
  }
  const rgb = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16))

  /** Entre qué tonos, de 0 a 1, está casi toda la luz: `cuenta` dice cuántos puntos hay de cada uno de los 256 grises. */
  function alcance(cuenta) {
    const tope = cuenta.reduce((s, x) => s + x, 0) * .02
    let s = 0, a = 0; while (a < 255 && (s += cuenta[a]) < tope) a++
    s = 0; let b = 255; while (b > 0 && (s += cuenta[b]) < tope) b--
    return b - a > 8 ? [a / 255, b / 255] : [0, 1]
  }

  /** Trama `d` (RGBA de w × h, ya reducida). `luz` es el brillo propio de esa imagen. `fijo` es el alcance de todo un vídeo: si cada cuadro usara el suyo, la luz parpadearía. */
  function tramar(d, w, h, e, luz = 0, fijo = null) {
    const n = w * h, L = new Float32Array(n), sal = new Uint8ClampedArray(n * 4)
    for (let i = 0; i < n; i++) L[i] = (.299 * d[i * 4] + .587 * d[i * 4 + 1] + .114 * d[i * 4 + 2]) / 255
    let lo = 0, hi = 1
    if (e.niveles) {
      const cuenta = new Uint32Array(256)
      if (!fijo) for (const v of L) cuenta[Math.round(v * 255)]++;
      [lo, hi] = fijo ?? alcance(cuenta)
    }
    const en = (x, y) => L[Math.min(h - 1, Math.max(0, y)) * w + Math.min(w - 1, Math.max(0, x))]
    const T = new Float32Array(n), gama = 2 ** -e.medios
    for (let y = 0, i = 0; y < h; y++) for (let x = 0; x < w; x++, i++) {
      let v = L[i]
      if (e.nitidez || e.contorno) {
        const a = en(x - 1, y), b = en(x + 1, y), c = en(x, y - 1), f = en(x, y + 1)
        v += (v - (a + b + c + f) / 4) * e.nitidez - Math.hypot(b - a, f - c) * e.contorno
      }
      v = Math.min(1, Math.max(0, (v - lo) / (hi - lo))) ** gama
      v = (v - .5) * e.contraste + .5 + e.brillo + luz
      if (e.grano) v += (suelto(x, y, 7) - .5) * e.grano * 1.5
      T[i] = e.invertir ? 1 - v : v
    }
    const difusion = DIFUSION[e.patron], umbral = PATRONES[e.patron], t = e.tamano
    // Reparte una capa de valores en `pasos` + 1 alturas y devuelve cuál toca en cada punto.
    const repartir = (V, pasos, alReves) => {
      const R = new Uint8Array(n)
      for (let y = 0; y < h; y++) for (let k = 0; k < w; k++) {
        const s = difusion && y % 2 ? -1 : 1, x = s < 0 ? w - 1 - k : k, i = y * w + x
        const v = Math.min(1, Math.max(0, V[i])) * pasos
        if (difusion) {
          const q = R[i] = Math.round(v), falta = (v - q) / pasos * e.fuerza
          for (const [dx, dy, p] of difusion) { const a = x + dx * s, b = y + dy; if (a >= 0 && a < w && b < h) V[b * w + a] += falta * p }
        } else {
          let u = umbral(x / t | 0, y / t | 0); if (alReves) u = 1 - u
          R[i] = Math.min(pasos, Math.floor(v + 1 - (.5 + (u - .5) * e.fuerza)))
        }
      }
      return R
    }
    if (e.modo === 'puros') {
      for (let c = 0; c < 3; c++) {
        const V = new Float32Array(n), corre = (c - 1) * e.desfase, tira = (c === 1 ? 1 : -1) * e.tirar * .5
        for (let y = 0, i = 0; y < h; y++) for (let x = 0; x < w; x++, i++) {
          const j = y * w + Math.min(w - 1, Math.max(0, x + corre))
          V[i] = T[j] + (d[j * 4 + c] / 255 - L[j]) / (hi - lo) * e.saturacion * (e.invertir ? -1 : 1) + tira
        }
        const R = repartir(V, 1, e.cruzar && c === 1)
        for (let i = 0; i < n; i++) sal[i * 4 + c] = R[i] * 255
      }
    } else {
      const tintas = [e.tinta1, e.tinta2, e.tinta3, e.tinta4].slice(0, e.tintas).map(rgb), R = repartir(T, tintas.length - 1)
      for (let i = 0; i < n; i++) { const c = tintas[R[i]]; sal[i * 4] = c[0]; sal[i * 4 + 1] = c[1]; sal[i * 4 + 2] = c[2] }
    }
    for (let i = 3; i < sal.length; i += 4) sal[i] = 255
    return sal
  }
  return { GRUPOS, LISTA, BASE, INICIOS, sanear, medidas, alcance, tramar }
}
