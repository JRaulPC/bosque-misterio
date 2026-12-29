// De una receta a un .glb. Lo usan assets.mjs, personajes.mjs y el servidor del taller.
import * as T from 'three'
import { GLTFExporter } from 'three/examples/jsm/exporters/GLTFExporter.js'
import '../../taller/plastilina.js'
import '../../taller/persona.js'
import '../../taller/humano-datos.js'
import '../../taller/humano.js'
import '../../taller/asset.js'

// GLTFExporter espera la API de archivos del navegador.
globalThis.FileReader ??= class { readAsArrayBuffer(b) { b.arrayBuffer().then(r => { this.result = r; this.onloadend?.() }) } }
export const As = crearAssets(T)

export async function construir(receta) {
  if (!As.TIPOS[receta?.tipo]) throw new Error('no es una receta')
  const avisar = console.warn; console.warn = () => {} // avisos del exportador que no afectan a Godot
  try { const m = As.paraExportar(receta); return Buffer.from(await new GLTFExporter().parseAsync(m.raiz, { binary: true, animations: m.animations })) } finally { console.warn = avisar }
}
/** Mismo modelo, aunque otro ordenador haya redondeado distinto el último decimal. */
export function iguales(a, b) {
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
