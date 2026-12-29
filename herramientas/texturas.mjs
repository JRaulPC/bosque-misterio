#!/usr/bin/env node
// Texturas del mundo para el valor `textura` de los estilos: pocos píxeles, sin suavizar, sucias y en gris.
// Uso: node herramientas/texturas.mjs   → nucleo/texturas/mugre.png, y la misma imagen en taller/mugre.js para el Taller
// Es una tira con una textura por casilla. El orden es el que espera mundo.gdshader. El color lo pone cada objeto.
import { writeFileSync, mkdirSync } from 'node:fs'
import { deflateSync, crc32 } from 'node:zlib'
import { fileURLToPath } from 'node:url'
import { dirname, join } from 'node:path'

const N = 128
const mod = (a, n) => ((a % n) + n) % n
const azar = (x, y, s) => { let h = Math.imul(x, 374761393) + Math.imul(y, 668265263) + Math.imul(s, 2147483647 ^ 0x5bd1e995); h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967296 }
const suave = (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t) }

// Todo se repite sin costura cada N píxeles: cx y cy son las celdas que caben.
function ruido(x, y, cx, cy, s) {
  const u = x / N * cx, v = y / N * cy, i = Math.floor(u), j = Math.floor(v), f = suave(0, 1, u - i), g = suave(0, 1, v - j)
  const a = (p, q) => azar(mod(p, cx), mod(q, cy), s)
  return (a(i, j) * (1 - f) + a(i + 1, j) * f) * (1 - g) + (a(i, j + 1) * (1 - f) + a(i + 1, j + 1) * f) * g
}
const nube = (x, y, cx, cy, s) => ruido(x, y, cx, cy, s) * .5 + ruido(x, y, cx * 2, cy * 2, s + 1) * .3 + ruido(x, y, cx * 4, cy * 4, s + 2) * .2
// Celdas: distancia al borde, distancia al centro y azar de la celda.
function celdas(x, y, cx, cy, s, suelto = .8) {
  const u = x / N * cx, v = y / N * cy, i = Math.floor(u), j = Math.floor(v)
  let a = 9, b = 9, id = 0
  for (let q = -2; q <= 2; q++) for (let p = -2; p <= 2; p++) {
    const m = mod(i + p, cx), n = mod(j + q, cy)
    const d = Math.hypot(i + p + .5 + (azar(m, n, s) - .5) * suelto - u, j + q + .5 + (azar(m, n, s + 1) - .5) * suelto - v)
    if (d < a) { b = a; a = d; id = azar(m, n, s + 2) } else if (d < b) b = d
  }
  return { borde: b - a, centro: a, id }
}
const doblar = (x, y, c, fuerza, s) => [x + (nube(x, y, c, c, s) - .5) * fuerza, y + (nube(x, y, c, c, s + 9) - .5) * fuerza]
const grieta = (x, y, c, s, ancho) => { const [u, v] = doblar(x, y, 8, 14, s); return 1 - suave(0, ancho, celdas(u, v, c, c, s, 1).borde) }

