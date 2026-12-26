// Revisa las fichas del banco y escribe la galería en referencias/README.md
//   node herramientas/banco.mjs            actualiza la galería
//   node herramientas/banco.mjs --revisar  solo comprueba; falla si algo no está bien
import { existsSync, readdirSync, readFileSync, writeFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'

const raiz = fileURLToPath(new URL('../referencias/', import.meta.url))
const CATEGORIAS = {
  atmosfera: 'Atmósfera', 'color-y-luz': 'Color y luz', bosque: 'Bosque', arquitectura: 'Arquitectura',
  personajes: 'Personajes', camara: 'Cámara', interfaz: 'Interfaz', sonido: 'Sonido',
}
const IMAGEN = /\.(png|jpe?g|webp|gif)$/i
const problemas = [], avisos = []
const visibles = d => readdirSync(raiz + d).filter(f => !f.startsWith('.'))
const celda = t => String(t ?? '').replaceAll('|', '\\|').replace(/\s*\n\s*/g, ' ').trim()

function leer(cat, archivo) {
  const ruta = `${cat}/${archivo}`, m = readFileSync(raiz + ruta, 'utf8').replaceAll('\r\n', '\n').match(/^---\n([\s\S]*?)\n---\n?([\s\S]*)$/)
  if (!m) { problemas.push(`${ruta}: falta la cabecera entre ---`); return null }
  const f = { ruta, porque: m[2].trim() }
  for (const l of m[1].split('\n')) { const i = l.indexOf(':'); if (i > 0) f[l.slice(0, i).trim()] = l.slice(i + 1).trim() }
  for (const k of ['titulo', 'autor', 'fuente', 'decide']) if (!f[k]) problemas.push(`${ruta}: falta "${k}"`)
  if (!f.porque) problemas.push(`${ruta}: falta explicar qué interesa`)
  if (f.imagen && !existsSync(`${raiz}${cat}/${f.imagen}`)) problemas.push(`${ruta}: no existe la imagen ${f.imagen}`)
  return f
}

let salida = `# Banco de referencias

Galería generada con \`node herramientas/banco.mjs\`: no la edites a mano.

## Cómo añadir una referencia

1. Sube la imagen a la carpeta \`entrada\` (en GitHub: **Add file > Upload files**).
2. Dile a Claude de quién es y **qué te interesa de ella**. Una frase basta.
3. Claude la coloca en su categoría, escribe la ficha y actualiza esta galería.

Si es un vídeo, una web o un sonido, vale con el enlace. Las imágenes son de sus autores: sirven para orientarnos, no para usarlas dentro del juego.
`
let total = 0
for (const [cat, nombre] of Object.entries(CATEGORIAS)) {
  const archivos = visibles(cat), fichas = archivos.filter(f => f.endsWith('.md')).map(f => leer(cat, f)).filter(Boolean)
  const usadas = new Set(fichas.map(f => f.imagen))
  for (const f of archivos) if (IMAGEN.test(f) && !usadas.has(f)) problemas.push(`${cat}/${f}: imagen sin ficha`)
  total += fichas.length
  salida += `\n## ${nombre}\n\n`
  if (!fichas.length) { salida += 'Sin referencias todavía.\n'; continue }
  salida += '| Imagen | Referencia | Qué interesa | Qué decide |\n|---|---|---|---|\n'
  for (const f of fichas.sort((a, b) => (a.titulo ?? '').localeCompare(b.titulo ?? '', 'es'))) {
    const img = f.imagen ? `<img src="${cat}/${encodeURIComponent(f.imagen)}" width="220" alt="">` : 'Sin imagen'
    salida += `| ${img} | [${celda(f.titulo)}](${encodeURI(f.ruta)})<br>${celda(f.autor)} | ${celda(f.porque)} | ${celda(f.decide)} |\n`
  }
}
const espera = visibles('entrada').length
if (espera) avisos.push(`${espera} en entrada, pendientes de clasificar`)

const destino = raiz + 'README.md'
if (process.argv.includes('--revisar')) {
  if (!existsSync(destino) || readFileSync(destino, 'utf8') !== salida) problemas.push('README.md: la galería no está al día')
} else writeFileSync(destino, salida)
for (const p of problemas) console.error('✗ ' + p)
for (const a of avisos) console.log('· ' + a)
console.log(`${total} referencias, ${problemas.length} problemas`)
process.exitCode = problemas.length ? 1 : 0
