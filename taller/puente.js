// Une una herramienta con la aplicación (index.html), que la abre dentro de un marco con #dentro.
// Fuera de ella no hace nada, y la página funciona sola. Necesita linea.js.
// La herramienta da: params(), estado(), poner(valores, ligero), pintar(t), lienzo(), salida(lado) y, si cambia de tamaño al exportar, preparar(lado) y terminar().
// Si lleva vídeo, también: momento(t) al mover la aguja, cuadro(t, fps) antes de cada cuadro que se exporta, y sonido() para la pista de audio.
const DENTRO = location.hash === '#dentro' && parent !== window
if (DENTRO) document.documentElement.classList.add('dentro')

/** Un zip sin comprimir. `archivos` es [[nombre, Uint8Array], …]. */
const zip = (() => {
  const CRC = Uint32Array.from({ length: 256 }, (_, n) => { for (let k = 0; k < 8; k++) n = n & 1 ? 0xedb88320 ^ (n >>> 1) : n >>> 1; return n >>> 0 })
  return archivos => {
    const partes = [], indice = []; let pos = 0
    for (const [nombre, datos] of archivos) {
      const n = new TextEncoder().encode(nombre); let c = ~0; for (const b of datos) c = CRC[(c ^ b) & 255] ^ (c >>> 8); c = ~c >>> 0
      const comun = v => { v.setUint16(4, 0x800, true); v.setUint16(10, 0x5a21, true); v.setUint32(12, c, true); v.setUint32(16, datos.length, true); v.setUint32(20, datos.length, true); v.setUint16(24, n.length, true) }
      const l = new Uint8Array(30 + n.length), i = new Uint8Array(46 + n.length)
      const a = new DataView(l.buffer), b = new DataView(i.buffer)
      a.setUint32(0, 0x04034b50, true); a.setUint16(4, 20, true); comun(new DataView(l.buffer, 2)); l.set(n, 30)
      b.setUint32(0, 0x02014b50, true); b.setUint16(4, 20, true); b.setUint16(6, 20, true); comun(new DataView(i.buffer, 4)); b.setUint32(42, pos, true); i.set(n, 46)
      partes.push(l, datos); indice.push(i); pos += l.length + datos.length
    }
    const tam = indice.reduce((s, x) => s + x.length, 0), f = new DataView(new ArrayBuffer(22))
    f.setUint32(0, 0x06054b50, true); f.setUint16(8, archivos.length, true); f.setUint16(10, archivos.length, true); f.setUint32(12, tam, true); f.setUint32(16, pos, true)
    return new Blob([...partes, ...indice, f.buffer], { type: 'application/zip' })
  }
})()