// Cada una devuelve [altura, tono]: de la altura salen la luz del canto y la sombra del hueco.
const TEXTURAS = {
  losa(x, y) {
    const [u, v] = doblar(x, y, 8, 5, 3), c = celdas(u, v, 9, 9, 11, .75)
    const rota = grieta(x, y, 4, 21, .05) * (c.id > .35 ? 1 : 0)
    return [suave(.02, .2, c.borde) * 3 + c.id * .8 - rota * 1.6 + nube(x, y, 16, 16, 5) * 1.5, .72 + c.id * .45 - rota * .35 + (nube(x, y, 6, 6, 7) - .5) * .6 - (1 - suave(0, .1, c.borde)) * .6]
  },
  tierra(x, y) {
    const g = grieta(x, y, 9, 31, .13), p = celdas(x, y, 16, 16, 41, 1), piedra = p.id > .72 ? 1 - suave(.15, .42, p.centro) : 0
    return [-g * 2 + piedra * 2.6 + nube(x, y, 24, 24, 5) * 1.6, .85 - g * .5 + piedra * .4 + (nube(x, y, 5, 5, 17) - .5) * .9]
  },
  hueso(x, y) {
    const g = grieta(x, y, 5, 51, .045), p = celdas(x, y, 14, 14, 61, 1), poro = p.id > .6 ? 1 - suave(.08, .26, p.centro) : 0
    return [-g * 1.6 - poro * 2 + nube(x, y, 10, 5, 8) * 2.4, 1.1 - g * .5 - poro * .45 + (nube(x, y, 12, 3, 19) - .5) * .7]
  },
  corteza(x, y) {
    const u = x + (nube(x, y, 4, 3, 71) - .5) * 16, f = ruido(u, y, 22, 3, 72), h = ruido(u, y, 44, 6, 73), hendido = suave(.5, .22, f)
    return [f * 3.4 + h * 1.4 - hendido * 1.5, .7 + f * .5 + (h - .5) * .5 - hendido * .4]
  },
  carne(x, y) {
    const [u, v] = doblar(x, y, 6, 12, 81), c = celdas(u, v, 11, 15, 82, .9), vena = grieta(x, y, 5, 88, .07)
    return [(1 - c.centro) * 4.4 + vena * 1.2, .5 + suave(.75, .1, c.centro) * .6 + (c.id - .5) * .4 - (1 - suave(0, .14, c.borde)) * .4 + vena * .15]
  },
  oxido(x, y) {
    const m = nube(x, y, 7, 5, 91), picado = suave(.52, .6, m), chorro = suave(.5, .85, ruido(x, y, 26, 2, 95))
    return [-picado * 2 + nube(x, y, 30, 30, 96), 1.08 - picado * .55 - chorro * .4 + (nube(x, y, 20, 20, 97) - .5) * .5]
  },
  tela(x, y) {
    const hilo = ((x + y) % 4 < 2 ? .15 : -.15), pliegue = nube(x + y * .4, y, 5, 5, 101)
    const roto = suave(.63, .7, nube(x, y, 9, 9, 105))
    return [hilo * .5 + nube(x, y, 9, 6, 103) * 1.5 - roto * .5, .95 + hilo * .08 + (pliegue - .5) * .7 - roto * .25]
  },
}

const nombres = Object.keys(TEXTURAS), W = N * nombres.length, gris = new Uint8Array(W * N)
nombres.forEach((nombre, capa) => {
  const f = TEXTURAS[nombre], alt = (x, y) => f(mod(x, N), mod(y, N))[0], v = []
  for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
    const [a, tono] = f(x, y), luz = (a - alt(x - 1, y)) + (a - alt(x, y - 1)) // luz desde arriba a la izquierda
    const hueco = (alt(x + 2, y) + alt(x - 2, y) + alt(x, y + 2) + alt(x, y - 2)) / 4 - a
    v.push(tono + Math.max(-.6, Math.min(.6, luz * .3)) - Math.max(0, hueco) * .22 + (azar(x, y, 7) - .5) * .16)
  }
  // Media 0,5: así la textura ensucia sin aclarar ni oscurecer el conjunto. Pocos tonos, como pintada a mano.
  const media = v.reduce((s, x) => s + x, 0) / v.length
  v.forEach((x, i) => { gris[(i / N | 0) * W + capa * N + i % N] = Math.round(Math.max(.04, Math.min(1, Math.round(x / media * .5 * 14) / 14)) * 255) })
})

const trozo = (tipo, d) => { const t = Buffer.concat([Buffer.from(tipo), d]), l = Buffer.alloc(4), c = Buffer.alloc(4); l.writeUInt32BE(d.length); c.writeUInt32BE(crc32(t)); return Buffer.concat([l, t, c]) }
const cab = Buffer.alloc(13); cab.writeUInt32BE(W, 0); cab.writeUInt32BE(N, 4); cab[8] = 8
const filas = Buffer.concat(Array.from({ length: N }, (_, y) => Buffer.concat([Buffer.from([0]), gris.subarray(y * W, (y + 1) * W)])))
const salida = join(dirname(fileURLToPath(import.meta.url)), '..', 'nucleo', 'texturas', 'mugre.png')
mkdirSync(dirname(salida), { recursive: true })
const png = Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), trozo('IHDR', cab), trozo('IDAT', deflateSync(filas)), trozo('IEND', Buffer.alloc(0))])
writeFileSync(salida, png)
// Dentro de un .js: así las páginas del Taller la leen también abiertas con doble clic.
writeFileSync(join(dirname(fileURLToPath(import.meta.url)), '..', 'taller', 'mugre.js'), `// Generado por herramientas/texturas.mjs. No se edita.\nglobalThis.MUGRE = 'data:image/png;base64,${png.toString('base64')}'\n`)
console.log(`${salida}\n${nombres.join(', ')}`)
