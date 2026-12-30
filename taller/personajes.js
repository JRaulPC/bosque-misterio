// La pestaña Personajes: cada uno es una carpeta de personajes/, que lee y escribe servidor.mjs.
// Aquí no se guarda nada en el navegador, salvo qué elemento de Modelos corresponde a qué carpeta (`personaje`, `papel`).
const gente = new Map()
let quien = leeLocal('taller-personaje'), generando = null
const sinUsar = new Set() // referencias que no se mandan a Claude
/** Los ánimos que se ofrecen siempre. Se puede añadir cualquier otro. */
const ANIMOS = ['neutro', 'alegre', 'triste', 'enfadado', 'asustado', 'sorprendido', 'pensativo', 'desconfiado']
/** El servidor abierto puede ser de antes de que hubiera ánimos: la ficha se ve igual y avisa. */
const alDiaCon = p => { if (!p.animos) { p.animos = {}; p.servidorViejo = true } return p }
const animosDe = p => [...new Set([...ANIMOS, ...Object.keys(p.animos), ...p.frases.map(f => f.animo).filter(Boolean)])]
const PAPEL = { modelo: ['receta', 'Modelo 3D'], habla: ['habla', 'Modelo al hablar'] }
/** Dos recetas iguales dan el mismo texto, estén en el orden que estén. */
const canon = o => JSON.stringify(o, (_, v) => v && typeof v === 'object' && !Array.isArray(v) ? Object.fromEntries(Object.entries(v).filter(x => x[1] !== null).sort(([a], [b]) => a < b ? -1 : 1)) : v)
const recetaDe = e => Linea.receta(e.propios)
const pendiente = e => canon(recetaDe(e)) !== e.guardada
const elementoDe = (id, papel) => de('modelos').find(e => e.personaje === id && e.papel === papel)
const rasgosDe = e => gente.get(e.personaje)?.rasgos.map(r => r.texto) ?? []

async function leerGente() {
  if (!Local) return false
  const l = await Local.enviar('personajes'), antes = JSON.stringify([...gente.values()]); gente.clear(); for (const p of l) gente.set(p.id, alDiaCon(p))
  if (!gente.has(quien)) quien = l[0]?.id ?? null
  return JSON.stringify(l) !== antes
}
/** Hace algo en el servidor y se queda con cómo ha quedado el personaje. Si falla, lo dice y devuelve nulo. */
async function hacerlo(f) { try { const p = await f(); if (p?.id) gente.set(p.id, alDiaCon(p)); return p } catch (e) { avisa(e.message); return null } }
const cambiarPersonaje = (op, x) => hacerlo(() => Local.enviar(`personajes/${quien}`, { op, ...x }))

