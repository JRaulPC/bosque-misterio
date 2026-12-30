// El taller: reúne las tres herramientas y lleva el estado de todas.
// Un elemento guarda qué estilo usa (`estiloId`), lo que cambia respecto a él (`cambios`, claves 'e.…'), lo suyo (`propios`) y su animación (`anim`).
// Cada edición es una foto completa de eso y sabe de cuál viene (`padre`): deshacer y volver atrás no borra lo que hubo después.
const $ = id => document.getElementById(id)
const nuevo = (tag, props = {}, ...hijos) => { const n = Object.assign(document.createElement(tag), props); n.append(...hijos); return n }
const clon = structuredClone, unico = () => `${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 8)}`
const limitar = (v, a, b) => Math.min(b, Math.max(a, v))
const leeLocal = k => { try { return JSON.parse(localStorage.getItem(k)) } catch { return null } }
const guardaLocal = (k, v) => { try { localStorage.setItem(k, JSON.stringify(v)) } catch {} }
const HERRAMIENTAS = {
  imagenes: { nombre: 'Imágenes', pagina: 'tramado.html', familia: 'trama', inicio: 'Blanco y negro' },
  modelos: { nombre: 'Modelos', pagina: 'generador.html', familia: 'mundo', inicio: 'Fantasma: luna' },
  mundo: { nombre: 'Mundo', pagina: 'laboratorio.html', familia: 'mundo', inicio: 'Fantasma: luna' },
  personajes: { nombre: 'Personajes', panel: true }, // no es un marco: lo dibuja personajes.js
}
const TOPE = 300 // ediciones que se guardan de cada elemento, sin contar las marcadas

function avisa(texto, boton, accion) {
  const p = $('aviso'); p.replaceChildren(texto); clearTimeout(avisa.r)
  if (boton) p.append(nuevo('button', { textContent: boton, onclick: () => { p.replaceChildren(); accion() } }))
  avisa.r = setTimeout(() => p.replaceChildren(), boton ? 12000 : 6000)
}

// ───────── Guardado, en IndexedDB
const abrirBase = (nombre, version, crear) => new Promise(ok => {
  try { const p = indexedDB.open(nombre, version); p.onupgradeneeded = () => crear(p.result); p.onsuccess = () => ok(p.result); p.onerror = p.onblocked = () => ok(null) } catch { ok(null) }
})
let base = null
const CAJONES = ['elementos', 'estilos', 'historias', 'imagenes']
const almacen = (cajon, modo, hacer, b = base) => new Promise(ok => {
  if (!b) return ok(null)
  try { const t = b.transaction(cajon, modo), r = hacer(t.objectStore(cajon)); t.oncomplete = () => ok(r?.result ?? true); t.onerror = t.onabort = () => ok(null) } catch { ok(null) }
})
const elementos = new Map(), estilos = new Map(), historias = new Map(), sucios = new Map()
let reloj = 0
function guardar(cajon, x) { sucios.set(cajon + x.id, [cajon, x]); clearTimeout(reloj); reloj = setTimeout(volcar, 250) }
async function volcar() {
  clearTimeout(reloj); const l = [...sucios.values()]; sucios.clear()
  const r = await Promise.all(l.map(([c, x]) => almacen(c, 'readwrite', s => s.put(x))))
  if (r.includes(null)) avisa('El navegador no ha podido guardar el último cambio. Haz una copia de seguridad antes de cerrar.')
}
addEventListener('pagehide', volcar); document.addEventListener('visibilitychange', () => { if (document.hidden) volcar() })

// ───────── Estado
let her = 'imagenes', autopunto = false, grabando = null, sonando = false, elegido = null, exportando = null
const abierto = leeLocal('taller-abierto') ?? {}, tiempos = new Map(), marcos = {}
const de = h => [...elementos.values()].filter(e => e.herramienta === h && !e.quitado).sort((a, b) => a.creado - b.creado)
const actual = (h = her) => { const e = elementos.get(abierto[h]); return e && !e.quitado ? e : de(h).at(-1) ?? null }
const params = (h = her) => marcos[h]?.params ?? new Map()
const idInicio = (familia, nombre) => `inicio:${familia}:${nombre}`
const estiloDe = e => estilos.get(e.estiloId) ?? estilos.get(idInicio(HERRAMIENTAS[e.herramienta].familia, HERRAMIENTAS[e.herramienta].inicio))
const delEstilo = e => ({ ...estiloDe(e)?.valores, ...e.cambios })
const tiempo = e => tiempos.get(e.id) ?? 0
const efectivo = (e, t = tiempo(e)) => ({ ...delEstilo(e), ...e.propios, ...Linea.evaluar(e.anim, t) })
/** Olvida los cambios que ya coinciden con el estilo. */
const limpiar = (e, st = estiloDe(e)) => { for (const k in e.cambios) if (Linea.igual(e.cambios[k], st?.valores[k])) delete e.cambios[k] }

// ───────── Ediciones
const historia = e => { let h = historias.get(e.id); if (!h) historias.set(e.id, h = { id: e.id, actual: null, entradas: [] }); return h }
const vigente = h => h.entradas.find(x => x.id === h.actual)
/** Guarda cómo está el elemento. Seguir moviendo lo mismo (`grupo`) alarga la edición en vez de crear otra. */
function registrar(e, etiqueta, grupo = null) {
  const h = historia(e), v = vigente(h), foto = { cuando: Date.now(), etiqueta, grupo, estiloId: estiloDe(e)?.id, estilo: delEstilo(e), propios: e.propios, anim: e.anim }
  if (grupo && v?.grupo === grupo && Date.now() - v.cuando < 1200 && v === h.entradas.at(-1)) Object.assign(v, clon(foto))
  else { const n = clon({ id: unico(), padre: h.actual, ...foto }); h.entradas.push(n); h.actual = n.id }
  const sobran = h.entradas.filter(x => !x.fija && x.id !== h.actual); for (const x of sobran.slice(0, Math.max(0, sobran.length - TOPE))) h.entradas.splice(h.entradas.indexOf(x), 1)
  e.cambiado = Date.now(); guardar('historias', h); guardar('elementos', e)
}
function volver(e, x) {
  if (!x) return
  parar(); e.estiloId = estilos.has(x.estiloId) ? x.estiloId : estiloDe(e).id
  Object.assign(e, { cambios: clon(x.estilo), propios: clon(x.propios), anim: clon(x.anim) }); limpiar(e)
  if (e.propios['r.nombre']) e.nombre = e.propios['r.nombre']
  const h = historia(e); h.actual = x.id; elegido = null; guardar('historias', h); guardar('elementos', e); mandar(e); pintarTodo(); pedirMini(e)
}
const deshacer = () => { const e = actual(); if (!e) return; const h = historia(e), p = h.entradas.find(x => x.id === vigente(h)?.padre); p ? volver(e, p) : avisa('No hay nada más que deshacer.') }
const rehacer = () => { const e = actual(); if (!e) return; const h = historia(e), s = h.entradas.findLast(x => x.padre === h.actual); s ? volver(e, s) : avisa('No hay nada que rehacer.') }

