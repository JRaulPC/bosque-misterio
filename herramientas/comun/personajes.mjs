// Las carpetas de personajes/. Una por personaje:
//   ficha.json    nombre, descripción, rasgos de personalidad (con lo que decían antes) y cómo habla
//   frases.json   lo que dice, con el momento en que lo dice y el ánimo, que elige la imagen
//   receta.json   el modelo 3D; de ella sale modelo.glb
//   hablar/       las imágenes que salen cuando habla, una por ánimo o reacción: neutro.png, triste.png…
//   habla.json    opcional: otro modelo 3D para hablar, mientras no haya imágenes; de ella sale habla.glb
//   referencias/  imágenes de partida      vistas/  fotos del modelo, para verlo en el taller
// Todo cambio pasa por aquí, también los del taller: cada uno lee, cambia lo suyo y escribe, para no pisar a otra sesión.
import { existsSync, mkdirSync, readdirSync, readFileSync, renameSync, writeFileSync } from 'node:fs'
import { homedir } from 'node:os'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { As, construir } from './modelos.mjs'

export const CARPETA = fileURLToPath(new URL('../../personajes/', import.meta.url))
export const PAPELES = { modelo: 'receta', habla: 'habla' }
const IMAGEN = /\.(png|jpe?g|webp|gif)$/i, FIRMAS = [['png', '89504e47'], ['jpg', 'ffd8ff'], ['gif', '47494638'], ['webp', '52494646']]
const fallo = t => Object.assign(new Error(t), { claro: true })
const hoy = () => new Date().toLocaleDateString('sv') // AAAA-MM-DD
const unico = () => Math.random().toString(36).slice(2, 8)
const texto = (v, max, que) => { const t = typeof v === 'string' ? v.trim() : ''; if (!t) throw fallo(`Falta ${que}.`); if (t.length > max) throw fallo(`${que} es demasiado largo: como mucho ${max} letras.`); return t }
export const aId = n => String(n).normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '').slice(0, 40)
export function ruta(id, ...mas) { if (!/^[a-z0-9][a-z0-9-]{0,40}$/.test(id ?? '')) throw fallo(`«${id}» no es un nombre de carpeta válido.`); return join(CARPETA, id, ...mas) }
const json = (r, otro) => existsSync(r) ? JSON.parse(readFileSync(r, 'utf8')) : otro
function escribir(r, datos) { const t = r + '.tmp'; writeFileSync(t, Buffer.isBuffer(datos) ? datos : JSON.stringify(datos, null, 1) + '\n'); renameSync(t, r) }
const imagenes = d => existsSync(d) ? readdirSync(d).filter(f => IMAGEN.test(f)).sort() : []
/** Nada se borra: va a la papelera del Mac. */
function aPapelera(r) { if (existsSync(r)) { const d = join(homedir(), '.Trash'); mkdirSync(d, { recursive: true }); renameSync(r, join(d, `${Date.now()}-${r.split('/').slice(-2).join('-')}`)) } }

export const ids = () => existsSync(CARPETA) ? readdirSync(CARPETA).filter(d => /^[a-z0-9-]+$/.test(d) && existsSync(join(CARPETA, d, 'ficha.json'))).sort() : []
export function leer(id) {
  const d = ruta(id); if (!existsSync(join(d, 'ficha.json'))) throw fallo(`No hay ningún personaje «${id}». Están: ${ids().join(', ') || 'ninguno'}.`)
  return { id, ...json(join(d, 'ficha.json')), frases: json(join(d, 'frases.json'), []), receta: json(join(d, 'receta.json'), null), habla: json(join(d, 'habla.json'), null), referencias: imagenes(join(d, 'referencias')), vistas: imagenes(join(d, 'vistas')), animos: Object.fromEntries(imagenes(join(d, 'hablar')).map(f => [f.replace(/\.[^.]+$/, ''), f])) }
}
export const listar = () => ids().map(leer)
export function crear(nombre, datos = {}) {
  const n = texto(nombre, 60, 'el nombre'), id = datos.id ?? aId(n), d = ruta(id)
  if (existsSync(d)) throw fallo(`Ya existe la carpeta personajes/${id}.`)
  for (const c of ['referencias', 'vistas']) { mkdirSync(join(d, c), { recursive: true }); writeFileSync(join(d, c, '.gdignore'), '') } // Godot no las mete en el juego
  escribir(join(d, 'ficha.json'), { version: 1, nombre: n, tipo: datos.tipo === 'animal' ? 'animal' : 'personaje', descripcion: datos.descripcion ?? '', voz: '', rasgos: [], antiguos: [] })
  escribir(join(d, 'frases.json'), []); return leer(id)
}

