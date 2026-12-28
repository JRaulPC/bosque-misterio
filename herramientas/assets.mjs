// Convierte las recetas de assets/recetas/*.json en modelos assets/modelos/*.glb para Godot.
//   npm install     (solo la primera vez)
//   npm run assets                      todas
//   npm run assets -- marga zorro       solo esas
//   npm run assets -- --formato         explica cómo se escribe una receta: lo mismo que lee Claude en el generador
//   npm run assets -- --revisar         no escribe: falla si algún modelo no corresponde a su receta
import { existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import * as T from 'three'
import { GLTFExporter } from 'three/examples/jsm/exporters/GLTFExporter.js'
import '../taller/plastilina.js'
import '../taller/persona.js'
import '../taller/asset.js'

// GLTFExporter espera la API de archivos del navegador.
globalThis.FileReader ??= class { readAsArrayBuffer(b) { b.arrayBuffer().then(r => { this.result = r; this.onloadend?.() }) } }
const As = crearAssets(T)
if (process.argv.includes('--formato')) { console.log(As.peticion({ texto: '(aquí, lo que haya pedido la persona)' })); process.exit() }
const raiz = fileURLToPath(new URL('../assets/', import.meta.url))
mkdirSync(raiz + 'recetas', { recursive: true }); mkdirSync(raiz + 'modelos', { recursive: true })
console.warn = () => {} // avisos del exportador que no afectan a Godot
/** Mismo modelo, aunque otro ordenador haya redondeado distinto el último decimal. */
function iguales(a, b) {
  if (a.equals(b)) return true
  const partes = g => { const n = g.readUInt32LE(12); return [JSON.stringify(JSON.parse(g.toString('utf8', 20, 20 + n)), (_, v) => typeof v === 'number' ? +v.toFixed(5) : v), g.subarray(20 + n)] }
  const [ja, ba] = partes(a), [jb, bb] = partes(b)
  if (ja !== jb || ba.length !== bb.length) return false
  for (let i = 0; i + 4 <= ba.length; i += 4) {
    if (ba.readUInt32LE(i) === bb.readUInt32LE(i)) continue
    const x = ba.readFloatLE(i), y = bb.readFloatLE(i)
    if (!(Math.abs(x) > 1e-30 || Math.abs(y) > 1e-30) || !(Math.abs(x - y) < 1e-4)) return false
  }
  return true
}
const revisar = process.argv.includes('--revisar'), pedidas = process.argv.slice(2).filter(a => !a.startsWith('--')).map(a => a.replace(/\.json$/, ''))
let n = 0, mal = 0
for (const p of pedidas) if (!existsSync(`${raiz}recetas/${p}.json`)) { mal++; console.error(`✗ ${p}: no hay receta`) }
for (const f of readdirSync(raiz + 'recetas').filter(f => f.endsWith('.json') && (!pedidas.length || pedidas.includes(f.slice(0, -5)))).sort()) {
  try {
    const x = JSON.parse(readFileSync(raiz + 'recetas/' + f, 'utf8'))
    if (!As.TIPOS[x.tipo]) throw new Error('no es una receta')
    const m = As.paraExportar(x), glb = await new GLTFExporter().parseAsync(m.raiz, { binary: true, animations: m.animations })
    const ruta = raiz + 'modelos/' + f.replace(/\.json$/, '.glb'), datos = Buffer.from(glb)
    if (!revisar) writeFileSync(ruta, datos)
    else if (!existsSync(ruta) || !iguales(readFileSync(ruta), datos)) throw new Error('el modelo no corresponde a la receta: npm run assets -- ' + f.slice(0, -5))
    n++
  } catch (e) { mal++; console.error(`✗ ${f}: ${e.message}`) }
}
console.log(`${n} modelos ${revisar ? 'al día' : 'creados'}, ${mal} con problemas`)
process.exitCode = mal ? 1 : 0
