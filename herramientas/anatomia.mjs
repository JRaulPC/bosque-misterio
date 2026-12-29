// Empaqueta en taller/humano-datos.js el cuerpo humano que usa taller/humano.js: malla, deformaciones y pesos de los huesos.
// Solo hace falta repetirlo para añadir una deformación a DETALLE.
//   node herramientas/anatomia.mjs <carpeta makehuman/data>
// Los datos son del proyecto MakeHuman (www.makehumancommunity.org), publicados como CC0. No se usa nada de su programa, que es AGPL.
import { existsSync, readFileSync, writeFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'

const de = process.argv[2]
if (!de || !existsSync(de + '/3dobjs/base.obj')) { console.error('Falta la carpeta de datos de MakeHuman (la que tiene 3dobjs/, rigs/ y targets/).'); process.exit(1) }
const leer = f => readFileSync(`${de}/${f}`, 'utf8')

// ── Malla: solo los grupos que se usan. «malla» y «falda» son moldes para hacer ropa; «melena», para el pelo largo.
const GRUPOS = { body: 'cuerpo', 'helper-tights': 'malla', 'helper-skirt': 'falda', 'helper-hair': 'melena', 'helper-l-eye': 'ojoI', 'helper-r-eye': 'ojoD' }
const V = [], caras = {}, cubos = {}
let g = ''
for (const l of leer('3dobjs/base.obj').split('\n')) {
  const p = l.trim().split(/\s+/)
  if (p[0] === 'v') V.push(p.slice(1, 4).map(Number))
  else if (p[0] === 'g') g = p[1]
  else if (p[0] === 'f') { const f = p.slice(1).map(x => parseInt(x) - 1); if (GRUPOS[g]) (caras[GRUPOS[g]] ??= []).push(f.length === 3 ? [...f, f[2]] : f); else if (g.startsWith('joint-')) f.forEach(i => (cubos[g.slice(6)] ??= new Set()).add(i)) }
}
// ── Puntos con nombre (articulaciones y señales de la cara): la media de unos vértices, así siguen a las deformaciones.
const PUNTOS = {}
for (const n of ['neck', 'head', 'head-2', 'spine-4', 'spine-3', 'spine-2', 'spine-1', 'jaw', 'mouth', 'ground', 'pelvis']) PUNTOS[n] = [...cubos[n]]
for (const [s, l] of [['D', 'r'], ['I', 'l']]) for (const n of ['eye', 'upperlid', 'lowerlid', 'upper-leg', 'knee', 'ankle', 'foot-1', 'foot-2', 'clavicle', 'shoulder', 'elbow', 'hand', 'finger-1-1', 'finger-1-2', 'finger-2-1', 'finger-2-4', 'finger-3-1', 'finger-3-4', 'finger-4-1', 'finger-5-1']) PUNTOS[n + s] = [...cubos[`${l}-${n}`]]
const esqueleto = JSON.parse(leer('rigs/default.mhskel'))
for (const [n, h] of [['labioAlto', 'oris05____tail'], ['labioBajo', 'oris01____tail'], ['comisuraI', 'oris03.L____tail'], ['comisuraD', 'oris03.R____tail'], ['cejaI', 'oculi01.L____tail'], ['cejaD', 'oculi01.R____tail']]) PUNTOS[n] = esqueleto.joints[h]

// ── Se renumeran: primero los vértices usados y después los puntos con nombre.
const usados = [...new Set(Object.values(caras).flat(2))].sort((a, b) => a - b), nuevo = new Map(usados.map((v, i) => [v, i])), N = usados.length, nombres = Object.keys(PUNTOS), total = N + nombres.length
const donde = usados.map(i => [i]).concat(nombres.map(n => PUNTOS[n]))
const trozos = []; let largo = 0
const guarda = a => { const b = Buffer.from(a.buffer, a.byteOffset, a.byteLength), o = largo; trozos.push(b); largo += b.length; if (largo % 2) { trozos.push(Buffer.alloc(1)); largo++ } return o }
const cuantiza = (lista, tope) => { const k = tope / 32767; return [Int16Array.from(lista, v => Math.round(v / k)), k] }

const datos = { n: N, total, puntos: Object.fromEntries(nombres.map((n, i) => [n, N + i])), caras: {}, formas: {} }
{ const p = donde.flatMap(l => [0, 1, 2].map(j => l.reduce((s, i) => s + V[i][j], 0) / l.length)), [q, k] = cuantiza(p, 10); datos.base = [guarda(q), k] }
for (const [n, l] of Object.entries(caras)) datos.caras[n] = [guarda(Uint16Array.from(l.flat(), i => nuevo.get(i))), l.length]

// ── Pesos: los 163 huesos de MakeHuman, reunidos en los del juego.
const HUESOS = [
  [/^(root|pelvis)/, 'cadera'], [/^spine0[45]/, 'torso'], [/^(spine0[123]|breast)/, 'pecho'], [/^neck/, 'cuello'], [/^(clavicle|shoulder01)/, 'hombro', 1], [/^upperarm/, 'brazo', 1], [/^lowerarm/, 'antebrazo', 1], [/^(wrist|metacarpal)/, 'mano', 1],
  [/^finger1/, 'pulgar', 1], [/^finger2/, 'indice', 1], [/^finger/, 'dedos', 1], [/^upperleg/, 'pierna', 1], [/^lowerleg/, 'espinilla', 1], [/^(foot|toe)/, 'pie', 1], [/^eye/, 'ojo', 1], [/^orbicularis03/, 'parpado', 1], [/^oculi01/, 'ceja', 1], [/^(jaw|special04|tongue|oris01|oris0[67])/, 'boca'], [/./, 'cabeza'],
]
const pesos = Array.from({ length: N }, () => ({}))
for (const [h, l] of Object.entries(JSON.parse(leer('rigs/default_weights.mhw')).weights)) {
  const [, n, lado] = HUESOS.find(x => x[0].test(h)), s = n + (lado ? (h.endsWith('.L') ? 'I' : 'D') : '')
  for (const [i, w] of l) if (nuevo.has(i)) { const p = pesos[nuevo.get(i)]; p[s] = (p[s] ?? 0) + w }
}
datos.huesos = [...new Set(pesos.flatMap(p => Object.keys(p)))].sort()
const hi = [], hp = []
for (const p of pesos) { const l = Object.entries(p).sort((a, b) => b[1] - a[1]).slice(0, 4), t = l.reduce((s, x) => s + x[1], 0) || 1; for (let j = 0; j < 4; j++) { hi.push(l[j] ? datos.huesos.indexOf(l[j][0]) : 0); hp.push(l[j] ? Math.round(l[j][1] / t * 255) : 0) } }
datos.pesos = [guarda(Uint8Array.from(hi)), guarda(Uint8Array.from(hp))]

// ── Deformaciones. Las de cuerpo entero van seguidas; las demás, con la lista de vértices que mueven.
function meter(nombre, ...archivos) {
  const d = new Map()
  for (const a of archivos) for (const l of leer(`targets/${a}.target`).split('\n')) { const p = l.trim().split(/\s+/); if (p.length === 4 && /^\d+$/.test(p[0])) { const i = +p[0], v = d.get(i) ?? [0, 0, 0]; d.set(i, v.map((x, j) => x + +p[j + 1])) } }
  const ix = [], val = []; let tope = 0
  donde.forEach((l, i) => { const v = [0, 1, 2].map(j => l.reduce((s, q) => s + (d.get(q)?.[j] ?? 0), 0) / l.length); if (v.some(x => Math.abs(x) > 2e-4)) { ix.push(i); val.push(...v); tope = Math.max(tope, ...v.map(Math.abs)) } })
  if (!ix.length) return
  const [q, k] = cuantiza(val, tope)
  datos.formas[nombre] = [guarda(Uint16Array.from(ix)), guarda(q), ix.length, k]
}
const M = 'macrodetails/'
for (const [s, sx] of [['M', 'female'], ['H', 'male']]) for (const [e, ed] of [['nino', 'child'], ['joven', 'young'], ['viejo', 'old']]) {
  for (const [r, ra] of [['europeo', 'caucasian'], ['africano', 'african'], ['asiatico', 'asian']]) meter(`${r}-${s}-${e}`, `${M}${ra}-${sx}-${ed}`)
  for (const [m, mu] of [['flojo', 'min'], ['medio', 'average'], ['fuerte', 'max']]) for (const [p, pe] of [['delgado', 'min'], ['normal', 'average'], ['grueso', 'max']]) meter(`${m}-${p}-${s}-${e}`, `${M}universal-${sx}-${ed}-${mu}muscle-${pe}weight`)
}
const DETALLE = {
  head: ['oval', 'round', 'square', 'triangular', 'rectangular', 'diamond', 'age-incr', 'fat-incr', 'fat-decr'], nose: ['scale-horiz-decr', 'scale-horiz-incr', 'scale-vert-decr', 'scale-vert-incr', 'scale-depth-decr', 'scale-depth-incr', 'hump-decr', 'hump-incr', 'point-up', 'point-down'],
  chin: ['width-decr', 'width-incr', 'prominent-decr', 'prominent-incr', 'height-decr', 'height-incr', 'bones-decr', 'bones-incr'], mouth: ['scale-horiz-decr', 'scale-horiz-incr', 'upperlip-volume-decr', 'upperlip-volume-incr', 'lowerlip-volume-decr', 'lowerlip-volume-incr'],
  neck: ['double-incr', 'scale-horiz-decr', 'scale-horiz-incr'], torso: ['scale-horiz-decr', 'scale-horiz-incr'], stomach: ['pregnant-incr', 'tone-decr'], hip: ['scale-horiz-decr', 'scale-horiz-incr'],
}
for (const [z, l] of Object.entries(DETALLE)) for (const n of l) meter(`${z}-${n}`, `${z}/${z}-${n}`)
for (const [z, l] of Object.entries({ eye: ['scale-decr', 'scale-incr', 'bag-incr'], cheek: ['bones-decr', 'bones-incr', 'volume-decr', 'volume-incr'] })) for (const n of l) meter(`${z}-${n}`, `${z}${z === 'eye' ? 's' : ''}/l-${z}-${n}`, `${z}${z === 'eye' ? 's' : ''}/r-${z}-${n}`)

const sale = fileURLToPath(new URL('../taller/humano-datos.js', import.meta.url))
writeFileSync(sale, `// Generado por herramientas/anatomia.mjs. No se edita. Cuerpo y deformaciones de MakeHuman (www.makehumancommunity.org), CC0.\nglobalThis.HUMANO_DATOS = ${JSON.stringify({ ...datos, blob: Buffer.concat(trozos).toString('base64') })}\n`)
console.log(`${N} vértices, ${Object.keys(datos.formas).length} deformaciones, ${datos.huesos.length} huesos, ${(readFileSync(sale).length / 1e6).toFixed(1)} MB`)
const po = (n) => donde[N + nombres.indexOf(n)].reduce((s, i) => s.map((v, j) => v + V[i][j] / donde[N + nombres.indexOf(n)].length), [0, 0, 0]).map(v => +v.toFixed(2))
if (process.argv.includes('--puntos')) {
  for (const n of nombres) if (!n.endsWith('D')) console.log(n, po(n).join(' '))
  for (const [n, l] of Object.entries(caras)) { const q = l.flat().map(i => V[i]); console.log(n, l.length, [0, 1, 2].map(j => [Math.min(...q.map(v => v[j])).toFixed(2), Math.max(...q.map(v => v[j])).toFixed(2)].join('…')).join('  ')) }
}