// ───────── Las herramientas, cada una en su marco
function marco(h) {
  if (marcos[h]) return marcos[h]
  const m = marcos[h] = { params: new Map(), cargado: null }
  m.nodo = nuevo('iframe', { src: HERRAMIENTAS[h].pagina + '#dentro', title: HERRAMIENTAS[h].nombre, allow: 'clipboard-write; autoplay' })
  m.listo = new Promise(ok => { m.alListo = ok }); m.enviar = (que, x = {}) => m.nodo.contentWindow.postMessage({ taller: 1, que, ...x }, '*')
  $('marcos').prepend(m.nodo); return m
}
addEventListener('message', ev => {
  const h = Object.keys(marcos).find(k => marcos[k].nodo.contentWindow === ev.source), m = ev.data
  if (h && m?.taller) MENSAJES[m.que]?.(m, h, marcos[h])
})
const pedidos = new Map(), avances = new Map()
const pedir = async (h, que, x = {}) => { const m = marco(h); await m.listo; return new Promise(ok => { const pedido = unico(); pedidos.set(pedido, ok); m.enviar(que, { pedido, ...x }) }) }
const MENSAJES = {
  listo(m, h, f) {
    const { familia } = HERRAMIENTAS[h]; f.defecto = m.defecto
    for (const [nombre, valores] of Object.entries(m.inicios)) { const id = idInicio(familia, nombre); estilos.set(id, { id, familia, nombre, valores, fijo: true }) }
    if (!f.hecho) { f.hecho = true; f.alListo() }
  },
  lista(m, h, f) { f.params = new Map(m.params.map(p => [p[0], p])); if (h === her) pintarLinea() },
  cargado(m, h, f) { f.cargado = m.id; const e = elementos.get(m.id); if (e && !e.foto) pedirMini(e) },
  cambio(m, h) { const e = elementos.get(m.id); if (e) alCambiar(e, m) },
  async nuevo(m, h) { const e = crear(h, m.nombre, { propios: { ...marcos[h].defecto && Linea.prefijar('p', Linea.quitar('p', marcos[h].defecto)), ...m.valores } }); if (m.fotos?.length) await almacen('imagenes', 'readwrite', s => s.put({ id: 'refs:' + e.id, fotos: m.fotos })) },
  imagenes(m) { anadirImagenes(m.archivos) },
  tiempo(m, h) { const e = actual(); if (h !== her || !e || !sonando) return; tiempos.set(e.id, m.t); pintarAguja() },
  fin(m) { const e = elementos.get(m.id); if (e) tiempos.set(e.id, m.t); parar() },
  tecla(m) { m.z ? (m.mayus ? rehacer() : deshacer()) : reproducir() },
  avance(m) { avances.get(m.pedido)?.(m); if (exportando === m.pedido) $('avance').value = m.v },
  hecho(m) { pedidos.get(m.pedido)?.(m); pedidos.delete(m.pedido); avances.delete(m.pedido) },
}
async function abrirElemento(e) {
  const h = her, m = marco(h); await m.listo; if (h !== her) return
  if (!e) { m.enviar('cargar', { id: null, valores: m.defecto, anim: Linea.nueva() }); m.cargado = null; return }
  limpiar(e)
  const blob = h === 'imagenes' ? (await almacen('imagenes', 'readonly', s => s.get(e.id)))?.blob ?? e.blob : undefined
  if (actual() === e && h === her) m.enviar('cargar', { id: e.id, valores: efectivo(e), anim: e.anim, t: tiempo(e), blob, video: !!e.video, rasgos: rasgosDe(e) })
}
/** Manda a la herramienta cómo tiene que estar el elemento donde está la aguja. */
function mandar(e) { const m = marcos[e.herramienta]; if (m?.hecho && e === actual(e.herramienta)) { m.enviar('anim', { id: e.id, anim: e.anim }); m.enviar('valores', { id: e.id, valores: efectivo(e), t: tiempo(e) }) } }
const minis = new Map()
function pedirMini(e) {
  clearTimeout(minis.get(e.id))
  minis.set(e.id, setTimeout(async () => {
    if (e !== actual() || marcos[her]?.cargado !== e.id) return
    if (sonando || exportando) return pedirMini(e)
    const r = await pedir(e.herramienta, 'foto', { lado: 1 }); if (!r.url || e !== actual()) return
    e.foto = r.url; guardar('elementos', e); pintarElementos()
  }, 700))
}

// ───────── Cambios que llegan de una herramienta
const coma = v => typeof v === 'number' ? v.toLocaleString('es', { maximumFractionDigits: 2 }) : v
function decir(p, v) { return p?.[2] === 'lista' ? p[3][v] ?? v : p?.[2] === 'si' ? (v ? 'sí' : 'no') : coma(v) }
const animable = p => p && !['p.desde', 'p.sonido'].includes(p[0]) && ['n', 'color', 'si', 'lista'].includes(p[2])
const cuadro = (e, t) => Math.round(limitar(t, 0, e.anim.dur) * e.anim.fps) / e.anim.fps
function alCambiar(e, { cambios, t }) {
  const P = params(e.herramienta), antes = efectivo(e, t ?? tiempo(e)), ks = Object.keys(cambios); let pistas = false
  for (const k of ks) {
    const v = cambios[k], tiene = e.anim.pistas[k]
    if (animable(P.get(k)) && (grabando || autopunto || tiene)) {
      pistas = true; let donde = grabando ? t ?? tiempo(e) : cuadro(e, t ?? tiempo(e))
      if (!tiene && donde > 0) Linea.fijar(e.anim, k, 0, antes[k], grabando ? 'lineal' : 'suave')
      if (grabando) { // lo que se mueve ahora sustituye a lo que hubiera en ese rato
        const desde = grabando.get(k)
        if (desde === undefined) { if (donde > 1 / e.anim.fps) Linea.fijar(e.anim, k, donde - 1 / e.anim.fps, antes[k], 'lineal') } else e.anim.pistas[k] = e.anim.pistas[k].filter(p => p.t <= desde || p.t > donde)
        grabando.set(k, donde)
      }
      Linea.fijar(e.anim, k, donde, v, grabando ? 'lineal' : 'suave')
      if (!grabando) elegido = { k, t: donde }
    } else if (k.startsWith('e.')) e.cambios[k] = v
    else e.propios[k] = v
  }
  if (e.video && 'p.desde' in cambios) { // se mueve el principio y el final se queda donde estaba
    e.anim.dur = Math.max(.5, +((antes['p.desde'] ?? 0) + e.anim.dur - cambios['p.desde']).toFixed(2))
    tiempos.set(e.id, cuadro(e, tiempo(e))); marcos[e.herramienta].enviar('anim', { id: e.id, anim: e.anim })
  }
  limpiar(e); if (cambios['r.nombre']) e.nombre = cambios['r.nombre']
  if (grabando) { pintarLinea(); return }
  if (pistas) marcos[e.herramienta].enviar('anim', { id: e.id, anim: e.anim })
  const h = historia(e), v = vigente(h), grupo = ks.join(), sigue = v?.grupo === grupo && Date.now() - v.cuando < 1200, p = P.get(ks[0])
  const punto = pistas ? ` en ${coma(cuadro(e, t ?? tiempo(e)))} s` : ''
  const desde = sigue ? alCambiar.desde : (alCambiar.desde = antes[ks[0]])
  const texto = ks.length === 1 && p ? (['texto', 'piezas', 'paleta'].includes(p[2]) ? p[1] : p[2] === 'color' ? `${p[1]}: ${cambios[ks[0]]}` : `${p[1]}: ${decir(p, desde)} → ${decir(p, cambios[ks[0]])}`) : ks.every(k => ['p.x', 'p.y'].includes(k)) ? 'Encuadre' : ks.includes('e.colores') ? 'Paleta' : `${ks.length} ajustes a la vez`
  registrar(e, texto + punto, grupo); pintarTodo(); pedirMini(e)
}

