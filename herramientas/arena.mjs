// Baja las imágenes de un canal de Are.na y de los canales que contenga
//   node herramientas/arena.mjs <url o slug del canal> [carpeta de destino]
// Sin destino van a referencias/descargas/, que no se sube a GitHub.
// Repetirlo solo baja lo que falte.
import { existsSync } from 'node:fs'
import { mkdir, rename, writeFile } from 'node:fs/promises'
import { join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const API = 'https://api.are.na/v2/channels/'
const EXTENSIONES = { 'image/jpeg': 'jpg', 'image/png': 'png', 'image/gif': 'gif', 'image/webp': 'webp' }
const [entrada, carpeta] = process.argv.slice(2)
if (!entrada) {
  console.error('Uso: node herramientas/arena.mjs <url o slug del canal> [carpeta de destino]')
  process.exit(1)
}
const slugDe = t => t.replace(/[?#].*$/, '').replace(/\/+$/, '').split('/').pop()
const limpiar = t => String(t ?? '').replace(/\.\w{2,5}$/, '').normalize('NFD').replace(/\p{M}/gu, '')
  .toLowerCase().replace(/[^a-z0-9]+/g, '-').slice(0, 60).replace(/^-|-$/g, '')
const destino = carpeta ? resolve(carpeta) : fileURLToPath(new URL('../referencias/descargas/', import.meta.url))
const vistos = new Set()
let bajadas = 0, estaban = 0, otros = 0, fallos = 0

async function pedir(url) {
  const r = await fetch(url, { signal: AbortSignal.timeout(60_000) })
  if (!r.ok) throw new Error(`${r.status} ${r.statusText} en ${url}`)
  return r
}

async function contenidos(slug) {
  const todos = []
  for (let pagina = 1; ; pagina++) {
    const d = await (await pedir(`${API}${encodeURIComponent(slug)}/contents?per=100&page=${pagina}`)).json()
    if (!d.contents.length) return todos
    todos.push(...d.contents)
  }
}

async function bajar(bloque, dir) {
  const { url, content_type } = { url: bloque.image.original.url, content_type: bloque.image.content_type }
  const ext = EXTENSIONES[content_type] ?? 'jpg'
  const nombre = [limpiar(bloque.title), bloque.id].filter(Boolean).join('-') + '.' + ext
  const ruta = join(dir, nombre)
  if (existsSync(ruta)) { estaban++; return }
  try {
    const datos = Buffer.from(await (await pedir(url)).arrayBuffer())
    await writeFile(ruta + '.parcial', datos)
    await rename(ruta + '.parcial', ruta)
    bajadas++
    console.log(`  ${nombre}`)
  } catch (e) {
    fallos++
    console.error(`✗ ${nombre}: ${e.message}`)
  }
}

async function recorrer(slug, padre) {
  if (vistos.has(slug)) return
  vistos.add(slug)
  const dir = join(padre, limpiar(slug) || 'canal')
  await mkdir(dir, { recursive: true })
  const bloques = await contenidos(slug)
  console.log(`${slug}: ${bloques.length} bloques`)
  const imagenes = bloques.filter(b => b.class === 'Image' && b.image?.original?.url)
  const canales = bloques.filter(b => b.class === 'Channel')
  otros += bloques.length - imagenes.length - canales.length
  // De cuatro en cuatro, para no saturar el servidor
  for (let i = 0; i < imagenes.length; i += 4) await Promise.all(imagenes.slice(i, i + 4).map(b => bajar(b, dir)))
  for (const c of canales) {
    try { await recorrer(c.slug, dir) } catch (e) { fallos++; console.error(`✗ canal ${c.slug}: ${e.message}`) }
  }
}

try {
  await recorrer(slugDe(entrada), destino)
} catch (e) {
  fallos++
  console.error(`✗ ${e.message}`)
}
console.log(`${bajadas} bajadas, ${estaban} ya estaban, ${otros} bloques sin imagen, ${fallos} fallos`)
console.log(destino)
process.exitCode = fallos ? 1 : 0