// ───────── Entre la carpeta y Modelos
function ponerReceta(e, receta) { e.propios = { ...Object.fromEntries(Object.entries(e.propios).filter(([k]) => !k.startsWith('r.'))), ...Linea.aplanar(receta) }; e.nombre = receta.nombre }
async function abrirModelo(p, papel, propuesta) {
  p = gente.get(p.id) ?? p
  const receta = p[PAPEL[papel][0]] ?? propuesta, c = canon(receta); let e = elementoDe(p.id, papel)
  if (!e) { e = crear('modelos', receta.nombre, { personaje: p.id, papel, propios: { 'p.giro': 45, 'p.acerca': 1, 'p.anim': papel === 'habla' ? 'hablar' : 'quieto', ...Linea.aplanar(receta) } }); e.deCarpeta = c; e.guardada = canon(recetaDe(e)) }
  else if (e.deCarpeta !== c) { ponerReceta(e, receta); e.deCarpeta = c; e.guardada = canon(recetaDe(e)); registrar(e, 'Traído de su carpeta') } // alguien la cambió fuera del taller
  if (propuesta && c !== canon(propuesta)) { ponerReceta(e, { ...propuesta, nombre: receta.nombre }); registrar(e, 'Generado con Claude') }
  abierto.modelos = e.id; guardar('elementos', e); await cambiarHerramienta('modelos'); return e
}
async function fotoDe(e) {
  if (marcos.modelos?.cargado !== e.id) return null
  const { blob } = await pedir('modelos', 'foto'); if (!blob) return null
  const b = await createImageBitmap(blob), lado = Math.min(b.width, b.height), l = nuevo('canvas', { width: 360, height: 360 }); l.getContext('2d').drawImage(b, (b.width - lado) / 2, (b.height - lado) / 2, lado, lado, 0, 0, 360, 360)
  return new Promise(ok => l.toBlob(ok, 'image/png'))
}
async function guardarEnCarpeta(e) {
  const receta = recetaDe(e), p = await hacerlo(() => Local.enviar(`personajes/${e.personaje}/modelo/${e.papel}`, receta)); if (!p) return
  e.deCarpeta = canon(p[PAPEL[e.papel][0]]); e.guardada = canon(receta); guardar('elementos', e); pintarElementos()
  const f = e === actual('modelos') && await fotoDe(e); if (f) await hacerlo(() => Local.enviar(`personajes/${e.personaje}/vistas?nombre=${e.papel}.png`, f))
  avisa(`Guardado en personajes/${e.personaje}. Godot lo cargará al abrirlo.`)
}
async function hacerPersonaje(e) {
  const p = await hacerlo(() => Local.enviar('personajes', { nombre: e.nombre, tipo: e.propios['r.tipo'], descripcion: e.propios['r.descripcion'] })); if (!p) return
  Object.assign(e, { personaje: p.id, papel: 'modelo' }); quien = p.id
  for (const f of (await almacen('imagenes', 'readonly', s => s.get('refs:' + e.id)))?.fotos ?? []) await hacerlo(() => Local.enviar(`personajes/${p.id}/referencias?nombre=${encodeURIComponent(f.name ?? 'referencia')}`, f))
  await guardarEnCarpeta(e)
}
$('aPersonaje').onclick = async () => { const e = actual(); $('aPersonaje').disabled = true; await (e.personaje && gente.has(e.personaje) ? guardarEnCarpeta(e) : hacerPersonaje(e)); pintarElementos() }
$('verPersonaje').onclick = () => { quien = actual().personaje; cambiarHerramienta('personajes') }
function pintarVinculo(e) {
  const p = e && her === 'modelos' && Local && gente.get(e.personaje), falta = p && pendiente(e)
  $('vinculo').hidden = !e || her !== 'modelos' || !Local || e.propios['r.tipo'] === 'elemento'
  $('deQuien').textContent = p ? `${PAPEL[e.papel][1]} de ${p.nombre}. ${falta ? 'Tiene cambios sin guardar en su carpeta.' : 'Guardado en su carpeta.'}` : 'Aún no tiene carpeta.'
  $('aPersonaje').textContent = p ? 'Guardar en su carpeta' : 'Hacer personaje'; $('aPersonaje').disabled = !!p && !falta; $('verPersonaje').hidden = !p
}

// ───────── El panel
const bloque = (titulo, ...hijos) => nuevo('section', {}, nuevo('h2', { textContent: titulo }), ...hijos)
const boton = (textContent, onclick, className = '') => nuevo('button', { textContent, onclick, className })
/** Un campo de texto que crece con lo que se escribe y se guarda al salir. */
function campo(valor, etiqueta, alCambiar, ayuda = '') {
  const t = nuevo('textarea', { value: valor, rows: 1, placeholder: ayuda }), crece = () => { t.style.height = 'auto'; t.style.height = `${t.scrollHeight + 4}px` }
  t.setAttribute('aria-label', etiqueta); t.oninput = crece; t.onchange = () => alCambiar(t.value.trim(), t); t.onkeydown = ev => { if (ev.key === 'Enter' && !ev.shiftKey) { ev.preventDefault(); t.blur() } }
  requestAnimationFrame(crece); return t
}
const vista = (p, papel) => p.vistas.includes(papel + '.png') ? `/personajes/${p.id}/vistas/${papel}.png?${papel === 'habla' ? canon(p.habla).length : canon(p.receta).length}-${pintarGente.n}` : null

