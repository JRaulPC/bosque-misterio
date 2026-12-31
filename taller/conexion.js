// Habla con servidor.mjs. `Local` es nulo si la página se ha abierto con doble clic o desde claude.ai: entonces no hay servidor.
const Local = location.protocol !== 'http:' || location.hostname !== 'localhost' ? null : (() => {
  async function pedir(camino, opciones = {}) {
    let r
    try { r = await fetch(`/api/${camino}`, { ...opciones, headers: { 'x-taller': '1', ...opciones.headers } }) } catch (e) { if (e.name === 'AbortError') throw e; throw new Error('El taller se ha desconectado. Ábrelo otra vez con «Abrir taller».') }
    if (!r.ok) { const x = await r.json().catch(() => ({})); throw Object.assign(new Error(x.error ?? 'El servidor no ha podido hacerlo.'), { estado: r.status, existe: x.existe === true }) }
    return r
  }
  /** Sin `x`, lee; con `x`, manda ese JSON o ese archivo. */
  const enviar = async (camino, x) => (await pedir(camino, x === undefined ? {} : { method: 'POST', body: x instanceof Blob ? x : JSON.stringify(x) })).json()
  /** La imagen sin fondo, en PNG. No la guarda. */
  const sinFondo = async blob => (await pedir('sinfondo', { method: 'POST', body: blob })).blob()
  /** El vídeo en .ogv, el que lee Godot. */
  const ogv = async (blob, signal) => (await pedir('ogv', { method: 'POST', body: blob, signal })).blob()
  /** Claude ve bien hasta unos 1500 px: más grande solo tarda más. */
  async function encoger(blob) {
    const b = await createImageBitmap(blob), k = Math.min(1, 1500 / Math.max(b.width, b.height))
    const l = Object.assign(document.createElement('canvas'), { width: Math.max(1, Math.round(b.width * k)), height: Math.max(1, Math.round(b.height * k)) }), c = l.getContext('2d')
    c.fillStyle = '#fff'; c.fillRect(0, 0, l.width, l.height); c.drawImage(b, 0, 0, l.width, l.height); b.close()
    return { tipo: 'image/jpeg', datos: l.toDataURL('image/jpeg', .9).split(',')[1] }
  }
  const fallo = (code, message) => Object.assign(new Error(message ?? code), { code })
  /** Pide un JSON a Claude. `onText` recibe lo que lleva escrito. */
  async function json(peticion, { signal, onText, images = [] } = {}) {
    let imagenes; try { imagenes = await Promise.all(images.map(encoger)) } catch { throw fallo('image_rejected') }
    try {
      const r = await pedir('claude', { method: 'POST', signal, body: JSON.stringify({ peticion, imagenes }) }), l = r.body.pipeThrough(new TextDecoderStream()).getReader()
      let resto = '', texto = '', fin = null
      for (;;) {
        const { done, value } = await l.read(); if (done) break
        const s = (resto + value).split('\n'); resto = s.pop()
        for (const x of s.filter(Boolean).map(y => JSON.parse(y))) if (x.trozo) { texto += x.trozo; onText?.({ text: texto }) } else fin = x
      }
      if (!fin || fin.error) throw fallo('local', fin?.error ?? 'Se ha cortado la conexión con Claude.')
      const t = fin.texto ?? texto
      try { return JSON.parse(t.slice(t.indexOf('{'), t.lastIndexOf('}') + 1)) } catch { throw fallo('invalid_json') }
    } catch (e) { if (signal?.aborted) throw fallo('cancelled'); throw typeof e.code === 'string' ? e : fallo('local', e.message) }
  }
  return { enviar, sinFondo, ogv, claude: { json, limits: async () => ({ images: { maxCount: 4 } }) } }
})()
