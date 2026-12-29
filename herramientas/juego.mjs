// Abre el juego en Godot para mirarlo sin jugar: fotos, comprobaciones y fluidez.
//   node herramientas/juego.mjs foto [ajustes]      una foto, o varias con --plan
//   node herramientas/juego.mjs revisar [escena...] que todo cargue y se pueda llegar a los sitios
//   node herramientas/juego.mjs medir [escena...]   milisegundos por cuadro a tres distancias
//   node herramientas/juego.mjs mapa <ajustes.json>  crea un mapa con el generador
//   node herramientas/juego.mjs skin [skin...]     fotos de la interfaz con cada skin, y si se lee bien
//   node herramientas/juego.mjs importar            que Godot cargue los modelos nuevos
//   node herramientas/juego.mjs suelto -- <...>     un guion propio, sin quitar el teclado a nadie
//   node herramientas/juego.mjs ayuda               todos los ajustes
// Las imágenes no se guardan en el repo: van a --a <carpeta> o a la carpeta temporal del sistema.
import { spawnSync } from 'node:child_process'
import { existsSync, mkdirSync, readFileSync, renameSync, statSync, writeFileSync } from 'node:fs'
import { homedir, tmpdir } from 'node:os'
import { join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { parseArgs } from 'node:util'

const RAIZ = fileURLToPath(new URL('..', import.meta.url))
const AYUDA = `node herramientas/juego.mjs <orden>

foto       Una foto por cada escena, estilo, personaje y gesto pedidos. Si hay varias, también hoja.png.
  --escena claro,mapa-2     escenas de mundo/ (por defecto, claro)
  --estilo aerografo,...    estilos de estilos/
  --personaje marga,...     modelos de assets/modelos que sepan caminar
  --asset seta,cabina       cualquier modelo, solo y sin nada alrededor
  --gesto saludar,...       gestos; con «todos», los que tenga el personaje
  --en=x,z                  lleva ahí al personaje y a la cámara
  --mira Cabina | =x,z      mueve solo la cámara: nombre de un nodo de la escena, o un punto
  --metros 12               metros de alto que se ven
  --giro 40                 grados que se gira el personaje respecto a la cámara (0 = de frente)
  --espera 40               cuadros antes de la foto (30 por segundo)
  --plan fotos.json         lista de fotos: [{"nombre","escena","estilo","personaje","asset","gesto","en":[x,z],"mira","metros","giro","espera"}]
  --contra <carpeta>        compara con las fotos del mismo nombre de otra vez y dice cuánto cambian
revisar    Guiones, escenas, mapas, estilos y modelos. Falla si algo está mal.
  --plano                   además, un plano de cada escena; en rojo, lo pisable a lo que no se llega
medir      Fluidez con la ventana a --tamano 1920x1080 (por defecto)
mapa       Crea la escena, su terreno y sus ajustes en mundo/, con el nombre del archivo. Nunca pisa otro
skin       Fotos de la interfaz con cada skin de interfaz/skins (por defecto, todas). Falla si algo cuesta leer
  --pantalla pausa,ajustes  pantallas (por defecto, muestra y pausa)
  --lab                     además, una foto del UI Lab
importar   Hace falta tras generar un modelo nuevo, si el editor de Godot no está abierto
suelto     Godot con las opciones que van tras «--», para un guion propio: suelto -- --path . -s prueba.gd
           Las ventanas quedan detrás y no quitan el teclado. No abras Godot directamente para probar

Comunes: --a <carpeta de salida>. Con coordenadas negativas hace falta el signo igual: --en=-12,4
Godot se busca en Aplicaciones y en Descargas; si está en otro sitio, variable GODOT.`

const salir = t => { console.error(t); process.exit(1) }
let args
try {
  args = parseArgs({
    allowPositionals: true,
    options: {
      ...Object.fromEntries(['escena', 'estilo', 'personaje', 'asset', 'gesto', 'en', 'mira', 'metros', 'giro', 'espera', 'plan', 'contra', 'a', 'tamano', 'pantalla'].map(k => [k, { type: 'string' }])),
      plano: { type: 'boolean' },
      lab: { type: 'boolean' },
    },
  })
} catch (e) { salir(`${e.message}\n\n${AYUDA}`) }
const { values: v, positionals: [orden = 'ayuda', ...escenas] } = args

function godot() {
  const app = 'Godot.app/Contents/MacOS/Godot'
  const ruta = [process.env.GODOT, join('/Applications', app), join(homedir(), 'Applications', app), join(homedir(), 'Downloads', app)].find(r => r && existsSync(r))
  return ruta ?? salir('No encuentro Godot. Indica dónde está con la variable GODOT.')
}

/** Entorno para que las ventanas de prueba no pasen al frente ni quiten el teclado: en macOS, Godot se activa solo y ningún ajuste suyo lo evita. */
function sinFoco() {
  if (process.platform !== 'darwin') return process.env
  const fuente = join(RAIZ, 'herramientas/juego/sinfoco.m')
  const lib = join(tmpdir(), 'tory1-sinfoco.dylib')
  if (!existsSync(lib) || statSync(lib).mtimeMs < statSync(fuente).mtimeMs) {
    const nueva = `${lib}.${process.pid}`
    const r = spawnSync('clang', ['-dynamiclib', '-fobjc-arc', '-arch', 'arm64', '-arch', 'x86_64', '-framework', 'AppKit', '-o', nueva, fuente], { encoding: 'utf8' })
    if (r.status !== 0) salir(`No abro Godot, porque quitaría el teclado: no se puede compilar sinfoco.m. ${r.error?.message ?? r.stderr}`)
    renameSync(nueva, lib)
  }
  return { ...process.env, DYLD_INSERT_LIBRARIES: lib }
}

/** Ejecuta un guion de herramientas/juego. Devuelve si ha ido bien; los errores de Godot cuentan como fallo. */
function lanzar(guion, datos, opciones = []) {
  const pedido = join(salida, `.${guion}.json`)
  writeFileSync(pedido, JSON.stringify(datos))
  const r = spawnSync(godot(), ['--path', RAIZ, ...opciones, '-s', join(RAIZ, `herramientas/juego/${guion}.gd`), '--', pedido, salida],
    { env: opciones.includes('--headless') ? process.env : sinFoco(), encoding: 'utf8', timeout: 540_000, maxBuffer: 1 << 26 })
  if (r.error) salir(`Godot no ha terminado: ${r.error.message}`)
  const lineas = `${r.stdout}\n${r.stderr}`.split('\n')
  for (const l of lineas) if (l.startsWith('> ') && l !== '> FIN') console.log(l.slice(2))
  const errores = []
  lineas.forEach((l, i) => { if (/^(SCRIPT |SHADER |USER )?ERROR:/.test(l)) errores.push(l + (/^\s+at:/.test(lineas[i + 1] ?? '') ? ` (${lineas[i + 1].trim()})` : '')) })
  for (const e of [...new Set(errores)].slice(0, 15)) console.error(e)
  const acabado = lineas.includes('> FIN')
  if (!acabado) console.error('El guion no ha llegado al final.')
  return acabado && r.status === 0 && !errores.length
}

const lista = t => t?.split(',').map(x => x.trim()).filter(Boolean) ?? [undefined]
const punto = t => {
  const p = t.split(',').map(Number)
  return p.length === 2 && p.every(Number.isFinite) ? p : null
}
const numero = k => v[k] === undefined ? undefined : Number.isFinite(+v[k]) ? +v[k] : salir(`--${k} tiene que ser un número`)
const salida = resolve(v.a ?? join(tmpdir(), 'tory1-juego'))
if (orden !== 'ayuda') mkdirSync(salida, { recursive: true })

if (orden === 'foto') {
  let fotos
  if (v.plan) {
    try { fotos = JSON.parse(readFileSync(v.plan, 'utf8')) } catch (e) { salir(`No se puede leer ${v.plan}: ${e.message}`) }
    if (!Array.isArray(fotos) || !fotos.length) salir('El plan tiene que ser una lista de fotos.')
  } else {
    const en = v.en === undefined ? undefined : punto(v.en) ?? salir('--en se escribe x,z')
    fotos = lista(v.escena).flatMap(escena => lista(v.estilo).flatMap(estilo => lista(v.personaje).flatMap(personaje => lista(v.asset).flatMap(asset => lista(v.gesto).map(gesto => ({
      nombre: [escena, estilo, personaje, asset, gesto].filter(Boolean).join('-') || 'foto',
      escena, estilo, personaje, asset, gesto, en, mira: v.mira && (punto(v.mira) ?? v.mira),
      metros: numero('metros'), giro: numero('giro'), espera: numero('espera'),
    }))))))
  }
  // A ritmo fijo, la misma foto sale igual cada vez y se puede comparar.
  const bien = lanzar('foto', { fotos, contra: v.contra ? resolve(v.contra) : '' }, ['--fixed-fps', '30', '--resolution', '1280x720'])
  process.exitCode = bien ? 0 : 1
} else if (orden === 'revisar') {
  const bien = lanzar('revisar', { escenas, plano: !!v.plano }, ['--headless'])
  let modelos = true
  if (!escenas.length) {
    if (existsSync(join(RAIZ, 'node_modules/three'))) {
      for (const h of ['assets', 'banco']) modelos = spawnSync(process.execPath, [join(RAIZ, `herramientas/${h}.mjs`), '--revisar'], { stdio: 'inherit' }).status === 0 && modelos
    } else console.log('Modelos sin revisar: falta npm install')
  }
  console.log(bien && modelos ? 'Todo bien' : 'Hay cosas que arreglar')
  process.exitCode = bien && modelos ? 0 : 1
} else if (orden === 'medir') {
  const tamano = v.tamano ?? '1920x1080'
  if (!/^\d+x\d+$/.test(tamano)) salir('--tamano se escribe 1920x1080')
  process.exitCode = lanzar('medir', { escenas }, ['--disable-vsync', '--resolution', tamano]) ? 0 : 1
} else if (orden === 'skin') {
  const pantallas = v.pantalla ? lista(v.pantalla) : []
  process.exitCode = lanzar('skin', { skins: escenas, pantallas, lab: !!v.lab }, ['--resolution', v.tamano ?? '1440x900']) ? 0 : 1
} else if (orden === 'mapa' || orden === 'importar') {
  if (orden === 'mapa' && !escenas.length) salir('Falta el archivo de ajustes.')
  const que = orden === 'mapa' ? ['-s', 'addons/mapas/crear.gd', '--', ...escenas.map(e => resolve(e))] : ['--import']
  const r = spawnSync(godot(), ['--headless', '--path', RAIZ, ...que], { encoding: 'utf8', timeout: 540_000, maxBuffer: 1 << 26 })
  const lineas = `${r.stdout}\n${r.stderr}`.split('\n').filter(l => /ERROR:|^res:|No se ha podido/.test(l))
  if (lineas.length) console.log(lineas.join('\n'))
  const bien = !r.error && r.status === 0 && !lineas.some(l => l.includes('ERROR:'))
  if (orden === 'importar') console.log(bien ? 'Importado' : 'No se ha importado todo')
  process.exitCode = bien ? 0 : 1
} else if (orden === 'suelto') {
  if (!escenas.length) salir('Faltan las opciones de Godot: suelto -- --path . -s prueba.gd')
  const r = spawnSync(godot(), escenas, { env: sinFoco(), stdio: ['ignore', 'inherit', 'inherit'], timeout: 540_000 })
  if (r.error) salir(`Godot no ha terminado: ${r.error.message}`)
  process.exitCode = r.status ?? 1
} else if (orden === 'ayuda') console.log(AYUDA)
else salir(AYUDA)
