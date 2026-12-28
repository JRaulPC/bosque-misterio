// Convierte las recetas de assets/recetas/*.json en modelos assets/modelos/*.glb para Godot.
//   npm install     (solo la primera vez)
//   npm run assets
import { mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import * as T from 'three'
import { GLTFExporter } from 'three/examples/jsm/exporters/GLTFExporter.js'
import '../taller/plastilina.js'
import '../taller/persona.js'
import '../taller/asset.js'

// GLTFExporter espera la API de archivos del navegador.
globalThis.FileReader ??= class { readAsArrayBuffer(b) { b.arrayBuffer().then(r => { this.result = r; this.onloadend?.() }) } }
const As = crearAssets(T), raiz = fileURLToPath(new URL('../assets/', import.meta.url))
mkdirSync(raiz + 'recetas', { recursive: true }); mkdirSync(raiz + 'modelos', { recursive: true })
let n = 0, mal = 0
for (const f of readdirSync(raiz + 'recetas').filter(f => f.endsWith('.json')).sort()) {
  try {
    const x = JSON.parse(readFileSync(raiz + 'recetas/' + f, 'utf8'))
    if (!As.TIPOS[x.tipo]) throw new Error('no es una receta')
    const m = As.paraExportar(x), glb = await new GLTFExporter().parseAsync(m.raiz, { binary: true, animations: m.animations })
    writeFileSync(raiz + 'modelos/' + f.replace(/\.json$/, '.glb'), Buffer.from(glb)); n++
  } catch (e) { mal++; console.error(`✗ ${f}: ${e.message}`) }
}
console.log(`${n} modelos creados, ${mal} con problemas`)
process.exitCode = mal ? 1 : 0