// ───────── Elementos
function crear(h, nombre, datos = {}) {
  const e = { id: unico(), herramienta: h, nombre, estiloId: idInicio(HERRAMIENTAS[h].familia, HERRAMIENTAS[h].inicio), cambios: {}, propios: {}, anim: Linea.nueva(), creado: Date.now() + elementos.size / 1000, ...clon(datos) }
  const previo = !datos.estiloId && actual(h); if (previo) Object.assign(e, { estiloId: previo.estiloId, cambios: clon(previo.cambios) }) // se sigue con el estilo que hay puesto
  elementos.set(e.id, e); abierto[h] = e.id; registrar(e, 'Creado'); if (h === her) elegir(e); return e
}
const esVideo = a => a.type.startsWith('video/') || /\.(mp4|m4v|mov|webm|mkv|ogv)$/i.test(a.name ?? '')
const VELOCIDADES = [8, 12, 15, 24, 25, 30, 60]
/** Lo que dura un vídeo y a cuántos cuadros por segundo va. Falla si el navegador no sabe leerlo. */
async function medirVideo(a) {
  const v = nuevo('video', { muted: true, playsInline: true, preload: 'auto' }), url = URL.createObjectURL(a)
  const espera = (que, ms) => new Promise((ok, mal) => { const r = setTimeout(() => mal(new Error(que)), ms); v.addEventListener(que, () => { clearTimeout(r); ok() }, { once: true }); v.addEventListener('error', () => { clearTimeout(r); mal(v.error) }, { once: true }) })
  try {
    const listo = espera('loadeddata', 15000); v.src = url; await listo
    if (!v.videoWidth) throw new Error('sin imagen')
    if (!Number.isFinite(v.duration)) { const p = espera('durationchange', 5000); v.currentTime = 1e9; await p; v.currentTime = 0 } // los grabados con el navegador no dicen cuánto duran
    if (!Number.isFinite(v.duration)) throw new Error('sin duración')
    const pasos = await new Promise(ok => { // el tiempo entre cuadros, viéndolo un momento
      const l = []; let antes = null; setTimeout(() => ok(l), 1500)
      const mira = (_, m) => { if (antes !== null && m.mediaTime > antes) l.push(m.mediaTime - antes); antes = m.mediaTime; l.length < 12 ? v.requestVideoFrameCallback(mira) : ok(l) }
      if (!v.requestVideoFrameCallback) return ok(l)
      v.requestVideoFrameCallback(mira); v.play().catch(() => ok(l))
    })
    const f = pasos.length ? 1 / pasos.sort((x, y) => x - y)[pasos.length >> 1] : 24
    return { dur: v.duration, fps: VELOCIDADES.reduce((x, y) => Math.abs(y - f) < Math.abs(x - f) ? y : x) }
  } finally { v.pause(); v.removeAttribute('src'); v.load(); URL.revokeObjectURL(url) }
}
async function anadirImagenes(archivos) {
  const fallos = []; let ultima = null
  for (const a of archivos) {
    let video = null
    if (esVideo(a)) { avisa(`Abriendo ${a.name}…`); try { video = await medirVideo(a) } catch { fallos.push(a.name || 'el vídeo'); continue } avisa('') }
    else try { (await createImageBitmap(a)).close() } catch { // el SVG no pasa por createImageBitmap
      try { const u = URL.createObjectURL(a), i = new Image(); i.src = u; await i.decode(); URL.revokeObjectURL(u) } catch { fallos.push(a.name || 'la imagen pegada'); continue }
    }
    const e = crearSinAbrir('imagenes', (a.name || 'Imagen pegada').replace(/\.[^.]+$/, ''), a, video); ultima = e
    if (!await almacen('imagenes', 'readwrite', s => s.put({ id: e.id, blob: a }))) avisa('El navegador no deja guardar este archivo: se perderá al cerrar.')
  }
  if (ultima) { her === 'imagenes' ? elegir(ultima) : cambiarHerramienta('imagenes') }
  if (fallos.length) avisa(`No se ha podido abrir: ${fallos.join(', ')}. Prueba con JPG, PNG o WebP; si es un vídeo, con MP4.`)
}
function crearSinAbrir(h, nombre, blob, video = null) {
  const previo = actual(h), e = { id: unico(), herramienta: h, nombre, estiloId: previo?.estiloId ?? idInicio(HERRAMIENTAS[h].familia, HERRAMIENTAS[h].inicio), cambios: clon(previo?.cambios ?? {}), propios: { 'p.zoom': 1, 'p.luz': 0, 'p.x': .5, 'p.y': .5 }, anim: Linea.nueva(), creado: Date.now() + elementos.size / 1000 }
  if (video) { e.video = video; Object.assign(e.propios, { 'p.desde': 0, 'p.sonido': true }); Object.assign(e.anim, { dur: Math.max(.5, +video.dur.toFixed(2)), fps: video.fps }) }
  Object.defineProperty(e, 'blob', { value: blob, enumerable: false }); elementos.set(e.id, e); abierto[h] = e.id; registrar(e, 'Creada'); return e
}
function elegir(e) { parar(); if (e) { abierto[her] = e.id; guardaLocal('taller-abierto', abierto) } elegido = null; abrirElemento(e); pintarTodo(); if (e) pedirMini(e) }
$('anadir').onclick = async () => {
  if (her === 'imagenes') return $('abrir').click()
  const m = marco(her); await m.listo; crear(her, her === 'modelos' ? m.defecto['r.nombre'] : `Escena ${de(her).length + 1}`, { propios: Linea.prefijar('p', Linea.quitar('p', m.defecto)), ...(her === 'modelos' && { propios: Object.fromEntries(Object.entries(m.defecto).filter(([k]) => !k.startsWith('e.'))) }) })
}
$('duplicar').onclick = async () => {
  const o = actual(), i = her === 'imagenes' && await almacen('imagenes', 'readonly', s => s.get(o.id)), id = unico()
  const blob = her === 'imagenes' && (i?.blob ?? o.blob)
  if (blob) await almacen('imagenes', 'readwrite', s => s.put({ id, blob }))
  const nombre = `${o.nombre} (copia)`, propios = { ...o.propios, ...(o.propios['r.nombre'] && { 'r.nombre': nombre }) }
  crear(her, nombre, { id, estiloId: o.estiloId, cambios: o.cambios, propios, anim: o.anim, foto: o.foto, ...(o.video && { video: o.video }) })
}
$('quitar').onclick = () => {
  const e = actual(), l = de(her), k = l.indexOf(e); e.quitado = Date.now(); guardar('elementos', e); elegir(l[k + 1] ?? l[k - 1] ?? null)
  avisa(`Quitado: ${e.nombre}.`, 'Recuperar', () => { delete e.quitado; guardar('elementos', e); if (e.herramienta === her) elegir(e) })
}
$('nombre').onchange = () => { const e = actual(), n = $('nombre').value.trim(); if (!n || n === e.nombre) return pintarElementos(); e.nombre = n; if (e.propios['r.nombre']) { e.propios['r.nombre'] = n; mandar(e) } registrar(e, `Nombre: ${n}`); pintarTodo() }
$('aImagen').onclick = async () => { const e = actual(), r = await pedir(her, 'foto'); if (r.blob) anadirImagenes([new File([r.blob], `${e.nombre}.png`, { type: 'image/png' })]) }

