// Editor de objetos del generador: elegir, mover, girar y cambiar de tamaño las piezas de un objeto con el ratón, el teclado o números.
// Script normal, no módulo. generador.html lo crea con crearEditor(contexto); no hace nada hasta que se pulsa «Editar a mano».
// La receta (la que ve y guarda el generador) es la única verdad: cada cambio es una función sobre ella y se vuelve a construir el modelo.
// Medidas siempre en metros y en el sitio real (`fijo`): 1 unidad = 1 m y el suelo es y = 0.
globalThis.crearEditor = ctx => {
  const { T, As, Local } = ctx
  const { PI, abs, max, min, round, hypot, sqrt, atan2, cos, sin } = Math
  const nuevo = (t, p = {}, ...h) => { const e = Object.assign(document.createElement(t), p); e.append(...h); return e }
  const num = (v, d = 3) => String(+(+v).toFixed(d)).replace('.', ',')
  const FORMA = { caja: 'Caja', cilindro: 'Cilindro', cono: 'Cono', esfera: 'Esfera', roca: 'Roca', tejado: 'Tejado', toro: 'Aro', torno: 'Torneado', cojin: 'Cojín', pano: 'Paño' }
  const TEXTURA = { '': 'Sin textura', madera: 'Madera con veta', tela: 'Tela', cuero: 'Cuero', metal: 'Metal', tablas: 'Tablas', ladrillo: 'Ladrillo', silleria: 'Sillería', cal: 'Cal', teja: 'Teja', pizarra: 'Pizarra', paja: 'Paja', troncos: 'Troncos' }
  const EJES = { x: [1, 0, 0], y: [0, 1, 0], z: [0, 0, 1], '-x': [-1, 0, 0], '-y': [0, -1, 0], '-z': [0, 0, -1] }
  const NOMBRE_EJE = { y: 'Vertical (y)', x: 'De lado (x)', z: 'De fondo (z)', '-y': 'Vertical al revés (-y)', '-x': 'De lado al revés (-x)', '-z': 'De fondo al revés (-z)' }
  const COLOR_EJE = ['#e5534b', '#57ab5a', '#539bf5']
  const NUEVA = {
    caja: { tam: [.3, .3, .3], redondeo: .01, textura: 'madera' }, cilindro: { tam: [.2, .4, .2], lados: 12, redondeo: .01, textura: 'madera' }, cono: { tam: [.3, .4, .3], lados: 10 }, esfera: { tam: [.3, .3, .3] },
    roca: { tam: [.3, .2, .3] }, tejado: { tam: [.5, .3, .4] }, toro: { tam: [.3, .05, .3] }, torno: { tam: [.2, .4, .2], lados: 12, suave: true, perfil: [[.6, 0], [1, .3], [.7, .7], [.9, 1]] },
    cojin: { tam: [.5, .15, .5], hinchado: .7, textura: 'tela' }, pano: { tam: [.6, .8, .08], pliegues: 5, textura: 'tela' },
  }
  const BASES = {
    caja: ['Una caja', { nombre: 'Caja', piezas: [{ nombre: 'caja', forma: 'caja', color: '#8a6a48', pos: [0, .25, 0], tam: [.5, .5, .5], redondeo: .015, textura: 'madera' }] }],
    mesa: ['Una mesa', { nombre: 'Mesa', piezas: [
      { nombre: 'tablero', forma: 'caja', color: '#8a6238', pos: [0, .73, 0], tam: [1.1, .04, .65], redondeo: .01, textura: 'madera' },
      ...[[1, 1], [-1, 1], [1, -1], [-1, -1]].map(([x, z], i) => ({ nombre: `pata ${i + 1}`, forma: 'caja', color: '#6e4a2a', pos: [x * .5, .355, z * .27], tam: [.06, .71, .06], redondeo: .008, textura: 'madera' }))] }],
    silla: ['Una silla', { nombre: 'Silla', piezas: [
      { nombre: 'asiento', forma: 'caja', color: '#8a6238', pos: [0, .44, 0], tam: [.42, .04, .42], redondeo: .01, textura: 'madera' },
      ...[[1, 1], [-1, 1], [1, -1], [-1, -1]].map(([x, z], i) => ({ nombre: `pata ${i + 1}`, forma: 'caja', color: '#6e4a2a', pos: [x * .18, .21, z * .18], tam: [.04, .42, .04], redondeo: .006, textura: 'madera' })),
      ...[1, -1].map((x, i) => ({ nombre: `montante ${i + 1}`, forma: 'caja', color: '#6e4a2a', pos: [x * .18, .66, -.18], tam: [.04, .46, .04], redondeo: .006, textura: 'madera' })),
      { nombre: 'travesaño alto', forma: 'caja', color: '#8a6238', pos: [0, .84, -.18], tam: [.4, .08, .025], redondeo: .008, textura: 'madera' },
      { nombre: 'travesaño bajo', forma: 'caja', color: '#8a6238', pos: [0, .62, -.18], tam: [.34, .05, .02], redondeo: .006, textura: 'madera' }] }],
    estanteria: ['Una estantería', { nombre: 'Estantería', piezas: [
      ...[1, -1].map((x, i) => ({ nombre: `lado ${i + 1}`, forma: 'caja', color: '#7a5434', pos: [x * .39, .9, 0], tam: [.03, 1.8, .3], redondeo: .006, textura: 'madera' })),
      ...[.05, .5, .95, 1.4, 1.785].map((y, i) => ({ nombre: `balda ${i + 1}`, forma: 'caja', color: '#8a6238', pos: [0, y, 0], tam: [.8, .03, .3], redondeo: .006, textura: 'madera' })),
      { nombre: 'fondo', forma: 'caja', color: '#5e4029', pos: [0, .9, -.14], tam: [.78, 1.76, .015], textura: 'madera' }] }],
    armario: ['Un armario con puertas', { nombre: 'Armario', piezas: [
      { nombre: 'fondo', forma: 'caja', color: '#5e4029', pos: [0, .95, -.24], tam: [1.1, 1.8, .02], textura: 'madera' },
      ...[1, -1].map((x, i) => ({ nombre: `lado ${i + 1}`, forma: 'caja', color: '#7a5238', pos: [x * .56, .95, 0], tam: [.03, 1.9, .5], redondeo: .008, textura: 'madera' })),
      { nombre: 'techo', forma: 'caja', color: '#6a4a30', pos: [0, 1.915, 0], tam: [1.2, .03, .52], redondeo: .01, textura: 'madera' },
      { nombre: 'suelo', forma: 'caja', color: '#6a4a30', pos: [0, .085, 0], tam: [1.1, .03, .5], redondeo: .008, textura: 'madera' },
      { nombre: 'balda', forma: 'caja', color: '#6a4a30', pos: [0, 1.2, 0], tam: [1.08, .025, .46], redondeo: .006, textura: 'madera' }],
      partes: [
        { id: 'puertaI', pivote: [-.56, .1, .26], mueve: 'giro', eje: [0, 1, 0], hasta: -100, piezas: [{ nombre: 'hoja izquierda', forma: 'caja', color: '#8a5e3a', pos: [-.28, .98, .265], tam: [.56, 1.76, .03], redondeo: .01, textura: 'madera' }, { nombre: 'tirador izquierdo', forma: 'cilindro', color: '#b8974a', pos: [-.04, .95, .295], tam: [.025, .12, .025], redondeo: .004, textura: 'metal' }] },
        { id: 'puertaD', pivote: [.56, .1, .26], mueve: 'giro', eje: [0, 1, 0], hasta: 100, piezas: [{ nombre: 'hoja derecha', forma: 'caja', color: '#8a5e3a', pos: [.28, .98, .265], tam: [.56, 1.76, .03], redondeo: .01, textura: 'madera' }, { nombre: 'tirador derecho', forma: 'cilindro', color: '#b8974a', pos: [.04, .95, .295], tam: [.025, .12, .025], redondeo: .004, textura: 'metal' }] }] }],
  }

  // ───────── Estado
  let activo = false, herr = 'mover', paso = .05, giro15 = true, sels = [], parteActiva = -1, arrastre = null, flota = null
  const ver = { rejilla: true, persona: true }, abre = {}, cacheGeo = new Map(), mat = new T.MeshBasicMaterial({ side: T.DoubleSide })
  const R = () => ctx.R(), px = () => ctx.px(), vista = ctx.lienzo
  const lista = p => p < 0 ? R().piezas : R().partes?.[p]?.piezas
  const pieza = r => lista(r.p)?.[r.i]
  const mismo = (a, b) => a.p === b.p && a.i === b.i
  const esta = r => sels.some(s => mismo(s, r))
  const primera = () => sels.at(-1)
  const todas = () => [...R().piezas.map((pz, i) => ({ p: -1, i, pz })), ...(R().partes ?? []).flatMap((q, p) => q.piezas.map((pz, i) => ({ p, i, pz })))]
  const etiqueta = (pz, i, p) => pz.nombre || `${FORMA[pz.forma] ?? pz.forma} ${i + 1}${p >= 0 ? '' : ''}`
  const q3 = pz => new T.Quaternion().setFromEuler(new T.Euler(...pz.giro.map(g => g * PI / 180)))
  const ajusta = (v, s = paso) => s > 0 ? round(v / s) * s : v
  const limpia = v => +v.toFixed(4)

  /** Cambia la receta con `f(receta)`, la sanea, vuelve a montar el modelo y refresca el panel. `junta`: sigue en la misma entrada del historial (arrastres). */
  function edita(f, junta = false) {
    ctx.cambia(r => { f(r); const p = As.sanear(r); for (const k of Object.keys(r)) delete r[k]; Object.assign(r, p) }, junta)
    sels = sels.filter(s => pieza(s)); if (parteActiva >= R().partes?.length) parteActiva = -1
    refrescar()
  }

  // ───────── Geometría de las piezas para elegir y dibujar
  function geos(pz) {
    const clave = JSON.stringify({ ...pz, color: 0, nombre: 0 })
    if (!cacheGeo.has(clave)) { if (cacheGeo.size > 600) cacheGeo.clear(); cacheGeo.set(clave, As.geometriasPieza(JSON.parse(JSON.stringify(pz)))) }
    return cacheGeo.get(clave)
  }
  function elegir(x, y) {
    const ray = px().rayo(x, y); let mejor = null
    for (const t of todas()) for (const g of geos(t.pz)) {
      const m = new T.Mesh(g, mat), h = new T.Raycaster(ray.origin, ray.direction).intersectObject(m, false)[0]
      if (h && (!mejor || h.distance < mejor.d)) mejor = { p: t.p, i: t.i, d: h.distance }
    }
    return mejor
  }
  const vertices = pz => geos(pz).flatMap(g => { const a = g.attributes.position.array, v = []; for (let i = 0; i < a.length; i += 9 * max(1, round(a.length / 9 / 700))) v.push(new T.Vector3(a[i], a[i + 1], a[i + 2])); return v })

  // ───────── Dibujo encima del modelo
  const ov = nuevo('canvas', { id: 'ed-ov', hidden: true }); ov.setAttribute('aria-hidden', 'true'); vista.parentElement.append(ov)
  const A = (...v) => px().aPantalla(new T.Vector3(...v))
  const escalaPx = () => vista.clientHeight / (px().camara.top - px().camara.bottom)
  function casco(puntos) {
    const p = [...puntos].sort((a, b) => a[0] - b[0] || a[1] - b[1]), cr = (o, a, b) => (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0]), h = []
    for (const q of p) { while (h.length >= 2 && cr(h.at(-2), h.at(-1), q) <= 0) h.pop(); h.push(q) }
    const n = h.length + 1
    for (const q of p.toReversed().slice(1)) { while (h.length >= n && cr(h.at(-2), h.at(-1), q) <= 0) h.pop(); h.push(q) }
    return h.slice(0, -1)
  }
  function cajaOrientada(pz) {
    const q = q3(pz), c = new T.Vector3(...pz.pos), pts = []
    for (const a of [-1, 1]) for (const b of [-1, 1]) for (const d of [-1, 1]) pts.push(new T.Vector3(a * pz.tam[0] / 2, b * pz.tam[1] / 2, d * pz.tam[2] / 2).applyQuaternion(q).add(c))
    return pts
  }
  const ARISTAS = [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]
  function asas(pz) { // lo que se puede coger de la pieza elegida, según la herramienta
    const c = new T.Vector3(...pz.pos), k = 70 / escalaPx(), q = q3(pz), h = []
    if (herr === 'mover') for (let e = 0; e < 3; e++) { const d = [0, 0, 0]; d[e] = 1; h.push({ tipo: 'flecha', e, a: c.clone(), b: c.clone().addScaledVector(new T.Vector3(...d), k), color: COLOR_EJE[e] }) }
    if (herr === 'girar') for (let e = 0; e < 3; e++) { const pts = []; for (let j = 0; j < 48; j++) { const t = j / 48 * 2 * PI, v = [0, 0, 0]; v[(e + 1) % 3] = cos(t) * k * .8; v[(e + 2) % 3] = sin(t) * k * .8; pts.push(c.clone().add(new T.Vector3(...v))) } h.push({ tipo: 'anillo', e, pts, color: COLOR_EJE[e] }) }
    if (herr === 'tamano') for (let e = 0; e < 3; e++) for (const s of [1, -1]) { const d = [0, 0, 0]; d[e] = s * pz.tam[e] / 2; h.push({ tipo: 'cara', e, s, a: c.clone().add(new T.Vector3(...d).applyQuaternion(q)), dir: new T.Vector3(...[0, 0, 0].map((_, j) => +(j === e) * s)).applyQuaternion(q), color: COLOR_EJE[e] }) }
    return h
  }
  function pintar() {
    if (ov.hidden !== !activo) ov.hidden = !activo
    if (!activo || !px()) return
    const pr = min(devicePixelRatio || 1, 2), W = vista.clientWidth, H = vista.clientHeight
    if (ov.width !== round(W * pr) || ov.height !== round(H * pr)) { ov.width = round(W * pr); ov.height = round(H * pr) }
    const g = ov.getContext('2d'); g.setTransform(pr, 0, 0, pr, 0, 0); g.clearRect(0, 0, W, H); g.lineJoin = 'round'
    const linea = (a, b, color, ancho = 1, punteada = false) => { g.beginPath(); g.moveTo(...A(...a)); g.lineTo(...A(...b)); g.strokeStyle = color; g.lineWidth = ancho; g.setLineDash(punteada ? [5, 4] : []); g.stroke(); g.setLineDash([]) }
    const m = ctx.modelo(), mitad = max(2, Math.ceil((m?.ancho ?? 1) / 2 + 1))
    if (ver.rejilla) {
      for (let i = -mitad; i <= mitad; i++) { const eje = i === 0, c = eje ? 'rgba(255,255,255,.55)' : 'rgba(255,255,255,.22)'; linea([i, 0, -mitad], [i, 0, mitad], c, eje ? 1.5 : 1); linea([-mitad, 0, i], [mitad, 0, i], c, eje ? 1.5 : 1) }
      g.fillStyle = 'rgba(255,255,255,.8)'; g.font = '13px sans-serif'; g.fillText('Cuadros de 1 m', ...A(-mitad, 0, mitad).map((v, i) => v + (i ? 16 : -2)))
    }
    if (ver.persona) {
      const der = new T.Vector3().setFromMatrixColumn(px().camara.matrixWorld, 0), b = der.clone().multiplyScalar(-((m?.ancho ?? 1) / 2 + .55))
      const P = (u, v) => A(b.x + der.x * u, v, b.z + der.z * u), rect = (u0, v0, u1, v1) => { g.beginPath(); for (const [i, [u, v]] of [[u0, v0], [u1, v0], [u1, v1], [u0, v1]].entries()) g[i ? 'lineTo' : 'moveTo'](...P(u, v)); g.closePath(); g.fill(); g.stroke() }
      g.fillStyle = 'rgba(255,255,255,.16)'; g.strokeStyle = 'rgba(255,255,255,.75)'; g.lineWidth = 1.5
      rect(-.14, 0, -.01, .82); rect(.01, 0, .14, .82); rect(-.2, .82, .2, 1.46); rect(-.3, .78, -.21, 1.44); rect(.21, .78, .3, 1.44)
      g.beginPath(); for (let j = 0; j <= 24; j++) g[j ? 'lineTo' : 'moveTo'](...P(cos(j / 24 * 2 * PI) * .105, 1.59 + sin(j / 24 * 2 * PI) * .115)); g.closePath(); g.fill(); g.stroke()
      g.fillStyle = 'rgba(255,255,255,.9)'; g.font = '13px sans-serif'; g.fillText('Persona de 1,7 m', ...P(-.3, -.12))
    }
    for (const s of sels) {
      const pz = pieza(s); if (!pz) continue
      const h = casco(vertices(pz).map(v => A(v.x, v.y, v.z)))
      if (h.length > 2) { g.beginPath(); h.forEach((p, i) => g[i ? 'lineTo' : 'moveTo'](...p)); g.closePath(); g.fillStyle = 'rgba(255,214,64,.22)'; g.fill(); g.strokeStyle = '#ffd640'; g.lineWidth = 2; g.stroke() }
      const c = cajaOrientada(pz); for (const [a, b] of ARISTAS) linea(c[a].toArray(), c[b].toArray(), 'rgba(255,214,64,.75)', 1, true)
    }
    const pz = primera() && pieza(primera())
    if (pz) {
      for (const h of asas(pz)) {
        const vivo = arrastre?.h?.tipo === h.tipo && arrastre.h.e === h.e && arrastre.h.s === h.s, fuerte = vivo || flota?.tipo === h.tipo && flota.e === h.e && flota.s === h.s
        g.strokeStyle = g.fillStyle = h.color; g.lineWidth = fuerte ? 5 : 3
        if (h.tipo === 'flecha') { const a = A(...h.a.toArray()), b = A(...h.b.toArray()), t = atan2(b[1] - a[1], b[0] - a[0]); g.beginPath(); g.moveTo(...a); g.lineTo(...b); g.stroke(); g.beginPath(); g.moveTo(...b); g.lineTo(b[0] - 12 * cos(t - .45), b[1] - 12 * sin(t - .45)); g.lineTo(b[0] - 12 * cos(t + .45), b[1] - 12 * sin(t + .45)); g.closePath(); g.fill() }
        if (h.tipo === 'anillo') { g.beginPath(); h.pts.forEach((p, i) => g[i ? 'lineTo' : 'moveTo'](...A(...p.toArray()))); g.closePath(); g.stroke() }
        if (h.tipo === 'cara') { const a = A(...h.a.toArray()); g.fillRect(a[0] - (fuerte ? 8 : 6), a[1] - (fuerte ? 8 : 6), fuerte ? 16 : 12, fuerte ? 16 : 12); g.strokeStyle = '#14231e'; g.lineWidth = 1.5; g.strokeRect(a[0] - 6, a[1] - 6, 12, 12) }
      }
    }
    const q = R().partes?.[parteActiva]
    if (q) { // el pivote de la parte, con su eje y hasta dónde llega
      const c = new T.Vector3(...q.pivote), e = new T.Vector3(...q.eje), k = 70 / escalaPx(), a = A(...c.toArray())
      linea(c.clone().addScaledVector(e, -k * .8).toArray(), c.clone().addScaledVector(e, k * .8).toArray(), '#ff8bd0', 2, true)
      if (q.mueve === 'giro') { // un arco con el recorrido: una punta de la parte, girada hasta el final
        const pts = sels.filter(s => s.p === parteActiva).flatMap(s => vertices(pieza(s))); const lejos = pts.sort((u, v) => v.distanceTo(c) - u.distanceTo(c))[0]
        if (lejos) { const qa = new T.Quaternion(); g.beginPath(); for (let j = 0; j <= 20; j++) { qa.setFromAxisAngle(e, q.hasta * j / 20 * PI / 180); const p = lejos.clone().sub(c).applyQuaternion(qa).add(c); g[j ? 'lineTo' : 'moveTo'](...A(...p.toArray())) } g.strokeStyle = '#ff8bd0'; g.lineWidth = 2; g.stroke() }
      } else linea(c.toArray(), c.clone().addScaledVector(e, q.hasta).toArray(), '#ff8bd0', 4)
      g.beginPath(); g.arc(a[0], a[1], flota?.tipo === 'pivote' ? 10 : 8, 0, 2 * PI); g.fillStyle = '#ff8bd0'; g.fill(); g.strokeStyle = '#14231e'; g.lineWidth = 2; g.stroke()
      g.fillStyle = '#ffd5ee'; g.font = '13px sans-serif'; g.fillText(`Pivote de ${q.id}`, a[0] + 12, a[1] - 8)
    }
  }

  // ───────── Ratón
  const pos = e => { const r = vista.getBoundingClientRect(); return [e.clientX - r.left, e.clientY - r.top] }
  const dSeg = (p, a, b) => { const dx = b[0] - a[0], dy = b[1] - a[1], l = dx * dx + dy * dy, t = l ? max(0, min(1, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / l)) : 0; return hypot(p[0] - a[0] - t * dx, p[1] - a[1] - t * dy) }
  function asaEn(x, y) {
    const q = R().partes?.[parteActiva]
    if (q) { const a = A(...q.pivote); if (hypot(x - a[0], y - a[1]) < 12) return { tipo: 'pivote' } }
    const pz = primera() && pieza(primera()); if (!pz) return null
    let mejor = null
    for (const h of asas(pz)) {
      let d = 99
      if (h.tipo === 'flecha') d = dSeg([x, y], A(...h.a.toArray()), A(...h.b.toArray()))
      if (h.tipo === 'anillo') { const P = h.pts.map(p => A(...p.toArray())); for (let i = 0; i < P.length; i++) d = min(d, dSeg([x, y], P[i], P[(i + 1) % P.length])) }
      if (h.tipo === 'cara') { const a = A(...h.a.toArray()); d = hypot(x - a[0], y - a[1]) - 3 }
      if (d < 9 && (!mejor || d < mejor.d)) mejor = { ...h, d }
    }
    return mejor
  }
  const planoY = (ray, y) => { const t = (y - ray.origin.y) / ray.direction.y; return ray.origin.clone().addScaledVector(ray.direction, t) }
  const pxPorMetro = (c, dir) => { const a = A(...c.toArray()), b = A(...c.clone().add(dir).toArray()); return [b[0] - a[0], b[1] - a[1]] }

  function empezar(h, x, y, e) {
    const s = primera(); if (!s) return
    const pz = pieza(s), c = new T.Vector3(...pz.pos)
    arrastre = { h, x0: x, y0: y, s, ini: JSON.parse(JSON.stringify(pz)), c0: c, movido: false, nuevo: true, cuerpo: h.tipo === 'cuerpo', vertical: e.shiftKey }
    if (h.tipo === 'cuerpo') arrastre.golpe0 = planoY(px().rayo(x, y), c.y)
    if (h.tipo === 'pivote') { const q = R().partes[parteActiva]; arrastre.ini = JSON.parse(JSON.stringify(q)); arrastre.c0 = new T.Vector3(...q.pivote); arrastre.golpe0 = planoY(px().rayo(x, y), q.pivote[1]); arrastre.s = { p: parteActiva } }
  }
  function mueve(e) {
    const [x, y] = pos(e), a = arrastre, dx = x - a.x0, dy = y - a.y0
    if (!a.movido && hypot(dx, dy) < 4) return
    a.movido = true
    const h = a.h, ini = a.ini, j = a.nuevo; a.nuevo = false
    if (h.tipo === 'pivote') {
      const p = a.vertical ? new T.Vector3(a.c0.x, a.c0.y - dy / escalaPx() / .82, a.c0.z) : a.c0.clone().add(planoY(px().rayo(x, y), a.c0.y).sub(a.golpe0))
      return edita(r => { r.partes[a.s.p].pivote = [ajusta(p.x), ajusta(p.y), ajusta(p.z)].map(limpia) }, !j)
    }
    if (h.tipo === 'cuerpo' || h.tipo === 'flecha') {
      let n
      if (h.tipo === 'cuerpo') n = a.vertical ? new T.Vector3(a.c0.x, a.c0.y - dy / escalaPx() / .82, a.c0.z) : a.c0.clone().add(planoY(px().rayo(x, y), a.c0.y).sub(a.golpe0))
      else { const d = [0, 0, 0]; d[h.e] = 1; const v = new T.Vector3(...d), [sx, sy] = pxPorMetro(a.c0, v), l2 = sx * sx + sy * sy; n = a.c0.clone().addScaledVector(v, l2 ? (dx * sx + dy * sy) / l2 : 0) }
      const ejes = h.tipo === 'cuerpo' ? (a.vertical ? [1] : [0, 2]) : [h.e]
      const nueva = [...ini.pos]; for (const k of ejes) nueva[k] = limpia(ajusta(n.getComponent(k)))
      return edita(r => { pieza2(r, a.s).pos = nueva }, !j)
    }
    if (h.tipo === 'anillo') {
      const P = h.pts.map(p => A(...p.toArray())), c = A(...a.c0.toArray())
      let k = 0, mejor = 1e9; for (let i = 0; i < P.length; i++) { const d = dSeg([a.x0, a.y0], P[i], P[(i + 1) % P.length]); if (d < mejor) { mejor = d; k = i } }
      const t = [P[(k + 1) % P.length][0] - P[k][0], P[(k + 1) % P.length][1] - P[k][1]], l = hypot(...t) || 1, radio = P.reduce((s, p) => s + hypot(p[0] - c[0], p[1] - c[1]), 0) / P.length
      let ang = (dx * t[0] + dy * t[1]) / l / max(20, radio), grados = ang * 180 / PI; if (giro15) grados = round(grados / 15) * 15
      const eje = [0, 0, 0]; eje[h.e] = 1
      const qn = new T.Quaternion().setFromAxisAngle(new T.Vector3(...eje), grados * PI / 180).multiply(new T.Quaternion().setFromEuler(new T.Euler(...ini.giro.map(g => g * PI / 180)))), eu = new T.Euler().setFromQuaternion(qn)
      return edita(r => { pieza2(r, a.s).giro = [eu.x, eu.y, eu.z].map(v => limpia(v * 180 / PI)) }, !j)
    }
    if (h.tipo === 'cara') {
      const [sx, sy] = pxPorMetro(a.c0, h.dir), l2 = sx * sx + sy * sy, d = l2 ? (dx * sx + dy * sy) / l2 : 0, nuevaLong = max(.01, limpia(ajusta(ini.tam[h.e] + d)))
      const real = nuevaLong - ini.tam[h.e], tam = [...ini.tam]; tam[h.e] = nuevaLong
      const pos = new T.Vector3(...ini.pos).addScaledVector(h.dir, real / 2).toArray().map(limpia)
      return edita(r => { const p = pieza2(r, a.s); p.tam = tam; p.pos = pos }, !j)
    }
  }
  const pieza2 = (r, s) => (s.p < 0 ? r.piezas : r.partes[s.p].piezas)[s.i]

  function abajo(e) {
    if (!activo) return false
    const [x, y] = pos(e)
    const h = asaEn(x, y); if (h) { vista.setPointerCapture?.(e.pointerId); empezar(h, x, y, e); return true }
    const hit = elegir(x, y)
    if (hit) {
      const r = { p: hit.p, i: hit.i }
      if (e.shiftKey) sels = esta(r) ? sels.filter(s => !mismo(s, r)) : [...sels, r]
      else if (!esta(r)) sels = [r]; else sels = [...sels.filter(s => !mismo(s, r)), r]
      if (r.p >= 0) parteActiva = r.p
      refrescar(); try { vista.setPointerCapture(e.pointerId) } catch {}
      if (herr === 'mover' && esta(r)) empezar({ tipo: 'cuerpo' }, x, y, e)
      return true
    }
    arrastre = { vacio: [x, y] }; return false
  }
  function mover(e) {
    if (!activo) return false
    if (arrastre?.h) { mueve(e); return true }
    if (!arrastre) { const [x, y] = pos(e), h = asaEn(x, y); const nueva = h ? { tipo: h.tipo, e: h.e, s: h.s } : null; if (JSON.stringify(nueva) !== JSON.stringify(flota)) flota = nueva; vista.style.cursor = h ? 'pointer' : elegir(x, y) ? 'move' : '' }
    return false
  }
  function arriba(e) {
    const a = arrastre; arrastre = null
    if (a?.vacio && e && hypot(pos(e)[0] - a.vacio[0], pos(e)[1] - a.vacio[1]) < 4 && sels.length) { sels = []; refrescar() }
    return !!a?.h
  }
  const moviendo = () => !!arrastre?.h

  // ───────── Teclado
  const edit = e => /^(INPUT|TEXTAREA|SELECT)$/.test(e.target.tagName) && e.target.type !== 'checkbox' && e.target.type !== 'range' && e.target.type !== 'button'
  const gira15 = () => giro15 ? 15 : 5
  addEventListener('keydown', e => {
    const mod = e.metaKey || e.ctrlKey, k = e.key, s = max(.01, paso || .01) * (e.shiftKey ? 5 : 1), texto = /^(TEXTAREA)$/.test(e.target.tagName) || e.target.tagName === 'INPUT' && /^(text|number)$/.test(e.target.type)
    if (!activo || texto) return
    if (!mod && (edit(e) || e.target.closest?.('#ed-lista') && /^Arrow(Up|Down)$/.test(k) || e.target.closest?.('summary') && k === ' ')) return
    if (mod && (k.toLowerCase() === 'z' || k.toLowerCase() === 'y')) { if (ctx.dentro) return; e.preventDefault(); return ctx[k.toLowerCase() === 'z' && !e.shiftKey ? 'deshacer' : 'rehacer']() } // dentro de la aplicación, Ctrl Z ya lo recoge ella
    if (mod && k.toLowerCase() === 'd') { e.preventDefault(); return duplicar() }
    if (mod || e.altKey && !k.startsWith('Arrow')) return
    if (k === 'Escape') { sels = []; return refrescar() }
    if (!sels.length) { if (k === '[' || k === ']') { e.preventDefault(); return cicla(k === ']' ? 1 : -1) } return }
    if (k === 'Delete' || k === 'Backspace') { e.preventDefault(); return borrar() }
    if (k === '[' || k === ']') { e.preventDefault(); return cicla(k === ']' ? 1 : -1) }
    if (k === '1' || k === '2' || k === '3') { herramienta(['mover', 'girar', 'tamano'][+k - 1]); return }
    const dir = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] }[k]
    const vert = k === '+' || k === '=' || k === 'PageUp' ? 1 : k === '-' || k === 'PageDown' ? -1 : 0
    if (!dir && !vert && k !== ',' && k !== '.') return
    e.preventDefault()
    edita(r => {
      for (const t of sels) {
        const p = pieza2(r, t)
        if (herr === 'mover') { if (dir) { p.pos[0] += dir[0] * s; p.pos[2] += dir[1] * s } if (vert) p.pos[1] += vert * s; p.pos = p.pos.map(v => limpia(ajusta(v, s))) }
        else if (herr === 'girar') { const g = e.shiftKey ? 90 : gira15(); if (dir) { p.giro[1] += dir[0] * g; p.giro[0] += dir[1] * g } if (vert) p.giro[2] += vert * g; if (k === '.') p.giro[1] += g; if (k === ',') p.giro[1] -= g }
        else { if (dir) { p.tam[0] += dir[0] * s; p.tam[2] -= dir[1] * s } if (vert) p.tam[1] += vert * s; p.tam = p.tam.map(v => limpia(max(.01, v))) }
        if (k === '.' && herr !== 'girar') p.giro[1] += gira15(); if (k === ',' && herr !== 'girar') p.giro[1] -= gira15()
      }
    }, false)
  }, true)
  function cicla(d) {
    const t = todas(); if (!t.length) return
    const k = primera() ? t.findIndex(x => mismo(x, primera())) : -1, n = t[(k + d + t.length) % t.length]
    sels = [{ p: n.p, i: n.i }]; if (n.p >= 0) parteActiva = n.p; refrescar()
  }

  // ───────── Acciones sobre las piezas
  const copia = x => JSON.parse(JSON.stringify(x))
  function anadir(forma) {
    const base = NUEVA[forma] ?? NUEVA.caja, tam = base.tam, ref = primera() && pieza(primera())
    const nueva = { forma, color: ref?.color ?? '#8a6a48', pos: [limpia(ajusta((ref?.pos[0] ?? 0) + .1)), limpia(tam[1] / 2), limpia(ajusta((ref?.pos[2] ?? 0) + .1))], giro: [0, 0, 0], ...copia(base) }
    let k; edita(r => { r.piezas.push(nueva); k = r.piezas.length - 1 }); sels = [{ p: -1, i: k }]; refrescar(); ctx.avisa(`Añadida una pieza: ${FORMA[forma].toLowerCase()}. Muévela con las flechas de colores o con las teclas.`)
  }
  function duplicar(reflejar = false) {
    if (!sels.length) return ctx.avisa('Elige primero una pieza.')
    const nuevas = []
    edita(r => {
      for (const s of sels) {
        const o = copia(pieza2(r, s)); delete o.nombre
        if (reflejar) { o.pos[0] = limpia(-o.pos[0]); o.giro = [o.giro[0], -o.giro[1], -o.giro[2]]; if (o.repite?.paso) o.repite.paso[0] *= -1; if (abs(o.pos[0]) < .001) o.pos[0] = .001 } else o.pos[0] = limpia(o.pos[0] + .1)
        const l = s.p < 0 ? r.piezas : r.partes[s.p].piezas; l.push(o); nuevas.push({ p: s.p, i: l.length - 1 })
      }
    })
    sels = nuevas; refrescar(); ctx.avisa(reflejar ? 'Pieza reflejada al otro lado.' : 'Pieza duplicada, un poco a un lado.')
  }
  function borrar() {
    if (!sels.length) return
    const total = todas().length
    if (sels.length >= total) return ctx.avisa('Un objeto necesita al menos una pieza.')
    edita(r => { const marca = sels.map(s => pieza2(r, s)); r.piezas = r.piezas.filter(p => !marca.includes(p)); for (const q of r.partes ?? []) q.piezas = q.piezas.filter(p => !marca.includes(p)) })
    sels = []; refrescar(); ctx.avisa('Pieza borrada. Puedes deshacer.')
  }

  // ───────── Partes móviles
  function agrupar() {
    const cuerpo = sels.filter(s => s.p < 0)
    if (!cuerpo.length) return ctx.avisa('Elige primero, en el modelo o en la lista, las piezas que se van a mover juntas (con Mayús para varias).')
    if (cuerpo.length >= R().piezas.length) return ctx.avisa('Deja al menos una pieza fija: el resto del objeto.')
    const pts = cuerpo.flatMap(s => vertices(pieza(s))), cj = new T.Box3().setFromPoints(pts)
    let n = (R().partes?.length ?? 0) + 1, id; const ids = new Set(R().partes?.map(q => q.id)); do id = 'parte' + n++; while (ids.has(id))
    edita(r => {
      const marca = cuerpo.map(s => r.piezas[s.i]); r.piezas = r.piezas.filter(p => !marca.includes(p))
      ;(r.partes ??= []).push({ id, piezas: marca, pivote: [cj.min.x, cj.min.y, cj.max.z].map(limpia), mueve: 'giro', eje: [0, 1, 0], hasta: -90 })
    })
    parteActiva = R().partes.length - 1; sels = R().partes[parteActiva].piezas.map((_, i) => ({ p: parteActiva, i })); refrescar()
    ctx.avisa('Parte nueva creada. El punto rosa es su pivote (la bisagra): arrástralo o escribe sus números, y prueba «Ver cómo se abre».')
  }
  function soltarDeParte() {
    const dentro = sels.filter(s => s.p >= 0); if (!dentro.length) return ctx.avisa('Elige una pieza de una parte para sacarla.')
    const marca = []; edita(r => { for (const s of dentro) { const p = pieza2(r, s); marca.push(p); } for (const q of r.partes) { r.piezas.push(...q.piezas.filter(p => marca.includes(p))); q.piezas = q.piezas.filter(p => !marca.includes(p)) } })
    sels = []; refrescar()
  }
  function quitarParte() {
    const q = R().partes?.[parteActiva]; if (!q) return
    edita(r => { r.piezas.push(...r.partes[parteActiva].piezas); r.partes.splice(parteActiva, 1); if (!r.partes.length) delete r.partes })
    parteActiva = -1; sels = []; abre[q.id] = 0; refrescar()
  }

  // ───────── Panel
  const panel = ctx.panel, campos = {}
  let firma = '', archivoAbierto = null
  const fila = (texto, ...hijos) => nuevo('div', { className: 'c' }, nuevo('label', { textContent: texto }), ...(hijos.some(h => h.type === 'range') || hijos.length < 2 ? hijos : [nuevo('span', { className: 'ctl' }, ...hijos)]))
  function numero(id, texto, paso, alCambiar, unidad = 'm') {
    const i = nuevo('input', { type: 'number', step: paso, id: 'ed-' + id }); i.setAttribute('aria-label', `${texto}, en ${unidad === 'm' ? 'metros' : 'grados'}`)
    i.onchange = () => { const v = parseFloat(String(i.value).replace(',', '.')); if (Number.isFinite(v)) alCambiar(v); else refrescar() }
    campos[id] = i; return i
  }
  function trio(id, titulo, paso, leer, poner, unidad, nombres) {
    const caja = nuevo('div', { className: 'trio' }), t = nuevo('div', { className: 'tit', textContent: titulo })
    nombres.forEach((n, k) => { const i = numero(`${id}${k}`, `${titulo}: ${n}`, paso, v => poner(k, v), unidad); caja.append(nuevo('label', { className: 'n' }, nuevo('span', { textContent: n }), i)) })
    return nuevo('div', {}, t, caja)
  }
  const sel = (id, opciones, alCambiar, texto) => { const s = nuevo('select', { id: 'ed-' + id }); s.setAttribute('aria-label', texto); s.append(...Object.entries(opciones).map(([v, t]) => nuevo('option', { value: v, textContent: t }))); s.onchange = () => alCambiar(s.value); campos[id] = s; return s }
  const marca = (id, texto, alCambiar) => { const i = nuevo('input', { type: 'checkbox', id: 'ed-' + id }); i.onchange = () => alCambiar(i.checked); campos[id] = i; const f = fila(texto, i); f.classList.add('lado'); return f }
  const boton = (texto, f, extra = {}) => nuevo('button', { textContent: texto, onclick: f, ...extra })
  const cambiaPieza = (f, junta) => edita(r => { for (const s of sels) f(pieza2(r, s), r) }, junta)

  function construir() {
    const listaPiezas = nuevo('div', { id: 'ed-lista', role: 'group' }); listaPiezas.setAttribute('aria-label', 'Piezas del objeto'); campos.lista = listaPiezas
    const bases = sel('base', Object.fromEntries(Object.entries(BASES).map(([k, [n]]) => [k, n])), () => {}, 'Base para empezar')
    const abrirSel = sel('abrir', { '': 'Cargando…' }, () => {}, 'Objeto del juego para abrir'); campos.abrir = abrirSel
    const formas = sel('nueva', FORMA, () => {}, 'Forma de la pieza nueva')
    const tipoFormas = sel('forma', FORMA, v => cambiaPieza(p => {
      const d = NUEVA[v] ?? {}; p.forma = v
      for (const k of ['perfil', 'lados', 'hinchado', 'pliegues', 'suave']) { if (k in d) p[k] ??= copia(d[k]); else delete p[k] }
      if (!['caja', 'cilindro'].includes(v)) delete p.redondeo
    }), 'Forma de la pieza')
    const color = nuevo('input', { type: 'color', id: 'ed-color' }); color.setAttribute('aria-label', 'Color de la pieza'); color.oninput = () => cambiaPieza(p => { p.color = color.value }, true); campos.color = color
    const nombre = nuevo('input', { type: 'text', id: 'ed-nombrepieza', maxLength: 40 }); nombre.setAttribute('aria-label', 'Nombre de la pieza'); nombre.onchange = () => cambiaPieza(p => { nombre.value.trim() ? p.nombre = nombre.value.trim() : delete p.nombre }); campos.nombrepieza = nombre
    const textura = sel('textura', TEXTURA, v => cambiaPieza(p => { v ? p.textura = v : delete p.textura }), 'Textura de la pieza')
    const objeto = nuevo('input', { type: 'text', id: 'ed-nombre', maxLength: 60 }); objeto.setAttribute('aria-label', 'Nombre del objeto'); campos.nombre = objeto
    objeto.onchange = () => { archivoAbierto = null; edita(r => { r.nombre = objeto.value.trim() || 'Sin nombre' }) }; objeto.oninput = () => { archivoAbierto = null; mostrarArchivo(objeto.value) }
    const hastaI = numero('hasta', 'Hasta dónde se mueve', 1, v => edita(r => { r.partes[parteActiva].hasta = v }), 'º')
    const abrirR = nuevo('input', { type: 'range', min: 0, max: 1, step: .01, value: 0, id: 'ed-abrir-cuanto' }); abrirR.setAttribute('aria-label', 'Ver cómo se abre'); campos.cuanto = abrirR
    const salida = nuevo('output', { textContent: '0 %' }); campos.cuantoSalida = salida
    abrirR.oninput = () => { const q = R().partes?.[parteActiva]; if (!q) return; abre[q.id] = +abrirR.value; salida.textContent = round(abrirR.value * 100) + ' %'; ctx.dibujar() }
    const partes = nuevo('div', { id: 'ed-partes' }); campos.partes = partes
    const ajuste = sel('ajuste', { 1: 'Cada 5 cm', 2: 'Cada 1 cm', 0: 'Libre' }, v => { paso = v === '1' ? .05 : v === '2' ? .01 : 0 }, 'Ajuste a la rejilla al mover y cambiar de tamaño'); ajuste.value = '1'
    const grados = marca('giro15', 'Girar de 15° en 15°', v => { giro15 = v }); campos.giro15.checked = true
    const rej = marca('rejilla', 'Rejilla de 1 m', v => { ver.rejilla = v }); const per = marca('persona', 'Persona de 1,7 m', v => { ver.persona = v; ctx.encuadrar() }); campos.rejilla.checked = campos.persona.checked = true
    const nombreArchivo = nuevo('output', { id: 'ed-archivo' }); campos.archivo = nombreArchivo
    const estadoGuardar = nuevo('p', { id: 'ed-guardado', role: 'status' }); campos.guardado = estadoGuardar
    const sustituir = boton('Sí, sustituir el anterior', () => guardar(true), { hidden: true, id: 'ed-sustituir' }); campos.sustituir = sustituir
    const guardarB = boton('Guardar en el juego', () => guardar(false), { className: 'fuerte', id: 'ed-guardar' }); campos.guardarB = guardarB

    const seccion = (titulo, abierta, ...h) => { const d = nuevo('details', { open: abierta, className: 'ed-sec' }, nuevo('summary', { textContent: titulo })); d.append(...h); return d }
    const ayuda = nuevo('details', { className: 'ed-ayuda' }, nuevo('summary', { textContent: 'Atajos del teclado' }), nuevo('p', { innerHTML: '<b>[</b> y <b>]</b> eligen la pieza anterior o siguiente. <b>Flechas</b>: mueven (o giran o cambian el tamaño, según la herramienta); <b>+</b> y <b>-</b> suben y bajan. <b>1 2 3</b>: herramienta. <b>Mayús</b> con las flechas: pasos más grandes. <b>Ctrl D</b>: duplicar. <b>Suprimir</b>: borrar. <b>Ctrl Z</b> y <b>Ctrl Mayús Z</b>: deshacer y rehacer. <b>Esc</b>: soltar. En el modelo, <b>Mayús</b> al pinchar suma piezas, y <b>Mayús</b> al arrastrar una pieza la sube o la baja.' }))
    panel.replaceChildren(
      nuevo('p', { className: 'ed-intro', textContent: 'Pincha una pieza en el modelo o en la lista y arrástrala por las flechas de colores. Todo lo que se mide va en metros.' }),
      boton('Volver al generador', () => salir(), { id: 'ed-salir' }),
      seccion('Empezar', false, fila('Desde una base', bases, boton('Usar', () => empezarBase(bases.value), { id: 'ed-usar-base' })), fila('Un objeto del juego', abrirSel, boton('Abrir', () => abrirObjeto(abrirSel.value), { id: 'ed-abrir-objeto' }))),
      seccion('Piezas', true, listaPiezas, nuevo('div', { className: 'fila' }, formas, boton('Añadir', () => anadir(formas.value), { id: 'ed-anadir' })), nuevo('div', { className: 'fila' }, boton('Duplicar', () => duplicar(), { id: 'ed-duplicar' }), boton('Reflejar', () => duplicar(true), { id: 'ed-reflejar' }), boton('Borrar', borrar, { id: 'ed-borrar' }))),
      seccion('Pieza elegida', true, nuevo('div', { id: 'ed-nada', textContent: 'Aún no has elegido ninguna pieza.' }), nuevo('div', { id: 'ed-ficha-pieza' },
        nuevo('p', { className: 'ed-ayuda-corta', textContent: 'Arriba a la derecha eliges qué hacer con ella: mover, girar o cambiar el tamaño.' }),
        fila('Nombre', nombre), fila('Forma', tipoFormas), fila('Color', color), fila('Textura', textura),
        trio('pos', 'Dónde está (m)', .01, 0, (k, v) => cambiaPieza(p => { p.pos[k] = limpia(v) }), 'm', ['x', 'y (altura)', 'z']),
        trio('tam', 'Cuánto mide (m)', .01, 0, (k, v) => cambiaPieza(p => { p.tam[k] = limpia(max(.005, v)) }), 'm', ['ancho', 'alto', 'fondo']),
        trio('giro', 'Cómo está girada (°)', 1, 0, (k, v) => cambiaPieza(p => { p.giro[k] = limpia(v) }), '°', ['x', 'y', 'z']),
        fila('Canto redondeado (m)', numero('redondeo', 'Canto redondeado', .005, v => cambiaPieza(p => { v > 0 ? p.redondeo = limpia(v) : delete p.redondeo }))),
        marca('brilla', 'Da luz propia (llama, ventana)', v => cambiaPieza(p => { v ? p.brilla = true : delete p.brilla })), marca('cristal', 'Es de cristal', v => cambiaPieza(p => { v ? p.cristal = true : delete p.cristal })),
        marca('espejo', 'Se repite al otro lado', v => cambiaPieza(p => { v ? p.espejo = true : delete p.espejo })))),
      seccion('Partes que se mueven', false, nuevo('p', { textContent: 'Una parte son piezas que se mueven juntas: una puerta, un cajón, una tapa.' }), partes, nuevo('div', { className: 'fila' }, boton('Agrupar lo elegido en una parte', agrupar, { id: 'ed-agrupar' }), boton('Sacar de su parte', soltarDeParte, { id: 'ed-soltar' })),
        nuevo('div', { id: 'ed-ficha-parte' },
          fila('Nombre de la parte', (() => { const i = nuevo('input', { type: 'text', id: 'ed-idparte', maxLength: 30 }); i.setAttribute('aria-label', 'Nombre de la parte'); i.onchange = () => edita(r => { r.partes[parteActiva].id = i.value }); campos.idparte = i; return i })()),
          fila('Cómo se mueve', sel('mueve', { giro: 'Gira, como una puerta', desliza: 'Desliza, como un cajón' }, v => edita(r => { const q = r.partes[parteActiva]; q.mueve = v; q.hasta = v === 'giro' ? -90 : .3; q.eje = v === 'giro' ? [0, 1, 0] : [1, 0, 0] }), 'Cómo se mueve la parte')),
          fila('Alrededor de', sel('eje', NOMBRE_EJE, v => edita(r => { r.partes[parteActiva].eje = EJES[v] }), 'Eje del movimiento')),
          fila('Hasta dónde (° o m)', hastaI),
          trio('pivote', 'Pivote, la bisagra (m)', .01, 0, (k, v) => edita(r => { r.partes[parteActiva].pivote[k] = limpia(v) }), 'm', ['x', 'y', 'z']),
          fila('Ver cómo se abre', salida, abrirR), boton('Quitar la parte (sus piezas vuelven al objeto)', quitarParte, { id: 'ed-quitar-parte' }))),
      seccion('Ayudas para medir', false, herramientasAjuste(ajuste, grados), rej, per, ayuda),
      seccion('Guardar en el juego', true, fila('Nombre del objeto', objeto), nuevo('p', { className: 'ed-archivo' }, 'Se guardará como ', nombreArchivo), guardarB, sustituir, estadoGuardar))
  }
  const herramientasAjuste = (ajuste, grados) => nuevo('div', {}, fila('Al mover y medir', ajuste), grados)

  function herramienta(k) { herr = k; for (const t of ['mover', 'girar', 'tamano']) $(`ed-h-${t}`)?.setAttribute('aria-pressed', String(t === k)); ctx.dibujar() }
  const $ = id => document.getElementById(id)

  // ───────── Refresco del panel
  function refrescar() {
    if (!activo || !campos.lista) return
    const r = R(), fi = JSON.stringify([r.piezas.map(p => [p.nombre, p.forma, p.color]), (r.partes ?? []).map(q => [q.id, q.piezas.map(p => [p.nombre, p.forma, p.color])]), sels, parteActiva])
    if (fi !== firma) { firma = fi; pintarLista() }
    const pz = primera() && pieza(primera()); $('ed-nada').hidden = !!pz; $('ed-ficha-pieza').hidden = !pz
    const val = (id, v) => { const c = campos[id]; if (c && document.activeElement !== c) c.value = v }
    if (pz) {
      val('nombrepieza', pz.nombre ?? ''); val('forma', pz.forma); val('color', pz.color); val('textura', pz.textura ?? '')
      for (let k = 0; k < 3; k++) { val('pos' + k, num(pz.pos[k]).replace(',', '.')); val('tam' + k, num(pz.tam[k]).replace(',', '.')); val('giro' + k, num(pz.giro[k], 1).replace(',', '.')) }
      val('redondeo', num(pz.redondeo ?? 0).replace(',', '.')); campos.redondeo.disabled = !['caja', 'cilindro'].includes(pz.forma)
      campos.brilla.checked = !!pz.brilla; campos.cristal.checked = !!pz.cristal; campos.espejo.checked = !!pz.espejo
    }
    const q = r.partes?.[parteActiva]; $('ed-ficha-parte').hidden = !q
    if (q) {
      val('idparte', q.id); val('mueve', q.mueve); val('eje', Object.keys(EJES).find(k => EJES[k].every((v, i) => abs(v - q.eje[i]) < 1e-6)) ?? 'y'); val('hasta', num(q.hasta, 1).replace(',', '.'))
      for (let k = 0; k < 3; k++) val('pivote' + k, num(q.pivote[k]).replace(',', '.'))
      if (document.activeElement !== campos.cuanto) campos.cuanto.value = abre[q.id] ?? 0
      campos.cuantoSalida.textContent = round((abre[q.id] ?? 0) * 100) + ' %'
    }
    if (document.activeElement !== campos.nombre) campos.nombre.value = r.nombre
    mostrarArchivo()
    if (ctx.modelo()) ctx.modelo().abre = abre
  }
  function pintarLista() {
    const r = R(), cont = campos.lista, enfocado = document.activeElement?.dataset?.ref
    const fila = (pz, i, p) => {
      const ref = { p, i }, b = nuevo('button', { className: 'pieza', type: 'button' }), c = nuevo('i'); c.style.background = pz.color
      b.dataset.ref = `${p}:${i}`; b.append(c, nuevo('span', { textContent: etiqueta(pz, i, p) })); b.setAttribute('aria-pressed', String(esta(ref))); b.tabIndex = primera() && mismo(primera(), ref) || (!primera() && p < 0 && i === 0) ? 0 : -1
      b.onclick = e => { sels = e.shiftKey ? (esta(ref) ? sels.filter(s => !mismo(s, ref)) : [...sels, ref]) : [ref]; if (p >= 0) parteActiva = p; refrescar() }
      b.onkeydown = e => { if (e.key !== 'ArrowDown' && e.key !== 'ArrowUp') return; e.preventDefault(); e.stopPropagation(); const l = [...cont.querySelectorAll('button.pieza')], k = l.indexOf(b) + (e.key === 'ArrowDown' ? 1 : -1), n = l[max(0, min(l.length - 1, k))]; const [pp, ii] = n.dataset.ref.split(':').map(Number); sels = [{ p: pp, i: ii }]; if (pp >= 0) parteActiva = pp; firma = ''; refrescar(); cont.querySelector(`[data-ref="${n.dataset.ref}"]`)?.focus() }
      return b
    }
    cont.replaceChildren(nuevo('div', { className: 'grupo', textContent: 'Objeto' }), ...r.piezas.map((pz, i) => fila(pz, i, -1)), ...(r.partes ?? []).flatMap((q, p) => [nuevo('div', { className: 'grupo', textContent: `Parte «${q.id}»` }), ...q.piezas.map((pz, i) => fila(pz, i, p))]))
    if (enfocado) cont.querySelector(`[data-ref="${enfocado}"]`)?.focus()
    const ps = campos.partes; ps.replaceChildren(...(r.partes ?? []).map((q, p) => { const b = nuevo('button', { type: 'button', textContent: `${q.id} (${q.piezas.length} ${q.piezas.length === 1 ? 'pieza' : 'piezas'})`, className: 'parte' }); b.setAttribute('aria-pressed', String(p === parteActiva)); b.onclick = () => { parteActiva = p; sels = q.piezas.map((_, i) => ({ p, i })); refrescar() }; return b }))
    if (!r.partes?.length) ps.replaceChildren(nuevo('p', { textContent: 'Este objeto no tiene partes que se muevan.' }))
  }

  // ───────── Guardar en el juego
  const limpiar = t => String(t ?? '').normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '').slice(0, 40)
  const idArchivo = texto => archivoAbierto ?? limpiar(texto ?? R().nombre)
  function mostrarArchivo(texto) { if (campos.archivo) campos.archivo.textContent = idArchivo(texto) ? `assets/recetas/${idArchivo(texto)}.json y assets/modelos/${idArchivo(texto)}.glb` : '(escribe un nombre)'; if (campos.sustituir) campos.sustituir.hidden = true }
  async function guardar(sobrescribir) {
    const id = idArchivo(), dice = t => { campos.guardado.textContent = t; ctx.avisa(t) }
    if (!id) return dice('Ponle un nombre al objeto con letras o números.')
    if (!Local) return dice('Aquí no hay Taller conectado, así que no se puede guardar en el juego. Usa «Descargar para Godot» y copia el modelo y la receta a assets/.')
    campos.guardarB.disabled = true; campos.sustituir.hidden = true; dice('Guardando…')
    try {
      const x = await Local.enviar('objetos/' + id, { receta: R(), sobrescribir: sobrescribir === true })
      archivoAbierto = x.id
      dice(`Guardado: ${x.receta} y ${x.modelo}.${x.copia ? ` La receta anterior se ha guardado antes en ${x.copia}.` : ''} Para verlo en Godot, ábrelo o ejecuta «node herramientas/juego.mjs importar».`)
    } catch (e) {
      if (e.existe) { dice(`Ya hay un objeto que se llama «${id}». Si lo sustituyes, guardo antes una copia de su receta.`); campos.sustituir.hidden = false; campos.sustituir.focus() }
      else dice(e.message || 'No se ha podido guardar.')
    } finally { campos.guardarB.disabled = false }
  }

  // ───────── Empezar, abrir
  function empezarBase(k) {
    const [, b] = BASES[k]
    ctx.nuevoObjeto(copia({ tipo: 'elemento', fijo: true, descripcion: `Hecho a mano con el editor. Base: ${BASES[k][0].toLowerCase()}.`, alto: 1, ...b }))
    archivoAbierto = null; sels = []; parteActiva = -1; for (const x in abre) delete abre[x]; refrescar(); ctx.avisa('Listo: ya tienes una base para tocar.')
  }
  async function listarObjetos() {
    const s = campos.abrir; if (!s) return
    if (!Local) { s.replaceChildren(nuevo('option', { value: '', textContent: 'Hace falta el Taller abierto' })); s.disabled = true; $('ed-abrir-objeto').disabled = true; return }
    try { const l = await Local.enviar('objetos'); s.replaceChildren(...l.map(o => nuevo('option', { value: o.id, textContent: `${o.nombre} (${o.id})` }))); s.disabled = !l.length } catch { s.replaceChildren(nuevo('option', { value: '', textContent: 'No se ha podido leer la lista' })) }
  }
  async function abrirObjeto(id) {
    if (!id) return
    try { const { receta } = await Local.enviar('objetos/' + encodeURIComponent(id)); ctx.nuevoObjeto(As.fijar(receta)); archivoAbierto = id; sels = []; parteActiva = -1; for (const x in abre) delete abre[x]; refrescar(); ctx.avisa(`Abierto «${receta.nombre ?? id}». Al guardar con el mismo nombre se sustituye (y se guarda antes una copia).`) } catch (e) { ctx.avisa(e.message) }
  }

  function entrar() {
    activo = true; document.body.classList.add('editando'); ctx.entrar()
    if (!campos.lista) construir()
    if (R().tipo !== 'elemento') empezarBase('caja')
    else if (!R().fijo) ctx.nuevoObjeto(As.fijar(R()))
    firma = ''; refrescar(); pintarLista(); listarObjetos(); ctx.avisa('Editor de objetos: elige una pieza, en el modelo o en la lista.')
    campos.lista.querySelector('button')?.focus?.()
  }
  function salir() { activo = false; arrastre = null; sels = []; document.body.classList.remove('editando'); ov.hidden = true; ctx.salir() }

  return { get activo() { return activo }, entrar, salir, abajo, mover, arriba, get moviendo() { return moviendo() }, pintar, refrescar, abre, get sels() { return sels }, /** Dónde está en pantalla (píxeles del lienzo) una pieza, o un asa de la elegida. Sirve a las pruebas. */
    pantallaDe: ref => A(...pieza(ref).pos), elegirEn: (x, y) => elegir(x, y),
    pantallaAsa(tipo, e, lado = 1) { const pz = pieza(primera()), h = asas(pz).find(x => x.tipo === tipo && x.e === e && (tipo !== 'cara' || x.s === lado)); if (!h) return null; return tipo === 'flecha' ? A(...h.a.clone().lerp(h.b, .7).toArray()) : tipo === 'anillo' ? A(...h.pts[0].toArray()) : A(...h.a.toArray()) },
    get verPersona() { return ver.persona }, campos, herramienta, anadir, agrupar, duplicar, borrar,
    seleccionar(l) { sels = l; refrescar() }, get parteActiva() { return parteActiva }, set parteActiva(v) { parteActiva = v; refrescar() }}
}