function pintarGente() {
  pintarGente.n = (pintarGente.n ?? 0) + 1; const caja = $('gente')
  if (!Local) return caja.replaceChildren(nuevo('div', { className: 'solo' }, nuevo('h2', { textContent: 'El taller no está conectado' }), nuevo('p', { textContent: 'Has abierto la página con doble clic. Para guardar personajes y hablar con Claude, abre «Abrir taller», en la carpeta del proyecto, y luego trae aquí lo que ya tengas hecho.' }), boton('Pasar lo mío al taller conectado', pasarlo, 'fuerte')))
  const p = gente.get(quien); guardaLocal('taller-personaje', quien)
  const lista = nuevo('nav', { ariaLabel: 'Personajes' }, ...[...gente.values()].map(x => {
    const v = vista(x, 'modelo'), b = nuevo('button', { onclick: () => { quien = x.id; pintarGente() } }, v ? nuevo('img', { src: v, alt: '' }) : nuevo('i'), nuevo('span', { textContent: x.nombre })); b.setAttribute('aria-pressed', x === p); return b
  }))
  const alta = nuevo('form', { className: 'fila', onsubmit: async ev => { ev.preventDefault(); const n = ev.target.n.value.trim(); if (!n) return; const x = await hacerlo(() => Local.enviar('personajes', { nombre: n })); if (x) { quien = x.id; pintarGente(); avisa(`Creada la carpeta personajes/${x.id}.`) } } }, nuevo('input', { type: 'text', name: 'n', placeholder: 'Nombre', maxLength: 60, ariaLabel: 'Nombre del personaje nuevo' }), nuevo('button', { textContent: 'Nuevo personaje' }))
  lista.append(alta)
  if (!p) return caja.replaceChildren(lista, nuevo('div', { className: 'solo' }, nuevo('p', { textContent: 'Todavía no hay personajes. Pon un nombre y crea el primero.' })))
  caja.replaceChildren(lista, nuevo('div', { className: 'ficha' },
    nuevo('section', { className: 'ancho' }, campo(p.nombre, 'Nombre', async (v, t) => { if (!v || !await cambiarPersonaje('poner', { campo: 'nombre', valor: v })) t.value = gente.get(p.id).nombre; else pintarGente() }), campo(p.descripcion, 'Descripción', v => cambiarPersonaje('poner', { campo: 'descripcion', valor: v }), 'Quién es, en una o dos frases'), nuevo('small', { textContent: `Carpeta: personajes/${p.id}` })),
    pintarHablar(p), pintarModelos(p), pintarReferencias(p), pintarRasgos(p), pintarFrases(p)))
  caja.querySelector('.ancho textarea').className = 'grande'
}
const cambiaSeccion = (id, f) => { const v = $(id); if (v && gente.has(quien)) v.replaceWith(f(gente.get(quien))) }
function pintarModelos(p) {
  const tarjeta = papel => {
    const receta = p[PAPEL[papel][0]], v = vista(p, papel) ?? (papel === 'habla' && !receta ? vista(p, 'modelo') : null)
    const d = nuevo('div', { className: 'modelo' }, nuevo('b', { textContent: PAPEL[papel][1] }), v ? nuevo('img', { src: v, alt: '' }) : nuevo('i'))
    if (receta) d.append(boton('Abrir en Modelos', () => abrirModelo(p, papel)))
    if (papel === 'habla') d.append(...(receta ? [boton('Quitar este modelo', async () => { if (await cambiarPersonaje('habla.quitar')) { const e = elementoDe(p.id, 'habla'); if (e) { delete e.personaje; delete e.papel; guardar('elementos', e) } cambiaSeccion('sModelos', pintarModelos); avisa('El otro modelo está en la papelera del Mac.') } })] : []))
    return d
  }
  const pide = nuevo('textarea', { rows: 2, placeholder: 'Qué quieres que tenga por fuera (opcional)', value: pintarModelos.texto?.[p.id] ?? '', ariaLabel: 'Cómo es por fuera', oninput: () => { (pintarModelos.texto ??= {})[p.id] = pide.value } })
  const s = bloque('Cómo se ve', nuevo('div', { className: 'modelos' }, tarjeta('modelo'), ...(p.habla ? [tarjeta('habla')] : [])), pide,
    nuevo('div', { className: 'fila' }, generando ? boton('Parar', () => marcos.modelos.enviar('pararGenerar')) : boton('Generar con Claude', () => generar(p), 'fuerte')),
    nuevo('p', { id: 'generando', role: 'status', textContent: generando ?? 'Usa las referencias marcadas, la descripción y su personalidad.' }))
  s.id = 'sModelos'; return s
}
async function generar(p) {
  if (generando) return
  p = gente.get(p.id) // como está ahora, no como estaba al pintar el botón
  const usa = p.referencias.filter(f => !sinUsar.has(p.id + '/' + f)).slice(0, 4), texto = [p.nombre, p.descripcion, pintarModelos.texto?.[p.id]].filter(Boolean).join('. '), t0 = Date.now(); let piezas = 0
  const di = () => { generando = `${piezas ? `Modelando, ${piezas} piezas` : usa.length ? 'Mirando las referencias y pensando' : 'Pensando'}… ${Math.round((Date.now() - t0) / 1000)} s`; if ($('generando')) $('generando').textContent = generando }
  di(); cambiaSeccion('sModelos', pintarModelos); const reloj = setInterval(di, 1000); let r
  try {
    const fotos = await Promise.all(usa.map(async f => (await fetch(`/personajes/${p.id}/referencias/${encodeURIComponent(f)}`)).blob())), m = marco('modelos'); await m.listo
    r = await new Promise(ok => { const pedido = unico(); pedidos.set(pedido, ok); avances.set(pedido, x => { piezas = x.piezas; di() }); m.enviar('generar', { pedido, texto, fotos, tipo: p.receta?.tipo ?? '', rasgos: p.rasgos.map(x => x.texto) }) })
  } catch (e) { r = { error: e.message } }
  clearInterval(reloj); generando = null; cambiaSeccion('sModelos', pintarModelos)
  if (r.error) { if ($('generando')) $('generando').textContent = r.error; return avisa(r.error) }
  r.receta.nombre = p.nombre
  if (gente.get(p.id)?.receta) { await abrirModelo(gente.get(p.id), 'modelo', r.receta); return avisa('Listo. Si te gusta, pulsa «Guardar en su carpeta»; si no, «Deshacer».') }
  const x = await hacerlo(() => Local.enviar(`personajes/${p.id}/modelo/modelo`, r.receta)); if (!x) return
  const e = await abrirModelo(x, 'modelo'); avisa(`Listo: ${p.nombre}, guardado en su carpeta.`)
  for (let i = 0; i < 40 && marcos.modelos.cargado !== e.id; i++) await new Promise(ok => setTimeout(ok, 100)) // la foto, cuando ya se ve
  const f = await fotoDe(e); if (f) await hacerlo(() => Local.enviar(`personajes/${p.id}/vistas?nombre=modelo.png`, f))
}
/** Enseña la imagen con y sin fondo, y solo la cambia si gusta. */
async function quitarFondo(p, animo, b, pon) {
  b.disabled = true; b.textContent = 'Quitando…'
  const antes = `/personajes/${p.id}/hablar/${encodeURIComponent(p.animos[animo])}?${Date.now()}`; let png
  try { const r = await fetch(antes); if (!r.ok) throw new Error('No encuentro la imagen.'); png = await Local.sinFondo(await r.blob()) }
  catch (e) { return avisa(e.message === 'No existe.' ? 'El Taller que tienes abierto es de antes de este cambio. Cierra su ventana y vuelve a abrir «Abrir taller».' : e.message) }
  finally { b.disabled = false; b.textContent = 'Quitar fondo' }
  const src = URL.createObjectURL(png), usar = boton('Usar sin fondo', async () => { usar.disabled = true; if (await pon(animo, png)) d.close(); else usar.disabled = false }, 'fuerte')
  const d = nuevo('dialog', { id: 'fondo', ariaLabel: 'Quitar fondo', onclose: () => { URL.revokeObjectURL(src); d.remove() } }, nuevo('h2', { textContent: `Quitar fondo: ${p.nombre}, ${animo}` }),
    nuevo('div', { className: 'dos' }, ...[['Ahora', antes], ['Sin fondo', src]].map(([t, u]) => nuevo('figure', {}, nuevo('img', { src: u, alt: t }), nuevo('figcaption', { textContent: t })))),
    nuevo('small', { textContent: 'También se recorta a la figura. La imagen de ahora irá a la papelera del Mac.' }), nuevo('div', { className: 'fila' }, usar, boton('Dejar como está', () => d.close())))
  document.body.append(d); d.showModal(); usar.focus()
}
/** Las imágenes que salen en la viñeta cuando habla: una por ánimo. */
function pintarHablar(p) {
  const pon = async (animo, f) => { if (f && await hacerlo(() => Local.enviar(`personajes/${p.id}/hablar?animo=${encodeURIComponent(animo)}`, f))) { alDia(); avisa(`Imagen de «${animo}» guardada.`); return true } }
  const alDia = () => { cambiaSeccion('sHablar', pintarHablar); cambiaSeccion('sFrases', pintarFrases) }
  const elegir = (texto, animo) => { const i = nuevo('input', { type: 'file', accept: 'image/png,image/jpeg,image/webp', onchange: () => pon(animo(), i.files[0]) }); return nuevo('label', { className: 'archivo' }, texto, i) }
  if (p.servidorViejo) { const v = bloque('Al hablar', nuevo('p', { textContent: 'El Taller que tienes abierto es de antes de este cambio. Cierra su ventana y vuelve a abrir «Abrir taller» para poner las imágenes.' })); v.id = 'sHablar'; v.className = 'ancho'; return v }
  const otro = nuevo('input', { type: 'text', placeholder: 'Otro ánimo o reacción', maxLength: 40, ariaLabel: 'Otro ánimo o reacción' })
  const s = bloque('Al hablar', nuevo('small', { textContent: 'La imagen que sale mientras habla. Empieza por la neutra: es la que sale si una frase no pide otro ánimo o si falta la suya. Sin ninguna, sale el modelo 3D. Mejor en vertical; si trae fondo, pulsa «Quitar fondo». También puedes arrastrar una imagen a su hueco.' }),
    nuevo('div', { className: 'refs hablar' }, ...animosDe(p).map(a => {
      const f = p.animos[a]
      const soltar = { ondrop: ev => { ev.preventDefault(); ev.stopPropagation(); document.body.classList.remove('suelta'); const x = [...ev.dataTransfer.files].find(y => /^image\/(png|jpeg|webp)$/.test(y.type)); x ? pon(a, x) : avisa('Para hablar solo valen imágenes PNG, JPG o WebP.') } }
      return nuevo('figure', soltar, f ? nuevo('img', { src: `/personajes/${p.id}/hablar/${encodeURIComponent(f)}?${Date.now()}`, alt: `${p.nombre}, ${a}` }) : nuevo('i'), nuevo('b', { textContent: a }), elegir(f ? 'Cambiar' : a === 'neutro' ? 'Cargar imagen' : 'Añadir', () => a),
        ...(f ? [boton('Quitar fondo', ev => quitarFondo(p, a, ev.target, pon)), boton('Quitar', async () => { if (await cambiarPersonaje('imagen.quitar', { animo: a })) { alDia(); avisa('La imagen está en la papelera del Mac.') } })] : []))
    })), nuevo('div', { className: 'fila' }, otro, elegir('Añadir imagen', () => otro.value.trim() || 'neutro')))
  s.id = 'sHablar'; s.className = 'ancho'; return s
}
function pintarReferencias(p) {
  const elegir = nuevo('input', { type: 'file', accept: 'image/png,image/jpeg,image/webp,image/gif', multiple: true, onchange: () => anadirReferencias([...elegir.files]) })
  const s = bloque('Referencias', nuevo('div', { className: 'refs' }, ...p.referencias.map(f => {
    const k = p.id + '/' + f, usar = nuevo('input', { type: 'checkbox', checked: !sinUsar.has(k), onchange: () => sinUsar[usar.checked ? 'delete' : 'add'](k) })
    return nuevo('figure', {}, nuevo('a', { href: `/personajes/${p.id}/referencias/${encodeURIComponent(f)}`, target: '_blank' }, nuevo('img', { src: `/personajes/${p.id}/referencias/${encodeURIComponent(f)}`, alt: f, loading: 'lazy' })), nuevo('label', {}, usar, ' Para Claude'), boton('Quitar', async () => { if (await cambiarPersonaje('referencia.quitar', { archivo: f })) { cambiaSeccion('sReferencias', pintarReferencias); avisa(`${f} está en la papelera del Mac.`) } }))
  })), nuevo('div', { className: 'fila' }, nuevo('label', { className: 'archivo' }, 'Añadir imágenes', elegir)), nuevo('small', { textContent: 'También puedes arrastrarlas o pegarlas aquí. Claude mira como mucho cuatro.' }))
  s.id = 'sReferencias'; return s
}
async function anadirReferencias(l) {
  if (!Local || !gente.has(quien)) return avisa('Elige antes un personaje.')
  let n = 0; for (const f of l) if (await hacerlo(() => Local.enviar(`personajes/${quien}/referencias?nombre=${encodeURIComponent(f.name ?? 'referencia')}`, f))) n++
  cambiaSeccion('sReferencias', pintarReferencias); if (n === l.length) avisa(n === 1 ? 'Referencia guardada.' : `${n} referencias guardadas.`)
}
function pintarRasgos(p) {
  const nueva = campo('', 'Rasgo nuevo', async v => { if (v && await cambiarPersonaje('rasgo', { texto: v })) { cambiaSeccion('sRasgos', pintarRasgos); $('sRasgos').querySelector('.nueva').focus() } }, 'Añade un rasgo y pulsa Intro'); nueva.classList.add('nueva')
  const s = bloque('Personalidad', ...p.rasgos.map(r => nuevo('div', { className: 'linea' }, campo(r.texto, 'Rasgo', async (v, t) => { if (!v || !await cambiarPersonaje('rasgo.cambiar', { rasgo: r.id, texto: v })) t.value = r.texto; else cambiaSeccion('sRasgos', pintarRasgos) }), boton('Quitar', async () => { if (await cambiarPersonaje('rasgo.quitar', { rasgo: r.id })) cambiaSeccion('sRasgos', pintarRasgos) }))), nueva,
    nuevo('h3', { textContent: 'Cómo habla' }), campo(p.voz, 'Cómo habla', v => cambiarPersonaje('poner', { campo: 'voz', valor: v }), 'Frases cortas, refranes, nunca contesta a la primera…'),
    ...(p.antiguos.length ? [nuevo('details', {}, nuevo('summary', { textContent: `Cómo era antes (${p.antiguos.length})` }), ...p.antiguos.toReversed().map(r => nuevo('p', { textContent: `${r.texto} (${r.desde === r.hasta ? r.desde : `${r.desde} a ${r.hasta}`})` })))] : []))
  s.id = 'sRasgos'; return s
}
function pintarFrases(p) {
  const momento = nuevo('input', { type: 'text', placeholder: 'Momento', maxLength: 60, ariaLabel: 'Momento de la frase nueva', value: pintarFrases.momento ?? '' }); momento.setAttribute('list', 'momentos'); momento.onchange = () => { pintarFrases.momento = momento.value.trim() }
  const deAnimo = (valor, alCambiar) => { const l = nuevo('select', { ariaLabel: 'Ánimo de la frase' }, ...animosDe(p).map(a => nuevo('option', { value: a === 'neutro' ? '' : a, textContent: p.animos[a] ? a : `${a} (sin imagen)` }))); l.value = valor === 'neutro' ? '' : valor ?? ''; l.onchange = () => alCambiar(l.value); return l }
  const animo = deAnimo('', () => {})
  const nueva = campo('', 'Frase nueva', async v => { if (v && await cambiarPersonaje('frase', { texto: v, momento: momento.value, animo: animo.value })) { cambiaSeccion('sFrases', pintarFrases); $('sFrases').querySelector('.nueva').focus() } }, 'Añade una frase y pulsa Intro'); nueva.classList.add('nueva')
  const s = bloque('Frases', nuevo('small', { textContent: 'El momento sirve para que el juego elija cuál toca: saludo, pista, despedida… El ánimo elige la imagen.' }), ...p.frases.map(f => {
    const m = nuevo('input', { type: 'text', value: f.momento, placeholder: 'Momento', maxLength: 60, ariaLabel: 'Momento', onchange: () => cambiarPersonaje('frase.cambiar', { frase: f.id, momento: m.value }) }); m.setAttribute('list', 'momentos')
    return nuevo('div', { className: 'linea frase' }, m, deAnimo(f.animo, v => cambiarPersonaje('frase.cambiar', { frase: f.id, animo: v })), campo(f.texto, 'Frase', async (v, t) => { if (!v || !await cambiarPersonaje('frase.cambiar', { frase: f.id, texto: v })) t.value = f.texto; else f.texto = v }), boton('Quitar', async () => { if (await cambiarPersonaje('frase.quitar', { frase: f.id })) cambiaSeccion('sFrases', pintarFrases) }))
  }), nuevo('div', { className: 'linea frase' }, momento, animo, nueva), nuevo('datalist', { id: 'momentos' }, ...[...new Set([...gente.values()].flatMap(x => x.frases.map(f => f.momento)).filter(Boolean))].map(v => nuevo('option', { value: v }))))
  s.id = 'sFrases'; return s
}
// Claude u otra sesión pueden cambiar las carpetas desde fuera: se vuelve a mirar al regresar a la página.
addEventListener('focus', async () => { if (!Local) return; const cambia = await leerGente().catch(() => false); if (cambia && her === 'personajes' && !generando && !/TEXTAREA|INPUT/.test(document.activeElement?.tagName)) pintarGente(); if (her === 'modelos') pintarElementos() })

// ───────── De la página abierta con doble clic a la conectada: son dos sitios distintos para el navegador
const CONECTADO = 'http://localhost:4317'
function pasarlo() {
  const w = open(`${CONECTADO}/taller/index.html#traer`); let vino = false
  addEventListener('message', async function oye(ev) { if (ev.source !== w || ev.origin !== CONECTADO || ev.data?.que !== 'dame') return; vino = true; removeEventListener('message', oye); w.postMessage({ taller: 1, que: 'copia', copia: await hacerCopia() }, CONECTADO); avisa('Enviado. Sigue en la otra pestaña.') })
  setTimeout(() => { if (!vino) avisa('No contesta. Abre antes «Abrir taller», en la carpeta del proyecto, y vuelve a pulsar.') }, 6000)
}
function traerDelOtro() {
  if (!Local || !opener) return
  const otro = opener; addEventListener('message', async function oye(ev) { if (ev.source !== otro || !['null', 'file://'].includes(ev.origin) || ev.data?.que !== 'copia') return; removeEventListener('message', oye); await abrirCopia(ev.data.copia) }); otro.postMessage({ taller: 1, que: 'dame' }, '*')
}