// ───────── Estilos
$('estilo').onchange = () => { const e = actual(), st = estilos.get($('estilo').value); e.estiloId = st.id; e.cambios = {}; registrar(e, `Estilo: ${st.nombre}`); mandar(e); pintarTodo(); pedirMini(e) }
$('sinCambios').onclick = () => { const e = actual(); e.cambios = {}; registrar(e, `Estilo ${estiloDe(e).nombre}, sin cambios`); mandar(e); pintarTodo(); pedirMini(e) }
$('alEstilo').onclick = () => {
  const e = actual(), st = estiloDe(e), otros = [...elementos.values()].filter(x => x !== e && !x.quitado && x.estiloId === st.id).length
  st.versiones = [...st.versiones ?? [], { cuando: Date.now(), valores: st.valores }].slice(-30); st.valores = delEstilo(e); e.cambios = {}
  guardar('estilos', st); registrar(e, `Guardado en el estilo ${st.nombre}`); pintarTodo(); avisa(`Estilo ${st.nombre} actualizado${otros ? `. Lo usan también ${otros} más` : ''}.`)
}
let nombrando = null
function pideNombre(valor, hacer) { nombrando = hacer; $('pideNombre').hidden = false; $('nombreEstilo').value = valor; $('nombreEstilo').focus(); $('nombreEstilo').select() }
$('pideNombre').onsubmit = ev => { ev.preventDefault(); const n = $('nombreEstilo').value.trim(); if (!n) return; $('pideNombre').hidden = true; nombrando(n) }
$('dejarlo').onclick = () => { $('pideNombre').hidden = true }
const estiloNuevo = (familia, nombre, valores) => { const st = { id: unico(), familia, nombre, valores: clon(valores), versiones: [], creado: Date.now() }; estilos.set(st.id, st); guardar('estilos', st); return st }
$('estiloNuevo').onclick = () => pideNombre('', n => { const e = actual(), st = estiloNuevo(HERRAMIENTAS[her].familia, n, delEstilo(e)); e.estiloId = st.id; e.cambios = {}; registrar(e, `Estilo nuevo: ${n}`); pintarTodo(); avisa(`Estilo guardado: ${n}.`) })
$('renombrarEstilo').onclick = () => { const st = estiloDe(actual()); pideNombre(st.nombre, n => { st.nombre = n; guardar('estilos', st); pintarTodo() }) }
$('estiloAntes').onclick = () => { // la que hay pasa a ser la anterior: pulsar dos veces vuelve a donde estabas
  const e = actual(), st = estiloDe(e), v = st.versiones.pop(); st.versiones.push({ cuando: Date.now(), valores: st.valores }); st.valores = v.valores; limpiar(e)
  guardar('estilos', st); registrar(e, `Estilo ${st.nombre}, versión anterior`); mandar(e); pintarTodo(); pedirMini(e)
}
$('quitarEstilo').onclick = () => { // quien lo usa se queda igual: sus valores pasan a ser cambios suyos
  const e = actual(), st = estiloDe(e), usan = [...elementos.values()].filter(x => x.estiloId === st.id)
  for (const x of usan) { x.cambios = { ...st.valores, ...x.cambios }; x.estiloId = idInicio(st.familia, HERRAMIENTAS[x.herramienta].inicio); limpiar(x); guardar('elementos', x) }
  estilos.delete(st.id); sucios.delete('estilos' + st.id); almacen('estilos', 'readwrite', s => s.delete(st.id)); registrar(e, `Estilo ${st.nombre} quitado`); pintarTodo()
  avisa(`Estilo quitado: ${st.nombre}.`, 'Recuperar', () => { estilos.set(st.id, st); guardar('estilos', st); for (const x of usan) { x.cambios = delEstilo(x); x.estiloId = st.id; limpiar(x); guardar('elementos', x) } pintarTodo() })
}

