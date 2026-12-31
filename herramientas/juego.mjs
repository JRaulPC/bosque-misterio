// Abre el juego en Godot para mirarlo sin jugar: fotos, comprobaciones y fluidez.
//   node herramientas/juego.mjs foto [ajustes]      una foto, o varias con --plan
//   node herramientas/juego.mjs revisar [escena...] que todo cargue y se pueda llegar a los sitios
//   node herramientas/juego.mjs memoria             pruebas de la Memoria (nucleo/memoria.gd)
//   node herramientas/juego.mjs dialogos            pruebas de los diálogos y sus respuestas en pantalla (con --fotos, las fotos)
//   node herramientas/juego.mjs objetos [--fotos]   pruebas de la interacción con las cosas (mundo/prueba-objetos.tscn)
//   node herramientas/juego.mjs menu [--fotos]     girar la cámara, zoom, menú de pausa, guardar y cargar, y bolsa, con teclas de verdad
//   node herramientas/juego.mjs andar [--personaje ...] cuánto patina cada pie al caminar y correr (a 60 y a 15 cuadros), sentarse y levantarse
//   node herramientas/juego.mjs casa                recorre la casa amueblada (mundo/interiores/casa-tobias.tscn) caminando y usando todo
//   node herramientas/juego.mjs interiores          pruebas de los interiores de las casas y de entrar y salir
//   node herramientas/juego.mjs interior <nombre> --tipo torre --semilla 3   crea mundo/interiores/<nombre>.tscn
//   node herramientas/juego.mjs medir [escena...]   milisegundos por cuadro a tres distancias
//   node herramientas/juego.mjs mapa <ajustes.json>  crea un mapa con el generador
//   node herramientas/juego.mjs skin [skin...]     fotos de la interfaz con cada skin, y si se lee bien
//   node herramientas/juego.mjs importar            que Godot cargue los modelos nuevos
//   node herramientas/juego.mjs video <archivo>     convierte un vídeo a .ogv, el que lee Godot
//   node herramientas/juego.mjs suelto -- <...>     un guion propio, sin quitar el teclado a nadie
//   node herramientas/juego.mjs ayuda               todos los ajustes
// Las imágenes no se guardan en el repo: van a --a <carpeta> o a la carpeta temporal del sistema.
import { spawn, spawnSync } from 'node:child_process'
import { copyFileSync, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, renameSync, rmSync, statSync, writeFileSync } from 'node:fs'
import { homedir, tmpdir } from 'node:os'
import { basename, extname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { parseArgs } from 'node:util'
import { ids } from './comun/personajes.mjs'

const RAIZ = fileURLToPath(new URL('..', import.meta.url))
const AYUDA = `node herramientas/juego.mjs <orden>

foto       Una foto por cada escena, estilo, personaje y gesto pedidos. Si hay varias, también hoja.png.
  --escena claro,mapa-2     escenas de mundo/ (por defecto, claro)
  --estilo aerografo,...    estilos de estilos/
  --personaje marga,...     personajes/ y modelos de assets/ que sepan caminar
  --asset seta,cabina       cualquier modelo, solo y sin nada alrededor
  --gesto saludar,...       gestos; con «todos», los que tenga el personaje
  --en=x,z                  lleva ahí al personaje y a la cámara
  --mira Cabina | =x,z      mueve solo la cámara: nombre de un nodo de la escena, o un punto
  --metros 12               metros de alto que se ven
  --giro 40                 grados que se gira el personaje respecto a la cámara (0 = de frente)
  --espera 40               cuadros antes de la foto (30 por segundo)
  --plan fotos.json         lista de fotos: [{"nombre","escena","estilo","personaje","asset","gesto","en":[x,z],"mira","metros","giro","espera","abre","con":[{"asset","en":[x,z,y],"giro","abre"}]}]
                            "abre": 0 a 1, o {"puertaI": 1}: abre las partes móviles del modelo. "con": objetos junto al personaje
  --contra <carpeta>        compara con las fotos del mismo nombre de otra vez y dice cuánto cambian
revisar    Guiones, escenas, mapas, estilos, modelos y planos de casa. Falla si algo está mal.
  --plano                   además, un plano de cada escena; en rojo, lo pisable a lo que no se llega
memoria    Pruebas de la Memoria del mundo (nucleo/memoria.gd): datos, bolsa, condiciones, efectos y partidas. Falla si algo está mal
dialogos   Pruebas del motor de diálogos (nucleo/dialogo.gd, conversacion.gd): recorrido, archivos mal escritos, una conversación entera con teclas, ratón y mando simulados, y todos los personajes/*/dialogos/*.json. Falla si algo está mal
  --fotos                   en vez de las pruebas, fotos de las respuestas (3 y 5, una apagada, fondo claro y oscuro) a --tamano 1280x720 (por defecto)
objetos    Pruebas de la interacción (Interactor, Investigable y nucleo/cosas): qué cosa se elige, cada comportamiento con teclado, ratón y mando, y el estado al volver y al cargar. Falla si algo está mal
  --fotos                   además, fotos del botón, el armario, la carta y el aviso de la bolsa, a 1280x720 y 1920x1080
menu       Cámara (giro y zoom), menú de pausa, guardar, cargar y bolsa, en mundo/prueba-pueblo-vivo.tscn. Falla si algo está mal
  --fotos                   además, una foto de cada pantalla y del pueblo con la cámara a 0, 90, 180 y 270 grados
andar      Cómo anda el personaje en el juego (mundo/prueba-objetos.tscn): cuánto patina el pie de apoyo por paso y cuánto se hunde o flota, caminando y corriendo, a 60 y a 15 cuadros, y sentarse, levantarse, asiento ocupado o borrado, hablar sentado. Falla si algo se pasa del tope
  --personaje marga,...     personajes/ (por defecto, todos los que saben caminar)
  --velocidades 1.5,3.3     m/s con tope, caminando y corriendo (por defecto, 1.5 y 3.3); se miden además 2.4 y 4.6, sin tope
  --cuadros 60,15           cuadros por segundo del estilo (por defecto, los dos; 60 es sin saltos)
  --solo-andar | --solo-sentar   una sola parte
  --medir                   no comprueba topes: solo da los números (para comparar con otra versión)
casa       Recorre la casa amueblada de Tobías (mundo/interiores/casa-tobias.tscn) con físicas y teclas reales: que todo se alcanza, que ningún mueble tapa la puerta ni la escalera ni se atraviesa, los tres cajones, la llave y la carta cerradas, el camino del paraguas con guardado y carga, y que la luz se lee. Falla si algo está mal
interiores Pruebas de los 8 interiores (nucleo/interior.gd) y de entrar y salir (nucleo/viaje.gd): que cada puerta, ventana, chimenea, paso
           y escalera del plano esté en su pared, que se llegue a todas las estancias y pisos, que no se salga por ningún muro y el viaje de ida y vuelta
interior   Crea mundo/interiores/<nombre>.tscn, lista para jugar. Nunca pisa otra. Luego, en el editor, ponle los muebles dentro de Muebles
  --tipo torre              piedra, entramado, troncos, encalada, torre, paja, granero u horreo (por defecto, piedra)
  --semilla 3               la semilla de la casa (por defecto, 1)
  --vacia                   sin nadie: sin fuego ni luz dentro
medir      Fluidez con la ventana a --tamano 1920x1080 (por defecto)
mapa       Crea la escena, su terreno y sus ajustes en mundo/, con el nombre del archivo. Nunca pisa otro
skin       Fotos de la interfaz con cada skin de interfaz/skins (por defecto, todas). Falla si algo cuesta leer
  --pantalla pausa,ajustes  pantallas (por defecto, muestra y pausa)
  --lab                     además, una foto del UI Lab
importar   Hace falta tras generar un modelo nuevo, si el editor de Godot no está abierto
video      Convierte vídeos (mp4, mov…) a .ogv, el único que lee Godot, y los deja en cutscenes/ o en --a. Nunca pisa otro
suelto     Godot con las opciones que van tras «--», para un guion propio: suelto -- --path . -s prueba.gd
           Las ventanas no se ven ni quitan el teclado. No abras Godot directamente para probar

Comunes: --a <carpeta de salida>. Con coordenadas negativas hace falta el signo igual: --en=-12,4
Godot se busca en Aplicaciones y en Descargas; si está en otro sitio, variable GODOT.`

const salir = t => { console.error(t); process.exit(1) }
let args
try {
  args = parseArgs({
    allowPositionals: true,
    options: {
      ...Object.fromEntries(['escena', 'estilo', 'personaje', 'asset', 'gesto', 'en', 'mira', 'metros', 'giro', 'espera', 'plan', 'contra', 'a', 'tamano', 'pantalla', 'tipo', 'semilla', 'velocidades', 'cuadros'].map(k => [k, { type: 'string' }])),
      plano: { type: 'boolean' },
      fotos: { type: 'boolean' },
      vacia: { type: 'boolean' },
      medir: { type: 'boolean' },
      'solo-andar': { type: 'boolean' },
      'solo-sentar': { type: 'boolean' },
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
function lanzar(guion, datos, opciones = [], previstos = null) {
  const pedido = join(salida, `.${guion}.json`)
  writeFileSync(pedido, JSON.stringify(datos))
  const r = spawnSync(godot(), ['--path', RAIZ, ...opciones, '-s', join(RAIZ, `herramientas/juego/${guion}.gd`), '--', pedido, salida],
    { env: opciones.includes('--headless') ? process.env : sinFoco(), encoding: 'utf8', timeout: 540_000, maxBuffer: 1 << 26 })
  if (r.error) salir(`Godot no ha terminado: ${r.error.message}`)
  const lineas = `${r.stdout}\n${r.stderr}`.split('\n')
  for (const l of lineas) if (l.startsWith('> ') && l !== '> FIN') console.log(l.slice(2))
  const errores = []
  // Errores que el guion provoca a propósito: no son fallos, pero tienen que salir tantos como dice «> previstos N».
  const dicho = previstos && lineas.find(l => l.startsWith('> previstos '))
  const salieron = previstos ? lineas.filter(l => previstos.test(l)).length : 0
  if (previstos && dicho && salieron !== +dicho.slice(12)) errores.push(`ERROR: salieron ${salieron} avisos esperados y la prueba preveía ${+dicho.slice(12)}`)
  lineas.forEach((l, i) => { if (!(previstos && previstos.test(l)) && /^(SCRIPT |SHADER |USER )?ERROR:/.test(l)) errores.push(l + (/^\s+at:/.test(lineas[i + 1] ?? '') ? ` (${lineas[i + 1].trim()})` : '')) })
  for (const e of [...new Set(errores)].slice(0, 15)) console.error(e)
  const acabado = lineas.includes('> FIN')
  if (!acabado) console.error(`El guion no ha llegado al final (salida ${r.status}, señal ${r.signal}). Lo último que ha dicho Godot:\n${lineas.filter(l => l.trim()).slice(-12).join('\n')}`)
  return acabado && r.status === 0 && !errores.length
}

/** ffmpeg de Homebrew no sabe hacer .ogv, pero Godot sí: ffmpeg saca los cuadros y el sonido, y Godot los graba en un proyecto temporal. */
function convertir(archivo) {
  const origen = resolve(archivo)
  if (!existsSync(origen)) salir(`No existe ${origen}`)
  const destino = join(salida, `${basename(origen, extname(origen))}.ogv`)
  if (existsSync(destino)) salir(`Ya existe ${destino}. Cambia el nombre del vídeo o borra el otro.`)
  const dir = mkdtempSync(join(tmpdir(), 'tory1-video-'))
  // salir() termina el proceso sin pasar por el finally: la carpeta con los cuadros se borra antes.
  const parar = t => { rmSync(dir, { recursive: true, force: true }); salir(t) }
  try {
    // 30 cuadros por segundo y, como mucho, 1280x720: es lo que Godot reproduce con soltura. Lados pares, que lo pide el formato.
    const ff = (...o) => spawnSync('ffmpeg', ['-v', 'error', '-y', '-i', origen, ...o], { encoding: 'utf8' })
    const r = ff('-an', '-vf', "fps=30,scale='min(1280,iw)':'min(720,ih)':force_original_aspect_ratio=decrease,scale=trunc(iw/2)*2:trunc(ih/2)*2,setsar=1", '-q:v', '2', join(dir, '%06d.jpg'))
    if (r.error) parar('Falta ffmpeg: brew install ffmpeg')
    const cuadros = readdirSync(dir).filter(f => f.endsWith('.jpg')).length
    if (r.status !== 0 || !cuadros) parar(`No se puede leer el vídeo: ${r.stderr}`)
    ff('-vn', '-ac', '2', '-ar', '48000', '-c:a', 'pcm_s16le', join(dir, 'sonido.wav')) // si no tiene sonido, no lo crea
    copyFileSync(join(RAIZ, 'herramientas/juego/video.gd'), join(dir, 'video.gd'))
    const medida = spawnSync('ffprobe', ['-v', 'error', '-show_entries', 'stream=width,height', '-of', 'csv=p=0:s=x', join(dir, '000001.jpg')], { encoding: 'utf8' }).stdout.trim()
    const [ancho, alto] = medida.split('x')
    writeFileSync(join(dir, 'project.godot'), `config_version=5\n[display]\nwindow/size/viewport_width=${ancho}\nwindow/size/viewport_height=${alto}\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n[editor]\nmovie_writer/video_quality=0.75\n`)
    const g = spawnSync(godot(), ['--path', dir, '--resolution', medida, '--fixed-fps', '30', '--write-movie', join(dir, 'salida.ogv'), '-s', 'video.gd', '--', dir, String(cuadros)],
      { env: sinFoco(), encoding: 'utf8', timeout: 540_000, maxBuffer: 1 << 26 })
    if (g.error || g.status !== 0 || !existsSync(join(dir, 'salida.ogv'))) parar(`Godot no ha podido grabarlo: ${g.error?.message ?? g.stderr}`)
    copyFileSync(join(dir, 'salida.ogv'), destino)
    console.log(`${destino} (${medida}, ${(cuadros / 30).toFixed(1)} s)`)
  } finally { rmSync(dir, { recursive: true, force: true }) }
}

/** `suelto` sin spawnSync: un error de guion en `_initialize` o tras un await no cierra Godot (sigue abierto hasta el tope de 9 minutos).
 *  Si tras un «SCRIPT ERROR:» Godot calla durante PAUSA ms, el guion ya no va a llegar a quit(): se cierra y se devuelve 1. */
function suelto(opciones, PAUSA = 5000) {
  return new Promise(fin => {
    const h = spawn(godot(), opciones, { env: sinFoco(), stdio: ['ignore', 'pipe', 'pipe'] })
    let fallo = false, espera
    const tope = setTimeout(() => h.kill(), 540_000)
    const mirar = (flujo, salida) => flujo.on('data', d => {
      salida.write(d)
      if (/^SCRIPT ERROR:/m.test(String(d))) fallo = true
      if (fallo) {
        clearTimeout(espera)
        espera = setTimeout(() => { console.error('El guion ha fallado y Godot sigue abierto sin hacer nada: lo cierro.'); h.kill() }, PAUSA)
      }
    })
    mirar(h.stdout, process.stdout)
    mirar(h.stderr, process.stderr)
    h.on('error', e => { clearTimeout(tope); clearTimeout(espera); console.error(`Godot no ha terminado: ${e.message}`); fin(1) })
    h.on('close', (codigo, senal) => { clearTimeout(tope); clearTimeout(espera); fin(fallo || senal ? 1 : codigo ?? 1) })
  })
}

const lista = t => t?.split(',').map(x => x.trim()).filter(Boolean) ?? [undefined]
const punto = t => {
  const p = t.split(',').map(Number)
  return p.length === 2 && p.every(Number.isFinite) ? p : null
}
const numero = k => v[k] === undefined ? undefined : Number.isFinite(+v[k]) ? +v[k] : salir(`--${k} tiene que ser un número`)
const salida = resolve(v.a ?? (orden === 'video' ? join(RAIZ, 'cutscenes') : join(tmpdir(), 'tory1-juego')))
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
    modelos = lanzar('planos', {}, ['--headless']) && modelos
    if (existsSync(join(RAIZ, 'node_modules/three'))) {
      for (const h of ['assets', 'banco']) modelos = spawnSync(process.execPath, [join(RAIZ, `herramientas/${h}.mjs`), '--revisar'], { stdio: 'inherit' }).status === 0 && modelos
    } else console.log('Modelos sin revisar: falta npm install')
  }
  console.log(bien && modelos ? 'Todo bien' : 'Hay cosas que arreglar')
  process.exitCode = bien && modelos ? 0 : 1
} else if (orden === 'memoria') {
  process.exitCode = lanzar('memoria', {}, ['--headless'], /^(ERROR|WARNING): Memoria:/) ? 0 : 1
} else if (orden === 'dialogos') {
  const tamano = v.tamano ?? '1280x720'
  if (!/^\d+x\d+$/.test(tamano)) salir('--tamano se escribe 1280x720')
  const previstos = /^(ERROR|WARNING): (Dialogo|Conversacion|Memoria|Npc)/
  process.exitCode = (v.fotos ? lanzar('dialogos', { fotos: true }, ['--fixed-fps', '30', '--resolution', tamano]) : lanzar('dialogos', { fotos: false }, ['--headless'], previstos)) ? 0 : 1
} else if (orden === 'objetos') {
  // La lógica necesita una ventana de verdad (sin ella el tamaño es 64x64 y los clics no aciertan). Los avisos «Cosa:» que provoca a propósito los cuenta (`previstos`).
  let bien = lanzar('objetos', { fotos: false }, ['--resolution', '1280x720'], /^WARNING: Cosa:/)
  if (v.fotos) for (const t of ['1280x720', '1920x1080']) bien = lanzar('objetos', { fotos: true }, ['--fixed-fps', '30', '--resolution', t]) && bien
  process.exitCode = bien ? 0 : 1
} else if (orden === 'andar') {
  const [vc = 1.5, vr = 3.3] = (v.velocidades ?? '').split(',').filter(Boolean).map(Number)
  const velocidades = { caminar: [{ v: vc, tope: true }, { v: 2.4 }], correr: [{ v: vr, tope: true }, { v: 4.6 }] }
  const personajes = v.personaje ? lista(v.personaje) : ids()
  const cuadros = (v.cuadros ?? '60,15').split(',').map(x => +x === 60 ? 0 : +x)
  // Con 60 cuadros por segundo no hay saltos: el estilo lo llama 0. El ritmo del motor va fijo para que dos medidas sean iguales.
  const pedido = { personajes, velocidades, cuadros, solo_medir: !!v.medir, andar: !v['solo-sentar'], sentar: !v['solo-andar'], carpeta: salida }
  process.exitCode = lanzar('andar', pedido, ['--headless', '--fixed-fps', '60', '--resolution', '1280x720'], /^WARNING: (Cosa|Npc|Asiento)/) ? 0 : 1
} else if (orden === 'menu') {
  process.exitCode = lanzar('menu', { fotos: !!v.fotos }, ['--fixed-fps', '60', '--resolution', '1280x720']) ? 0 : 1
} else if (orden === 'casa') {
  // Camina con teclas de verdad y mira la imagen: necesita ventana, no vale --headless.
  process.exitCode = lanzar('casa', {}, ['--fixed-fps', '60', '--resolution', '1280x720']) ? 0 : 1
} else if (orden === 'interiores') {
  process.exitCode = lanzar('interiores', {}, ['--headless', '--fixed-fps', '60'], /^(ERROR|WARNING): (Memoria|Viaje):/) ? 0 : 1
} else if (orden === 'interior') {
  const TIPOS = ['piedra', 'entramado', 'troncos', 'encalada', 'torre', 'paja', 'granero', 'horreo']
  const nombre = escenas[0]
  if (!nombre || !/^[a-z0-9][a-z0-9-]*$/.test(nombre)) salir('Falta el nombre (minúsculas, números y guiones): interior <nombre> --tipo torre')
  const tipo = TIPOS.includes(v.tipo ?? 'piedra') ? TIPOS.indexOf(v.tipo ?? 'piedra') : salir(`--tipo es uno de: ${TIPOS.join(', ')}`)
  const semilla = v.semilla === undefined ? 1 : /^\d+$/.test(v.semilla) ? +v.semilla : salir('--semilla tiene que ser un entero')
  const destino = join(RAIZ, 'mundo/interiores', `${nombre}.tscn`)
  if (existsSync(destino)) salir(`Ya existe ${destino}. Elige otro nombre o bórrala.`)
  let texto = readFileSync(join(RAIZ, 'mundo/interiores/plantilla.tscn'), 'utf8')
  texto = texto.replace(/^tipo = \d+$/m, `tipo = ${tipo}`).replace(/^semilla = \d+$/m, `semilla = ${semilla}${v.vacia ? '\nhabitada = false' : ''}`)
  // wx: si otra orden la creó entre tanto, falla en vez de pisarla.
  try { writeFileSync(destino, texto, { flag: 'wx' }) } catch (e) { salir(`No se ha podido crear ${destino}: ${e.message}`) }
  console.log(destino)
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
} else if (orden === 'video') {
  if (!escenas.length) salir('Falta el vídeo.')
  for (const e of escenas) convertir(e)
} else if (orden === 'suelto') {
  if (!escenas.length) salir('Faltan las opciones de Godot: suelto -- --path . -s prueba.gd')
  process.exitCode = await suelto(escenas)
} else if (orden === 'ayuda') console.log(AYUDA)
else salir(AYUDA)
