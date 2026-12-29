// Convierte las recetas en modelos .glb para Godot: las de assets/recetas/ y las de cada personaje, en personajes/<nombre>/.
//   npm install     (solo la primera vez)
//   npm run assets                      todas
//   npm run assets -- marga zorro       solo esas
//   npm run assets -- --formato         explica cómo se escribe una receta: lo mismo que lee Claude en el generador
//   npm run assets -- --revisar         no escribe: falla si algún modelo no corresponde a su receta
import { existsSync, readdirSync, readFileSync, writeFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import { As, construir, iguales } from './comun/modelos.mjs'
import { CARPETA, ids } from './comun/personajes.mjs'

if (process.argv.includes('--formato')) { console.log(As.peticion({ texto: '(aquí, lo que haya pedido la persona)' })); process.exit() }
const raiz = fileURLToPath(new URL('../assets/', import.meta.url))
const revisar = process.argv.includes('--revisar'), pedidas = process.argv.slice(2).filter(a => !a.startsWith('--')).map(a => a.replace(/\.json$/, ''))
// [nombre, receta, modelo]
const todas = [
  ...readdirSync(raiz + 'recetas').filter(f => f.endsWith('.json')).map(f => f.slice(0, -5)).map(n => [n, `${raiz}recetas/${n}.json`, `${raiz}modelos/${n}.glb`]),
  ...ids().flatMap(n => [[n, `${CARPETA}${n}/receta.json`, `${CARPETA}${n}/modelo.glb`], [n, `${CARPETA}${n}/habla.json`, `${CARPETA}${n}/habla.glb`]]).filter(x => existsSync(x[1])),
].sort((a, b) => a[1] < b[1] ? -1 : 1)
let n = 0, mal = 0
for (const p of pedidas) if (!todas.some(x => x[0] === p)) { mal++; console.error(`✗ ${p}: no hay receta`) }
for (const [nombre, receta, modelo] of todas.filter(x => !pedidas.length || pedidas.includes(x[0]))) {
  try {
    const datos = await construir(JSON.parse(readFileSync(receta, 'utf8')))
    if (!revisar) writeFileSync(modelo, datos)
    else if (!existsSync(modelo) || !iguales(readFileSync(modelo), datos)) throw new Error('el modelo no corresponde a la receta: npm run assets -- ' + nombre)
    n++
  } catch (e) { mal++; console.error(`✗ ${nombre}: ${e.message}`) }
}
console.log(`${n} modelos ${revisar ? 'al día' : 'creados'}, ${mal} con problemas`)
process.exitCode = mal ? 1 : 0