// ───────── Línea de tiempo
function parar() {
  if (!sonando) return
  sonando = false; const e = actual(); marcos[her]?.enviar('pausa')
  if (grabando && e) {
    const P = params(), ks = [...grabando.keys()]
    for (const k of ks) { const p = P.get(k), r = p?.[2] === 'n' ? Math.max(p[3][2], (p[3][1] - p[3][0]) * .008) : 1; e.anim.pistas[k] = Linea.simplificar(e.anim.pistas[k], r) }
    grabando = null
    if (ks.length) { registrar(e, `Grabado: ${ks.map(k => P.get(k)?.[1] ?? k).join(', ')}`); pedirMini(e) } else avisa('No has movido nada durante la grabación.')
  }
  grabando = null; if (e) { tiempos.set(e.id, cuadro(e, tiempo(e))); mandar(e) } pintarTodo()
}
function reproducir(vivo = false) {
  const e = actual(); if (!e || exportando) return
  if (sonando) return parar()
  if (marcos[her]?.cargado !== e.id) return
  if (tiempo(e) >= e.anim.dur - 1 / e.anim.fps) tiempos.set(e.id, 0)
  sonando = true; grabando = vivo ? new Map() : null; elegido = null
  marcos[her].enviar('reproducir', { anim: e.anim, desde: tiempo(e), grabar: vivo }); pintarLinea()
}
$('play').onclick = () => reproducir(); $('vivo').onclick = () => reproducir(true)
$('auto').onclick = () => { autopunto = !autopunto; pintarLinea() }
function irA(t) { const e = actual(); if (!e) return; if (sonando) parar(); tiempos.set(e.id, cuadro(e, t)); mandar(e); pintarAguja() }
$('inicio').onclick = () => irA(0)
const ajustarAnim = (c, texto) => { const e = actual(); if (!e) return; parar(); Object.assign(e.anim, c); tiempos.set(e.id, cuadro(e, tiempo(e))); registrar(e, texto); mandar(e); pintarTodo() }
$('dur').onchange = () => { const e = actual(), tope = e?.video ? Math.max(.5, +(e.video.dur - (e.propios['p.desde'] ?? 0)).toFixed(2)) : 60, v = limitar(+$('dur').value || 4, .5, tope); ajustarAnim({ dur: v }, `Duración: ${coma(v)} s`) }
$('fps').onchange = () => ajustarAnim({ fps: +$('fps').value }, `Cuadros por segundo: ${$('fps').value}`)
$('bucle').onchange = () => ajustarAnim({ bucle: $('bucle').checked }, $('bucle').checked ? 'Con bucle' : 'Sin bucle')
const elPunto = () => elegido && actual()?.anim.pistas[elegido.k]?.find(p => Math.abs(p.t - elegido.t) < 1e-3)
$('curva').append(...Object.entries(Linea.CURVAS).map(([v, t]) => nuevo('option', { value: v, textContent: t })))
$('curva').onchange = () => { const p = elPunto(), e = actual(); if (!p) return; p.c = $('curva').value; registrar(e, `Curva de ${params().get(elegido.k)?.[1]}`); mandar(e); pintarTodo() }
function quitarPunto() {
  const e = actual(), p = elPunto(); if (!p) return
  const { k } = elegido, l = e.anim.pistas[k] = e.anim.pistas[k].filter(x => x !== p); elegido = null
  if (!l.length) soltarPista(e, k, p.v); registrar(e, `Punto quitado de ${params().get(k)?.[1]}`); mandar(e); pintarTodo()
}
$('quitarPunto').onclick = quitarPunto
/** Al quitar una pista, el ajuste se queda en el valor que tenía. */
function soltarPista(e, k, v) { delete e.anim.pistas[k]; if (k.startsWith('e.')) e.cambios[k] = v; else e.propios[k] = v; limpiar(e) }

const sitio = (e, t) => `${t / e.anim.dur * 100}%`
function arrastrar(carril, alMover, alSoltar) {
  return ev => {
    ev.preventDefault(); const e = actual(), r = carril.getBoundingClientRect(), t = x => cuadro(e, (x.clientX - r.left) / r.width * e.anim.dur)
    const mueve = x => alMover(t(x)), suelta = () => { removeEventListener('pointermove', mueve); removeEventListener('pointerup', suelta); removeEventListener('pointercancel', suelta); for (const m of Object.values(marcos)) m.nodo.style.pointerEvents = ''; alSoltar?.() }
    for (const m of Object.values(marcos)) m.nodo.style.pointerEvents = 'none' // si no, el marco se queda con el ratón
    addEventListener('pointermove', mueve); addEventListener('pointerup', suelta); addEventListener('pointercancel', suelta); mueve(ev)
  }
}
function pintarLinea() {
  const e = actual(); $('linea').querySelectorAll('button,select,input').forEach(n => { n.disabled = !e })
  $('play').textContent = sonando && !grabando ? 'Pausa' : 'Reproducir'; $('vivo').setAttribute('aria-pressed', !!grabando); $('vivo').textContent = grabando ? '■ Parar' : '● Grabar en vivo'; $('auto').setAttribute('aria-pressed', autopunto)
  const p = elPunto(); $('delPunto').hidden = !p; if (p) $('curva').value = p.c
  if (!e) { $('pistas').replaceChildren(); $('ayuda').textContent = ''; $('hora').textContent = ''; return }
  $('dur').value = e.anim.dur; $('fps').value = e.anim.fps; $('bucle').checked = e.anim.bucle
  const P = params(), claves = Object.keys(e.anim.pistas), regla = nuevo('div', { className: 'carril' }), paso = e.anim.dur <= 6 ? .5 : e.anim.dur <= 15 ? 1 : e.anim.dur <= 90 ? 5 : e.anim.dur <= 600 ? 30 : 300
  for (let t = 0; t < e.anim.dur; t += paso) { const i = nuevo('i', { textContent: coma(t) }); i.style.left = sitio(e, t); regla.append(i) }
  regla.onpointerdown = arrastrar(regla, irA)
  const mas = nuevo('select', { onchange: () => { const k = mas.value; Linea.fijar(e.anim, k, cuadro(e, tiempo(e)), efectivo(e)[k]); elegido = { k, t: cuadro(e, tiempo(e)) }; registrar(e, `Animar ${P.get(k)[1]}`); mandar(e); pintarTodo() } }, nuevo('option', { textContent: 'Animar un ajuste…', value: '' }), ...[...P.values()].filter(q => animable(q) && !e.anim.pistas[q[0]]).map(q => nuevo('option', { value: q[0], textContent: q[1] })))
  mas.setAttribute('aria-label', 'Animar un ajuste'); mas.style.cssText = 'width:100%;font-size:14px'
  const filas = claves.map(k => {
    const nombre = P.get(k)?.[1] ?? k, carril = nuevo('div', { className: 'carril' })
    carril.onpointerdown = ev => { if (ev.target === carril) arrastrar(carril, irA)(ev) }
    for (const x of e.anim.pistas[k]) {
      if (x.t > e.anim.dur + 1e-3) continue
      const b = nuevo('button', { className: 'punto', title: `${nombre}: ${decir(P.get(k), x.v)} en ${coma(x.t)} s` }); b.style.left = sitio(e, x.t)
      b.setAttribute('aria-label', b.title); b.setAttribute('aria-pressed', x === p)
      b.onclick = ev => { if (ev.detail) return; elegido = { k, t: x.t }; irA(x.t); pintarLinea() } // con el teclado
      b.onpointerdown = ev => {
        const antes = x.t; elegido = { k, t: x.t }; ev.stopPropagation(); let movido = false
        arrastrar(carril, t => { if (!movido && Math.abs(t - antes) < 1.5 / e.anim.fps) return; movido = true; if (e.anim.pistas[k].some(q => q !== x && Math.abs(q.t - t) < 1e-3)) return; x.t = t; b.style.left = sitio(e, t) },
          () => { elegido = { k, t: x.t }; e.anim.pistas[k].sort((a, c) => a.t - c.t); if (movido) registrar(e, `Punto de ${nombre}: ${coma(antes)} → ${coma(x.t)} s`); irA(x.t); pintarTodo(); if (movido) mandar(e) })(ev)
      }
      carril.append(b)
    }
    const q = nuevo('button', { textContent: '×', title: `Dejar de animar ${nombre}`, onclick: () => { soltarPista(e, k, efectivo(e)[k]); elegido = null; registrar(e, `Sin animar: ${nombre}`); mandar(e); pintarTodo() } }); q.setAttribute('aria-label', q.title)
    return nuevo('div', { className: 'pista' }, nuevo('span', {}, nuevo('b', { textContent: nombre, title: nombre }), q), carril)
  })
  const arriba = $('pistas').scrollTop
  $('pistas').replaceChildren(nuevo('div', { className: 'pista regla' }, nuevo('span', {}, mas), regla), ...filas, nuevo('div', { id: 'aguja' }, nuevo('i'))); $('pistas').scrollTop = arriba
  $('ayuda').textContent = grabando ? 'Grabando: mueve los ajustes o el encuadre. Para solo al llegar al final.' : claves.length ? '' : 'Para animar: pulsa «Grabar en vivo» y mueve un ajuste, o activa «Poner puntos al mover», lleva la aguja a otro momento y cámbialo.'
  $('ayuda').hidden = !$('ayuda').textContent; pintarAguja()
}
function pintarAguja() { const e = actual(), i = $('aguja')?.firstChild; if (!e || !i) return; i.style.left = sitio(e, Math.min(tiempo(e), e.anim.dur)); $('hora').textContent = `${tiempo(e).toLocaleString('es', { minimumFractionDigits: 2, maximumFractionDigits: 2 })} / ${coma(e.anim.dur)} s` }