function crearPuente(m) {
  if (!DENTRO) return { dentro: false, manda: false, activa: true, mirar() {}, listo() {}, nuevo() {}, enviar() {} }
  const enviar = (que, x = {}) => parent.postMessage({ taller: 1, que, ...x }, '*')
  let id = null, visto = {}, aplicando = false, anim = null, rep = null, exportando = false, parar = false, lista = '', ultimo = 0, carga = 0
  const cogidas = new Set() // lo que se está moviendo a mano durante una grabación: la animación no lo toca

  function params() { const p = m.params(), s = JSON.stringify(p); if (s !== lista) { lista = s; enviar('lista', { params: p }) } }
  const recordar = () => { visto = structuredClone(m.estado()) }
  function poner(v, ligero = false) { aplicando = true; try { m.poner(v, ligero); recordar() } finally { aplicando = false } }
  /** La herramienta la llama tras cualquier cambio: manda a la aplicación solo lo que es distinto. */
  function mirar() {
    if (aplicando || exportando || id === null) return
    const ahora = m.estado(), cambios = {}
    for (const k in ahora) if (!Linea.igual(ahora[k], visto[k])) cambios[k] = structuredClone(ahora[k])
    if (!Object.keys(cambios).length) return
    recordar(); if (rep?.grabar) for (const k in cambios) cogidas.add(k)
    params(); enviar('cambio', { id, cambios, t: rep ? ultimo : null })
  }
  function animado(t) {
    const v = Linea.evaluar(anim, t); for (const k of cogidas) delete v[k]
    if (Object.keys(v).length) poner(v, true)
  }
  function paso() {
    if (!rep) return
    let t = (performance.now() - rep.t0) / 1000
    if (t >= anim.dur) {
      if (rep.grabar || !anim.bucle) { rep = null; enviar('fin', { id, t: anim.dur }); return }
      rep.t0 += Math.floor(t / anim.dur) * anim.dur * 1000; t %= anim.dur
    }
    ultimo = t; animado(t); m.pintar(t, anim.fps); enviar('tiempo', { t }); requestAnimationFrame(paso)
  }

  const turno = () => new Promise(r => { const c = new MessageChannel(); c.port1.onmessage = r; c.port2.postMessage(0) })
  /** Espera precisa aunque la pestaña esté en segundo plano, donde el navegador frena los relojes normales. */
  function metronomo() {
    const url = URL.createObjectURL(new Blob(['onmessage=e=>setTimeout(()=>postMessage(0),e.data)'])), w = new Worker(url)
    return { espera: ms => new Promise(r => { w.onmessage = r; w.postMessage(Math.max(0, ms)) }), fin() { w.terminate(); URL.revokeObjectURL(url) } }
  }
  async function grabarVideo(cuadros, w, h, fps, avance) {
    let son = null, mudo = false
    try { son = await m.sonido?.() } catch (e) { console.warn(e); mudo = true }
    const vale = l => l.find(t => window.MediaRecorder?.isTypeSupported(t))
    let tipo = son && vale(['video/mp4;codecs=avc1.640033,mp4a.40.2', 'video/mp4;codecs=avc1.640033,opus', 'video/webm;codecs=vp9,opus'])
    if (son && !tipo) { son.fin(); son = null; mudo = true }
    tipo ||= vale(['video/mp4;codecs=avc1.640033', 'video/mp4', 'video/webm;codecs=vp9', 'video/webm'])
    if (!tipo) throw new Error('Este navegador no graba vídeo. Prueba con Chrome, o exporta PNG sueltos.')
    const l = Object.assign(document.createElement('canvas'), { width: w, height: h }), c = l.getContext('2d'), pista = l.captureStream(0).getVideoTracks()[0]
    const g = new MediaRecorder(new MediaStream(son ? [pista, son.pista] : [pista]), { mimeType: tipo, videoBitsPerSecond: 40e6 }), trozos = [], reloj = metronomo()
    try {
    g.ondataavailable = e => { if (e.data.size) trozos.push(e.data) }
    const cerrado = new Promise((ok, mal) => { g.onstop = ok; g.onerror = e => mal(e.error ?? new Error('No se ha podido grabar el vídeo.')) })
    let sig = createImageBitmap(cuadros[0])
    if (son) try { await son.empezar() } catch (e) { console.warn(e); mudo = true } // la pista queda en silencio
    g.start(); const t0 = performance.now()
    for (let i = 0; i < cuadros.length && !parar; i++) {
      const b = await sig; if (i + 1 < cuadros.length) sig = createImageBitmap(cuadros[i + 1])
      await reloj.espera(t0 + i * 1000 / fps - performance.now()); c.drawImage(b, 0, 0); b.close(); pista.requestFrame(); avance(i / cuadros.length)
    }
    await reloj.espera(t0 + cuadros.length * 1000 / fps - performance.now()); pista.requestFrame()
    g.stop(); await cerrado
    return { mudo, blob: new Blob(trozos, { type: tipo.split(';')[0] }), ext: tipo.includes('mp4') ? 'mp4' : 'webm' }
    } finally { if (g.state !== 'inactive') g.stop(); pista.stop(); reloj.fin(); son?.fin() }
  }
  async function exportar({ pedido, formato, lado, fps }) {
    rep = null; exportando = true; parar = false
    try {
      m.preparar?.(lado)
      let [w, h] = m.salida(lado); if (formato === 'video') { w += w % 2; h += h % 2 }
      const l = Object.assign(document.createElement('canvas'), { width: w, height: h }), c = l.getContext('2d'), n = Math.max(1, Math.round(anim.dur * fps)), cuadros = []
      cogidas.clear(); c.imageSmoothingEnabled = false
      for (let i = 0; i < n && !parar; i++) {
        animado(i / fps); await m.cuadro?.(i / fps, fps); m.pintar(i / fps); c.drawImage(m.lienzo(), 0, 0, w, h)
        cuadros.push(await new Promise(r => l.toBlob(r, 'image/png')))
        enviar('avance', { pedido, v: (i + 1) / n * (formato === 'video' ? .5 : 1) }); await turno()
      }
      if (parar) return enviar('hecho', { pedido, parado: true })
      const r = formato === 'video' ? await grabarVideo(cuadros, w, h, fps, v => enviar('avance', { pedido, v: .5 + v / 2 }))
        : { ext: 'zip', blob: zip(await Promise.all(cuadros.map(async (b, i) => [String(i + 1).padStart(4, '0') + '.png', new Uint8Array(await b.arrayBuffer())]))) }
      enviar('hecho', parar ? { pedido, parado: true } : { pedido, ...r, w, h, cuadros: n })
    } catch (e) { console.error(e); enviar('hecho', { pedido, error: e.message || 'No se ha podido exportar.' }) }
    finally { m.terminar?.(); exportando = false }
  }
  function foto({ pedido, lado }) {
    m.pintar(null); const o = m.lienzo(), l = document.createElement('canvas'), c = l.getContext('2d')
    if (lado) { l.width = 168; l.height = 112; const k = Math.max(168 / o.width, 112 / o.height); c.drawImage(o, (168 - o.width * k) / 2, (112 - o.height * k) / 2, o.width * k, o.height * k); return enviar('hecho', { pedido, url: l.toDataURL('image/webp', .8) }) }
    l.width = o.width; l.height = o.height; c.drawImage(o, 0, 0); l.toBlob(blob => enviar('hecho', { pedido, blob }), 'image/png')
  }
  const ORDENES = {
    async cargar(x) { const esta = ++carga; rep = null; cogidas.clear(); anim = x.anim; id = null; await m.antes?.(x); if (esta !== carga) return; id = x.id; poner(x.valores); m.momento?.(x.t ?? 0); params(); m.pintar(null); enviar('cargado', { id }) },
    valores(x) { if (x.id === id && !exportando) { poner(x.valores); if (!rep) m.momento?.(x.t ?? 0); params() } },
    anim(x) { if (x.id === id) anim = x.anim },
    reproducir(x) { anim = x.anim; cogidas.clear(); const ya = !!rep; rep = { t0: performance.now() - x.desde * 1000, grabar: x.grabar }; ultimo = x.desde; if (!ya) requestAnimationFrame(paso) },
    pausa() { rep = null }, foto, exportar(x) { anim = x.anim; exportar(x) }, cancelar() { parar = true }, activa(x) { yo.activa = x.si; if (!x.si) rep = null },
  }
  addEventListener('message', e => { if (e.source === parent && e.data?.taller) (ORDENES[e.data.que] ?? m.ordenes?.[e.data.que])?.(e.data) })
  addEventListener('keydown', e => {
    const escribe = /TEXTAREA/.test(e.target.tagName) || e.target.type === 'text', z = (e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'z'
    if (escribe || !(z || (e.code === 'Space' && !/BUTTON|SELECT|SUMMARY/.test(e.target.tagName) && e.target.type !== 'checkbox'))) return
    e.preventDefault(); enviar('tecla', { z, mayus: e.shiftKey })
  })
  const yo = {
    dentro: true, activa: true, enviar, mirar,
    /** Verdadero mientras la aplicación lleva el reloj: la herramienta no debe dibujar por su cuenta. */
    get manda() { return !!rep || exportando },
    listo(inicios) { enviar('listo', { inicios, defecto: structuredClone(m.estado()) }); params() },
    /** Pide un elemento nuevo en vez de cambiar el que está abierto. */
    nuevo(nombre, valores, mas = {}) { enviar('nuevo', { nombre, valores, ...mas }) },
  }
  return yo
}
