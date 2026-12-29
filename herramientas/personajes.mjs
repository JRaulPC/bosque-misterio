// Personajes: su personalidad, sus frases, sus referencias y sus modelos, en personajes/<nombre>/.
//   npm run -s personajes                                   quién hay
//   npm run -s personajes -- ver marga                      todo lo que se sabe
//   npm run -s personajes -- crear "Nombre"                 carpeta nueva
//   npm run -s personajes -- rasgo marga "Desconfía"        añade un rasgo
//   npm run -s personajes -- cambiar-rasgo marga 2 "…"      cambia el rasgo 2; lo que decía se conserva
//   npm run -s personajes -- quitar-rasgo marga 2           lo pasa a «antes»
//   npm run -s personajes -- voz marga "…"                  cómo habla; «descripcion» y «nombre» van igual
//   npm run -s personajes -- frase marga "…" [momento]      añade una frase; cambiar-frase y quitar-frase, con su número
//   npm run -s personajes -- animo marga 2 triste           con qué ánimo dice la frase 2; sin ánimo, neutro
//   npm run -s personajes -- imagen marga triste foto.png   la imagen que sale cuando habla así; quitar-imagen marga triste
//   npm run -s personajes -- sin-fondo marga triste         quita el fondo a esa imagen; la de antes va a la papelera
//   npm run -s personajes -- referencia marga foto.jpg      copia una imagen a sus referencias
//   npm run -s personajes -- modelo marga [habla]           rehace el .glb desde receta.json o habla.json
import { readFileSync } from 'node:fs'
import { basename } from 'node:path'
import { quitarFondo } from './comun/sinfondo.mjs'
import { aplicar, crear, guardarHabla, guardarImagen, guardarModelo, ids, leer, listar, ruta } from './comun/personajes.mjs'

const [orden = 'lista', id, a, b] = process.argv.slice(2)
function ver(p) {
  const l = (t, x) => x.length ? `\n${t}\n${x.join('\n')}` : `\n${t}: nada todavía`
  console.log(`${p.nombre} (personajes/${p.id}, ${p.tipo})\n${p.descripcion}` + l('Personalidad', p.rasgos.map((r, i) => `  ${i + 1}. ${r.texto}  [desde ${r.desde}]`)) + (p.voz ? `\n\nCómo habla: ${p.voz}` : '')
    + l('Frases', p.frases.map((f, i) => `  ${i + 1}. ${f.momento ? `(${f.momento}) ` : ''}${f.animo ? `[${f.animo}${p.animos[f.animo] ? '' : ', sin imagen'}] ` : ''}${f.texto}`)) + (p.antiguos.length ? l('Antes', p.antiguos.map(r => `  ${r.texto}  [${r.desde} a ${r.hasta}]`)) : '')
    + `\n\nReferencias: ${p.referencias.join(', ') || 'ninguna'}\nModelo: ${p.receta ? 'sí' : 'no'} · Al hablar: ${Object.keys(p.animos).join(', ') || `sin imágenes, sale ${p.habla ? 'su otro modelo' : 'el modelo'}`}${Object.keys(p.animos).length && !p.animos.neutro ? ' (falta neutro)' : ''}`)
}
const HACER = {
  lista: () => { for (const p of listar()) console.log(`${p.id}  ${p.nombre}: ${p.rasgos.length} rasgos, ${p.frases.length} frases, ${p.referencias.length} referencias, ${Object.keys(p.animos).length} imágenes al hablar${p.receta ? '' : ', sin modelo'}`) },
  ver: () => ver(leer(id)), crear: () => ver(crear(id)),
  rasgo: () => ver(aplicar(id, { op: 'rasgo', texto: a })), 'cambiar-rasgo': () => ver(aplicar(id, { op: 'rasgo.cambiar', rasgo: a, texto: b })), 'quitar-rasgo': () => ver(aplicar(id, { op: 'rasgo.quitar', rasgo: a })),
  frase: () => ver(aplicar(id, { op: 'frase', texto: a, momento: b })), 'cambiar-frase': () => ver(aplicar(id, { op: 'frase.cambiar', frase: a, texto: b })), 'quitar-frase': () => ver(aplicar(id, { op: 'frase.quitar', frase: a })),
  animo: () => ver(aplicar(id, { op: 'frase.cambiar', frase: a, animo: b ?? '' })), imagen: () => ver(guardarHabla(id, a, readFileSync(b))), 'quitar-imagen': () => ver(aplicar(id, { op: 'imagen.quitar', animo: a })),
  'sin-fondo': async () => { const f = leer(id).animos[a ?? 'neutro']; if (!f) throw new Error(`No hay imagen de «${a ?? 'neutro'}».`); ver(guardarHabla(id, a ?? 'neutro', await quitarFondo(readFileSync(ruta(id, 'hablar', f))))) },
  referencia: () => ver(guardarImagen(id, 'referencias', basename(a), readFileSync(a))),
  modelo: async () => { const p = leer(id), papel = a ?? 'modelo', r = papel === 'habla' ? p.habla : p.receta; if (!r) throw new Error(`${p.nombre} no tiene esa receta.`); await guardarModelo(id, papel, r); console.log(`personajes/${id}/${papel}.glb`) },
}
for (const c of ['voz', 'descripcion', 'nombre']) HACER[c] = () => ver(aplicar(id, { op: 'poner', campo: c, valor: a }))
try { if (!Object.hasOwn(HACER, orden)) throw new Error(`No conozco «${orden}». Personajes: ${ids().join(', ')}. Órdenes: ${Object.keys(HACER).join(', ')}.`); await HACER[orden]() } catch (e) { console.error(`✗ ${e.message}`); process.exitCode = 1 }