const limpio = n => n.normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '') || 'taller'
function bajar(blob, nombre) { const a = nuevo('a', { href: URL.createObjectURL(blob), download: nombre }); a.click(); setTimeout(() => URL.revokeObjectURL(a.href), 20000) }
let cortarOgv = null
$('exportar').onclick = async () => {
  const e = actual(); parar(); if (marcos[her].cargado !== e.id) return
  if (her === 'imagenes' && !e.video && !Object.keys(e.anim.pistas).length) return avisa('Esta imagen no tiene nada animado todavía.')
  const formato = $('formato').value, ogv = formato === 'ogv'
  if (ogv && !Local) return avisa('Para sacar .ogv, abre el Taller con «Abrir taller»: lo convierte este ordenador.')
  $('tapa').hidden = false; $('avance').value = 0; $('tapaTexto').textContent = `Exportando ${e.nombre}: ${Math.round(e.anim.dur * e.anim.fps)} cuadros`
  const m = marco(her), pedido = exportando = unico(), r = await new Promise(ok => { pedidos.set(pedido, ok); m.enviar('exportar', { pedido, anim: e.anim, formato: ogv ? 'video' : formato, lado: +$('tamano').value, fps: e.anim.fps }) })
  if (ogv && r.blob) {
    $('tapaTexto').textContent = `Convirtiendo ${e.nombre} a .ogv`; $('avance').removeAttribute('value'); cortarOgv = new AbortController()
    try { r.blob = await Local.ogv(r.blob, cortarOgv.signal); r.ext = 'ogv' } catch (x) { if (x.name === 'AbortError') r.parado = true; else r.error = x.message }
    cortarOgv = null
  }
  exportando = null; $('tapa').hidden = true; mandar(e)
  if (r.error) return avisa(r.error); if (r.parado) return avisa('Exportación cancelada.')
  bajar(r.blob, `${limpio(e.nombre)}.${r.ext}`); avisa(`Descargado: ${limpio(e.nombre)}.${r.ext}, ${ogv ? 'como mucho 1280 × 720 y a 30 cuadros por segundo' : `${r.w} × ${r.h}, ${r.cuadros} cuadros`}${r.mudo ? ', sin sonido: el navegador no ha dejado grabarlo' : ''}.`)
}
$('cancelar').onclick = () => { cortarOgv?.abort(); for (const m of Object.values(marcos)) m.enviar('cancelar') }