const buscar = (l, x, que) => { const e = l.find(y => y.id === x) ?? l[Number(x) - 1]; if (!e) throw fallo(`No encuentro ${que} ${x}.`); return e }
const OPS = { // [archivo, cambio]
  poner: ['ficha', (f, { campo, valor }) => {
    if (campo === 'nombre') f.nombre = texto(valor, 60, 'el nombre')
    else if (['descripcion', 'voz'].includes(campo)) f[campo] = String(valor ?? '').trim().slice(0, 2000)
    else throw fallo(`No se puede cambiar «${campo}».`)
  }],
  rasgo: ['ficha', (f, { texto: t }) => { const n = texto(t, 400, 'el rasgo'); if (f.rasgos.some(r => r.texto === n)) throw fallo('Ese rasgo ya está.'); f.rasgos.push({ id: unico(), texto: n, desde: hoy() }) }],
  'rasgo.cambiar': ['ficha', (f, { rasgo, texto: t }) => { // lo que decía antes se conserva
    const r = buscar(f.rasgos, rasgo, 'el rasgo'), n = texto(t, 400, 'el rasgo'); if (n === r.texto) return
    f.antiguos.push({ texto: r.texto, desde: r.desde, hasta: hoy(), ahora: r.id }); r.texto = n; r.desde = hoy()
  }],
  'rasgo.quitar': ['ficha', (f, { rasgo }) => { const r = buscar(f.rasgos, rasgo, 'el rasgo'); f.antiguos.push({ texto: r.texto, desde: r.desde, hasta: hoy() }); f.rasgos.splice(f.rasgos.indexOf(r), 1) }],
  frase: ['frases', (l, { texto: t, momento, animo }) => { const a = aId(animo ?? ''); l.push({ id: unico(), momento: String(momento ?? '').trim().slice(0, 60), ...(a && { animo: a }), texto: texto(t, 600, 'la frase') }) }],
  'frase.cambiar': ['frases', (l, { frase, texto: t, momento, animo }) => { const x = buscar(l, frase, 'la frase'); if (t !== undefined) x.texto = texto(t, 600, 'la frase'); if (momento !== undefined) x.momento = String(momento).trim().slice(0, 60); if (animo !== undefined) { const a = aId(animo); if (a) x.animo = a; else delete x.animo } }],
  'frase.quitar': ['frases', (l, { frase }) => { l.splice(l.indexOf(buscar(l, frase, 'la frase')), 1) }],
}
/** Un cambio pequeño: { op: 'rasgo', texto: '…' }. */
export function aplicar(id, x) {
  leer(id)
  if (x.op === 'habla.quitar') { for (const f of ['habla.json', 'habla.glb', 'habla.glb.import', 'vistas/habla.png']) aPapelera(ruta(id, f)); return leer(id) }
  if (x.op === 'referencia.quitar') { if (!imagenes(ruta(id, 'referencias')).includes(x.archivo)) throw fallo('Esa referencia no está.'); aPapelera(ruta(id, 'referencias', x.archivo)); return leer(id) }
  if (x.op === 'imagen.quitar') { const a = aId(x.animo ?? ''); if (!Object.hasOwn(leer(id).animos, a)) throw fallo(`No hay imagen de «${a}».`); quitarImagen(id, a); return leer(id) }
  if (!Object.hasOwn(OPS, x.op ?? '')) throw fallo(`No sé hacer «${x.op}».`)
  const [archivo, cambio] = OPS[x.op], r = ruta(id, archivo + '.json'), datos = json(r); cambio(datos, x); escribir(r, datos); return leer(id)
}
/** Guarda una receta y construye su modelo. `papel` es 'modelo' o 'habla'. */
export async function guardarModelo(id, papel, receta) {
  leer(id); if (!Object.hasOwn(PAPELES, papel)) throw fallo('El modelo es «modelo» o «habla».')
  if (!['personaje', 'animal'].includes(receta?.tipo)) throw fallo('Un personaje necesita una receta de tipo personaje o animal.')
  const limpia = As.sanear(receta), glb = await construir(limpia) // si falla, no se toca nada
  escribir(ruta(id, PAPELES[papel] + '.json'), limpia); escribir(ruta(id, papel + '.glb'), glb)
  if (papel === 'modelo') { const r = ruta(id, 'ficha.json'), f = json(r); if (f.tipo !== limpia.tipo || !f.descripcion) { f.tipo = limpia.tipo; f.descripcion ||= limpia.descripcion; escribir(r, f) } }
  return leer(id)
}
const quitarImagen = (id, animo) => { for (const f of imagenes(ruta(id, 'hablar'))) if (f.replace(/\.[^.]+$/, '') === animo) for (const x of [f, f + '.import']) aPapelera(ruta(id, 'hablar', x)) }
/** La imagen que sale cuando habla con ese ánimo. Si ya había una, va a la papelera. */
export function guardarHabla(id, animo, datos) {
  leer(id); const a = aId(animo ?? ''), ext = FIRMAS.find(([, m]) => datos.subarray(0, 4).toString('hex').startsWith(m))?.[0]
  if (!a) throw fallo('Falta el ánimo: neutro, alegre, triste…'); if (!ext || ext === 'gif') throw fallo('Para hablar solo valen imágenes PNG, JPG o WebP.')
  mkdirSync(ruta(id, 'hablar'), { recursive: true }); quitarImagen(id, a); escribir(ruta(id, 'hablar', `${a}.${ext}`), datos); return leer(id)
}
export function guardarImagen(id, carpeta, nombre, datos) {
  leer(id); const ext = FIRMAS.find(([, m]) => datos.subarray(0, 4).toString('hex').startsWith(m))?.[0]; if (!ext) throw fallo('Solo valen imágenes JPG, PNG, WebP o GIF.')
  const base = aId(String(nombre).replace(/\.[^.]+$/, '')) || 'referencia', d = ruta(id, carpeta); let f = `${base}.${ext}`
  mkdirSync(d, { recursive: true }); if (carpeta === 'referencias') for (let n = 2; existsSync(join(d, f)); n++) f = `${base}-${n}.${ext}`
  escribir(join(d, f), datos); return leer(id)
}