// ───────── Pintar los paneles
function pintarElementos() {
  const e = actual()
  $('elementos').replaceChildren(...de(her).map(x => { const b = nuevo('button', { title: x.nombre, onclick: () => { if (x !== actual()) elegir(x) } }, x.foto ? nuevo('img', { src: x.foto, alt: '' }) : nuevo('i'), nuevo('span', { textContent: x.nombre })); b.setAttribute('aria-pressed', x === e); return b }))
  if (document.activeElement !== $('nombre')) $('nombre').value = e?.nombre ?? ''
  $('suyo').hidden = $('deEstilo').hidden = $('deEdiciones').hidden = !e; $('aImagen').hidden = her === 'imagenes'; pintarVinculo(e)
}
function pintarEstilo() {
  const e = actual(); if (!e) return
  const st = estiloDe(e), l = [...estilos.values()].filter(x => x.familia === HERRAMIENTAS[her].familia), n = Object.keys(e.cambios).length
  const grupo = (t, q) => q.length ? [nuevo('optgroup', { label: t }, ...q.map(x => nuevo('option', { value: x.id, textContent: x.nombre })))] : []
  $('estilo').replaceChildren(...grupo('Tus estilos', l.filter(x => !x.fijo)), ...grupo('De partida', l.filter(x => x.fijo))); $('estilo').value = st?.id
  const P = params(), nombres = Object.keys(e.cambios).map(k => P.get(k)?.[1] ?? k.slice(2))
  $('cambios').textContent = n ? `Este elemento cambia ${n === 1 ? 'un ajuste' : `${n} ajustes`}: ${nombres.slice(0, 4).join(', ')}${n > 4 ? '…' : ''}.` : 'Igual que el estilo.'
  $('alEstilo').hidden = !!st?.fijo; $('alEstilo').disabled = $('sinCambios').disabled = !n; $('deEstiloPropio').hidden = !!st?.fijo; $('estiloAntes').disabled = !st?.versiones?.length
}
function pintarEdiciones() {
  const e = actual(); if (!e) return
  const h = historia(e), v = vigente(h), hoy = new Date().toDateString()
  $('deshacer').disabled = !h.entradas.some(x => x.id === v?.padre); $('rehacer').disabled = !h.entradas.some(x => x.padre === h.actual)
  $('ediciones').replaceChildren(...h.entradas.toReversed().map(x => {
    const d = new Date(x.cuando), b = nuevo('button', { onclick: () => volver(e, x) }, x.etiqueta, nuevo('small', { textContent: d.toLocaleString('es', d.toDateString() === hoy ? { hour: '2-digit', minute: '2-digit', second: '2-digit' } : { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' }) }))
    b.setAttribute('aria-current', x === v); const f = nuevo('button', { textContent: x.fija ? '★' : '☆', title: x.fija ? 'Quitar la marca' : 'Marcar para que no se borre', onclick: () => { x.fija = !x.fija; guardar('historias', h); pintarEdiciones() } }); f.setAttribute('aria-label', f.title)
    return nuevo('div', { className: 'ed' }, b, f)
  }))
}
function pintarTodo() { if (HERRAMIENTAS[her].panel) return; pintarElementos(); pintarEstilo(); pintarEdiciones(); pintarLinea(); if (!actual()) $('deshacer').disabled = $('rehacer').disabled = true }
async function cambiarHerramienta(h) {
  parar(); her = h; elegido = null; guardaLocal('taller-herramienta', h); history.replaceState(null, '', '#' + h)
  const { panel } = HERRAMIENTAS[h], m = panel ? null : marco(h); document.body.classList.toggle('gente', !!panel); $('gente').hidden = !panel; for (const [k, x] of Object.entries(marcos)) { x.nodo.classList.toggle('ve', k === h); if (x.hecho) x.enviar('activa', { si: k === h }) }
  for (const b of $('pestanas').children) b.setAttribute('aria-pressed', b.dataset.h === h)
  if (panel) { await leerGente().catch(e => avisa(e.message)); return pintarGente() }
  await m.listo; if (her !== h) return
  if (!de(h).length && h !== 'imagenes') $('anadir').click(); else elegir(actual())
}
$('pestanas').append(...Object.entries(HERRAMIENTAS).map(([k, x]) => { const b = nuevo('button', { textContent: x.nombre, onclick: () => { if (k !== her) cambiarHerramienta(k) } }); b.dataset.h = k; return b }))

// ───────── Archivos: imágenes, estilos, recetas y copias de seguridad
const aTexto = b => new Promise(ok => { const l = new FileReader(); l.onload = () => ok(l.result); l.readAsDataURL(b) })
async function hacerCopia() {
  await volcar(); const imagenes = [], fuera = []; let peso = 0
  for (const i of await almacen('imagenes', 'readonly', s => s.getAll()) ?? []) if (elementos.has(i.id) && i.blob) {
    const e = elementos.get(i.id); if (e.video && (peso += i.blob.size) > 150e6) { peso -= i.blob.size; fuera.push(e.nombre); continue } // un JSON más grande no cabe en el navegador
    imagenes.push({ id: i.id, datos: await aTexto(i.blob) })
  }
  return { taller: 1, elementos: [...elementos.values()], estilos: [...estilos.values()].filter(x => !x.fijo), historias: [...historias.values()], imagenes, fuera }
}
$('copia').onclick = async () => {
  avisa('Preparando la copia…'); const { fuera, ...copia } = await hacerCopia(); bajar(new Blob([JSON.stringify(copia)], { type: 'application/json' }), `taller-${new Date().toISOString().slice(0, 10)}.json`)
  avisa(fuera.length ? `Copia descargada, pero estos vídeos pesan demasiado y no van dentro: ${fuera.join(', ')}. Guarda aparte los originales.` : 'Copia descargada: elementos, estilos, ediciones, imágenes y vídeos. Los personajes ya están en sus carpetas.')
}
async function abrirCopia(x) {
  for (const i of x.imagenes ?? []) if (i?.id && /^data:[^,]*;base64,/.test(i.datos)) await almacen('imagenes', 'readwrite', s => s.put({ id: i.id, blob: aBlob(i.datos) }))
  for (const s of x.estilos ?? []) if (s?.id && !s.fijo) { estilos.set(s.id, s); guardar('estilos', s) }
  let n = 0
  for (const e of x.elementos ?? []) { // si ya está, gana el más reciente
    if (!HERRAMIENTAS[e?.herramienta]?.pagina || typeof e.id !== 'string' || (elementos.get(e.id)?.cambiado ?? 0) > (e.cambiado ?? 0)) continue
    // una copia antigua o hecha a mano puede venir incompleta: sin esto, el Taller no volvería a abrirla
    Object.assign(e, { nombre: e.nombre ?? 'Sin nombre', cambios: e.cambios ?? {}, propios: e.propios ?? {}, creado: e.creado ?? Date.now(), anim: { ...Linea.nueva(), ...e.anim, pistas: e.anim?.pistas ?? {} } })
    if (e.foto && !/^data:image\//.test(e.foto)) delete e.foto
    elementos.set(e.id, e); guardar('elementos', e); n++; const h = x.historias?.find(q => q?.id === e.id); if (Array.isArray(h?.entradas)) { historias.set(h.id, h); guardar('historias', h) }
  }
  HERRAMIENTAS[her].panel ? await cambiarHerramienta('imagenes') : elegir(actual()); avisa(`Copia abierta: ${n} elementos.`)
}
function aBlob(url) { const [c, d] = url.split(','), b = atob(d); return new Blob([Uint8Array.from(b, q => q.charCodeAt(0))], { type: c.slice(5, c.indexOf(';')) }) }
async function abrirArchivos(l) {
  const imagenes = []
  for (const a of l) {
    if (!/\.json$/i.test(a.name)) { imagenes.push(a); continue }
    let x; try { x = JSON.parse(await a.text()) } catch { avisa(`${a.name} no es un JSON válido.`); continue }
    if (!x || typeof x !== 'object') { avisa(`No reconozco ${a.name}: abro copias del taller, estilos, recetas e imágenes.`); continue }
    const nombre = typeof x?.nombre === 'string' ? x.nombre : a.name.replace(/\.json$/i, '')
    if (x?.taller) await abrirCopia(x)
    else if (x && 'patron' in x || x && 'alto' in x && 'contorno' in x) {
      const h = 'patron' in x ? 'imagenes' : her === 'modelos' ? 'modelos' : 'mundo', { familia } = HERRAMIENTAS[h]; await marco(h).listo; const { nombre: _, ...v } = x, partida = estilos.get(idInicio(familia, HERRAMIENTAS[h].inicio)).valores
      const st = estiloNuevo(familia, nombre, { ...partida, ...Linea.prefijar('e', v) }); if (her !== h) await cambiarHerramienta(h)
      const e = actual(); if (e) { e.estiloId = st.id; e.cambios = {}; registrar(e, `Estilo: ${nombre}`); mandar(e); pedirMini(e) } pintarTodo(); avisa(`Estilo abierto: ${nombre}.`)
    } else if (x?.tipo && x.cuerpo) { await cambiarHerramienta('modelos'); crear('modelos', nombre, { propios: { 'p.giro': 45, 'p.acerca': 1, 'p.anim': 'quieto', ...Linea.aplanar(x) } }) }
    else avisa(`No reconozco ${a.name}: abro copias del taller, estilos, recetas e imágenes.`)
  }
  if (imagenes.length) await (her === 'personajes' ? anadirReferencias(imagenes) : anadirImagenes(imagenes))
}
$('abrir').onchange = () => { const l = [...$('abrir').files]; $('abrir').value = ''; abrirArchivos(l) }
addEventListener('paste', ev => { const l = [...ev.clipboardData?.files ?? []]; if (l.length) { ev.preventDefault(); abrirArchivos(l) } })
addEventListener('dragover', ev => { if (ev.dataTransfer.types.includes('Files')) { ev.preventDefault(); document.body.classList.add('suelta') } })
addEventListener('dragleave', ev => { if (!ev.relatedTarget) document.body.classList.remove('suelta') })
addEventListener('drop', ev => { ev.preventDefault(); document.body.classList.remove('suelta'); abrirArchivos([...ev.dataTransfer.files]) })
$('deshacer').onclick = deshacer; $('rehacer').onclick = rehacer
addEventListener('keydown', ev => {
  if (/TEXTAREA/.test(ev.target.tagName) || /text|number/.test(ev.target.type)) return
  if ((ev.metaKey || ev.ctrlKey) && ev.key.toLowerCase() === 'z') { ev.preventDefault(); ev.shiftKey ? rehacer() : deshacer() }
  else if (ev.code === 'Space' && !/BUTTON|SELECT|INPUT/.test(ev.target.tagName)) { ev.preventDefault(); reproducir() }
  else if (/^(Delete|Backspace)$/.test(ev.key) && elPunto()) { ev.preventDefault(); quitarPunto() }
})

// ───────── Lo que había en las páginas sueltas se trae una vez, sin borrarlo de allí
async function traer() {
  if (leeLocal('taller-traido')) return
  const lista = k => { const l = leeLocal(k); return Array.isArray(l) ? l : [] }, blanco = idInicio('trama', 'Blanco y negro'), aero = idInicio('mundo', 'Aerógrafo')
  for (const [k, f] of [['tramado-variantes', 'trama'], ['pixel-variantes', 'mundo']]) for (const v of lista(k)) if (v?.estilo) estiloNuevo(f, v.nombre || 'Sin nombre', Linea.prefijar('e', v.estilo))
  const poner = (h, id, nombre, x) => { if (elementos.has(id)) return; const e = { id, herramienta: h, nombre, cambios: {}, propios: {}, anim: Linea.nueva(), creado: Date.now() + elementos.size / 1000, ...x }; elementos.set(id, e); registrar(e, 'Traído de la página anterior') }
  const vieja = await abrirBase('tramado', 1, b => b.createObjectStore('imagenes', { keyPath: 'id' })), suyo = leeLocal('tramado-actual')
  for (const i of await almacen('imagenes', 'readonly', s => s.getAll(), vieja) || []) if (i?.blob && await almacen('imagenes', 'readwrite', s => s.put({ id: i.id, blob: i.blob }))) poner('imagenes', i.id, i.nombre, { estiloId: blanco, cambios: suyo ? Linea.prefijar('e', suyo) : {}, propios: { 'p.zoom': i.zoom, 'p.luz': i.luz, 'p.x': i.x, 'p.y': i.y } })
  vieja?.close()
  const lab = leeLocal('pixel-actual'); if (lab && 'pincel' in lab) poner('mundo', 'mundo-traido', 'El del laboratorio', { estiloId: aero, cambios: Linea.prefijar('e', lab), propios: { 'p.mov': 'seguir' } })
  const vista = { 'p.giro': 45, 'p.acerca': 1, 'p.anim': 'quieto' }
  for (const v of lista('generador-biblioteca').toReversed()) try { const r = JSON.parse(v.receta); poner('modelos', v.id, r.nombre, { estiloId: aero, propios: { ...vista, ...Linea.aplanar(r) }, foto: v.foto }) } catch {}
  await volcar(); guardaLocal('taller-traido', 1)
}
// La llama index.html cuando ya está cargado personajes.js.
async function empezar() {
  const traiga = location.hash === '#traer'
  base = await abrirBase('taller', 1, b => CAJONES.forEach(c => b.createObjectStore(c, { keyPath: 'id' })))
  if (!base) avisa('Este navegador no deja guardar: haz una copia de seguridad antes de cerrar.')
  const [es, st, hi] = await Promise.all(['elementos', 'estilos', 'historias'].map(async c => { const l = await almacen(c, 'readonly', s => s.getAll()); return Array.isArray(l) ? l : [] }))
  st.forEach(x => estilos.set(x.id, x)); hi.forEach(x => historias.set(x.id, x))
  for (const e of es) { // lo quitado se borra del todo a los 7 días
    if (e.quitado && Date.now() - e.quitado > 7 * 864e5) { for (const c of ['elementos', 'historias', 'imagenes']) almacen(c, 'readwrite', s => s.delete(e.id)); almacen('imagenes', 'readwrite', s => s.delete('refs:' + e.id)) } else elementos.set(e.id, e)
  }
  if (base) await traer()
  navigator.storage?.persist?.().catch(() => {})
  const pedida = location.hash.slice(1), h = HERRAMIENTAS[pedida] ? pedida : leeLocal('taller-herramienta')
  await leerGente().catch(e => avisa(e.message)); $('conectar').hidden = !!Local || location.protocol !== 'file:'; $('conectar').onclick = () => cambiarHerramienta('personajes')
  await cambiarHerramienta(HERRAMIENTAS[h] ? h : 'imagenes'); if (traiga) traerDelOtro()
}
