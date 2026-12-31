// Personas: cuerpo, ropa, cara y gestos. Devuelve volúmenes que taller/plastilina.js funde en una piel con huesos.
// Script normal, no módulo. Lo usa taller/asset.js. Medidas: u = una unidad del cuerpo, h = alto de la cabeza, l = -1 derecha, 1 izquierda.
globalThis.crearPersona = (T, { anillos, caja, bola }) => {
  const { sin, cos, PI, max, min, abs, sqrt, round, floor } = Math
  const LADOS = [['D', -1], ['I', 1]]

  const ANIMACIONES = {
    quieto: ['Quieto', 4.8], caminar: ['Caminar', 1], correr: ['Correr', .75], hablar: ['Hablar', 3.6], mirar: ['Mirar alrededor', 5], agacharse: ['Agacharse', 3.4], pensar: ['Pensar', 4],
    saludar: ['Saludar', 2.6, 1], senalar: ['Señalar', 2.6, 1], asentir: ['Asentir', 1.4, 1], negar: ['Negar', 1.6, 1], sorpresa: ['Sorpresa', 1.8, 1], reir: ['Reír', 1.5], miedo: ['Miedo', 1.2], tristeza: ['Tristeza', 4],
    sentarse: ['Sentarse', 1.5, 1], sentado: ['Sentado', 5], levantarse: ['Levantarse', 1.2, 1],
  } // [nombre, segundos, 1 = se hace una vez y vuelve]
  // Gestos de la cara. sonrisa, ceja (sube), ceno (enfado; en negativo, pena), parp (0 abierto, 1 cerrado), abre y ancho (boca), lado (una ceja más que otra).
  const GESTOS = {
    neutro: ['Neutro', {}], amable: ['Amable', { sonrisa: .7, ceja: .25, parp: .08 }], serio: ['Serio', { sonrisa: -.25, ceno: .4, parp: .15 }], triste: ['Triste', { sonrisa: -.7, ceno: -.8, ceja: .2, parp: .25 }],
    asustado: ['Asustado', { ceja: .8, ceno: -.6, parp: -.2, abre: .3, ancho: -.3 }], enfadado: ['Enfadado', { sonrisa: -.6, ceno: 1, ceja: -.3, parp: .15 }], picaro: ['Pícaro', { sonrisa: .7, ceno: .3, parp: .25, lado: .8 }], cansado: ['Cansado', { sonrisa: -.2, ceno: -.3, ceja: -.2, parp: .42 }],
  }

  function construir(r, M) {
    const c = r.cuerpo, q = r.colores, a = c.ancho
    const hc = .185 * c.cabeza, hp = .45 * c.piernas, ht = .33, k = r.alto / (hc + hp + ht + .02), h = hc * k, p = hp * k, t = ht * k, u = k
    const tono = (x, f) => '#' + new T.Color(x).multiplyScalar(f).getHexString(), U = l => l.map(x => x.map(v => v * u))
    const largo = ['abrigo', 'vestido', 'tunica'].includes(c.arriba), falda = c.abajo === 'falda' && !largo, aire = c.arriba === 'vestido' || falda
    const grueso = { camisa: 1, jersey: 1.06, chaqueta: 1.12, abrigo: 1.15, vestido: 1, tunica: 1.08 }[c.arriba], b = c.barriga, media = .15 * u

    // ── Esqueleto
    M.hueso('raiz'); M.hueso('cadera', 'raiz', 0, p, 0); M.hueso('torso', 'cadera'); M.hueso('pecho', 'torso', 0, media, 0); M.hueso('cuello', 'pecho', 0, t - .02 * u - media, 0); M.hueso('cabeza', 'cuello', 0, .035 * u, 0)
    const e = c.encorvado; M.huesos.torso.userData.rot = [e * .25, 0, 0]; M.huesos.pecho.userData.rot = [e * .3, 0, 0]; M.huesos.cuello.userData.rot = [e * .1, 0, 0]; M.huesos.cabeza.userData.rot = [-e * .5, 0, 0]
    for (const [s, l] of LADOS) {
      M.hueso('hombro' + s, 'pecho', l * .05 * a * u, .28 * u - media, 0); M.hueso('brazo' + s, 'hombro' + s, l * (.05 * a * grueso + .018) * u + l * .05 * a * (grueso - 1) * u, 0, 0); M.hueso('antebrazo' + s, 'brazo' + s, 0, -.145 * u, 0)
      M.hueso('mano' + s, 'antebrazo' + s, 0, -.14 * u, 0); M.hueso('indice' + s, 'mano' + s, 0, -.05 * u, .016 * u); M.hueso('dedos' + s, 'mano' + s, 0, -.05 * u, -.009 * u); M.hueso('pulgar' + s, 'mano' + s, 0, -.018 * u, .022 * u)
      M.huesos['brazo' + s].userData.rot = [-e * .3, 0, l * .16]
      M.hueso('pierna' + s, 'cadera', l * .046 * a * u, 0, 0); M.hueso('espinilla' + s, 'pierna' + s, 0, -p * .48, 0); M.hueso('pie' + s, 'espinilla' + s, 0, -p * .52 + .045 * u, 0)
    }

    // ── Torso: una sola pieza que se dobla entre la cintura y el pecho
    const T0 = [[-.01, .082 * a, .06 + b * .015, 0], [.09, .078 * a + b * .035, .062 + b * .06, b * .035], [.2, .098 * a + b * .012, .07 + b * .02, b * .012], [.285, .11 * a, .06, 0], [.33, .052, .046, 0]].map(x => [x[0], x[1] * grueso, x[2] * grueso, x[3]])
    const doblez = { con: 'pecho', de: p + .07 * u, a: p + .2 * u }
    const corte = y => { let i = 0; while (i < T0.length - 2 && y > T0[i + 1][0]) i++; const f = min(1, max(0, (y - T0[i][0]) / (T0[i + 1][0] - T0[i][0]))); return [1, 2, 3].map(j => T0[i][j] + (T0[i + 1][j] - T0[i][j]) * f) }
    const delante = (y, x = 0, s = 1) => { const [rx, rz, cz] = corte(y); return cz + s * rz * sqrt(max(.05, 1 - (x / rx) ** 2)) }
    const enTorso = (g, color, x, y, z, rot = [0, 0, 0], extra) => M.pon('torso', g, color, [x * u, y * u, z * u], rot, [1, 1, 1], false, { mezcla: doblez, ...extra })
    M.pon('torso', anillos(U(T0), 8), q.arriba, [0, 0, 0], [0, 0, 0], [1, 1, 1], false, { mezcla: doblez })
    M.pon('cadera', anillos(U([[-.05, .08 * a, .06], [.03, .084 * a, .062]]), 8), largo ? q.arriba : q.abajo)
    M.pon('cuello', anillos(U([[-.03, .036, .036], [.06, .036, .036]]), 8), q.piel, [0, 0, -.008 * u], undefined, undefined, false, { zona: 'cabeza' })
    const costura = tono(q.arriba, .62), boton = tono(q.interior, .8)
    if (c.arriba === 'chaqueta' || c.arriba === 'abrigo') {
      for (let i = 0; i < 11; i++) { const y = .135 + i * .0175; M.pon('torso', bola(u), q.interior, [0, y * u, (delante(y) + .001) * u], [0, 0, 0], [.012 + i * .0032, .02, .017], false, { mezcla: doblez, junto: 'camisa' }) }
      for (const l of [-1, 1]) {
        enTorso(caja(.036 * u, .1 * u, .016 * u, 1.3), q.arriba, l * .056, .245, delante(.245, .056) + .004, [-.18, l * .3, l * .28])
        enTorso(caja(.058 * a * u, .052 * u, .016 * u, .9), costura, l * .052 * a, .062, delante(.062, .052 * a) + .003, [0, l * .4, 0]); enTorso(caja(.064 * a * u, .016 * u, .02 * u), q.arriba, l * .052 * a, .09, delante(.09, .052 * a) + .005, [0, l * .4, 0], { suelto: true })
      }
      for (const y of [.115, .07, .025]) enTorso(bola(.0085 * u), boton, .012, y, delante(y) + .005, [0, 0, 0], { suelto: true })
      M.pon('pecho', anillos(U([[.3, .066, .06, -.004], [.35, .07, .066, -.012]]), 8), costura, [0, -media, 0])
    } else if (c.arriba === 'camisa') {
      for (const l of [-1, 1]) enTorso(caja(.04 * u, .03 * u, .016 * u), q.interior, l * .025, .305, delante(.305) + .012, [-.5, 0, l * .5])
      for (const y of [.24, .185, .13, .075]) enTorso(bola(.007 * u), boton, 0, y, delante(y) + .003, [0, 0, 0], { suelto: true })
    } else if (c.arriba === 'jersey') {
      M.pon('pecho', anillos(U([[.3, .066, .062], [.35, .06, .056]]), 8), q.arriba, [0, -media, 0]); M.pon('torso', anillos(U([[-.03, .086 * a, .066 + b * .02], [.012, .09 * a, .07 + b * .03]]), 8), costura)
    } else M.pon('pecho', anillos(U([[.3, .06, .056], [.335, .056, .052]]), 8), q.interior, [0, -media, 0])
    if (c.cinturon) {
      const [rx, rz, cz] = corte(.03); M.pon('torso', anillos(U([[.014, rx + .007, rz + .007, cz], [.04, rx + .007, rz + .007, cz]]), 8), q.calzado); enTorso(caja(.036 * u, .032 * u, .014 * u), '#d3b05c', 0, .027, delante(.027) + .01, [0, 0, 0], { suelto: true })
    }
    const vuelo = (baja, abre, color) => M.pon('cadera', anillos([[-baja * p, .1 * a * abre * u, .085 * abre * u], [-baja * p * .45, .098 * a * (1 + abre) / 2 * u, .08 * (1 + abre) / 2 * u], [.03 * u, .084 * a * grueso * u, (.066 + b * .02) * grueso * u]], 8), color)
    if (c.arriba === 'abrigo') vuelo(.62, 1.35, q.arriba); if (c.arriba === 'vestido') vuelo(.55, 1.55, q.arriba); if (c.arriba === 'tunica') vuelo(.88, 1.5, q.arriba); if (falda) vuelo(.52, 1.5, q.abajo)

    // ── Brazos, manos, piernas y pies
    const agarra = Object.fromEntries(LADOS.map(([s]) => [s, r.piezas.some(x => x.en === 'mano' + s)]))
    for (const [s, l] of LADOS) {
      const m = (.024 + .012 * a) * grueso * u, zm = 'mano' + s
      M.pon('hombro' + s, bola(m * 1.12), q.arriba, [l * .04 * a * u, -.012 * u, 0])
      M.pon('brazo' + s, anillos([[-.155 * u, m * .9, m * .9], [-.07 * u, m * 1.02, m * 1.04], [-.01 * u, m * 1.12, m * 1.12], [.022 * u, m * .8, m * .8]], 6), q.arriba)
      M.pon('antebrazo' + s, anillos([[-.13 * u, m * .8, m * .8], [-.06 * u, m * .95, m * .97], [.012 * u, m * .92, m * .92]], 6), q.arriba)
      M.pon('antebrazo' + s, anillos([[-.138 * u, m * .95, m * .95], [-.112 * u, m * .95, m * .95]], 6), costura)
      const g = .9 + .2 * a, mano = (hueso, geo, pos, rot = [0, 0, 0]) => M.pon(hueso + s, geo, q.piel, pos.map(v => v * u * g), rot, [g, g, g], false, { zona: zm })
      mano('mano', anillos(U([[-.02, .014, .017], [.03, .015, .016]]), 8), [0, 0, 0]); mano('mano', anillos(U([[-.056, .0125, .025], [-.03, .0165, .028], [-.008, .014, .02]]), 8), [0, 0, 0])
      const dedo = (n, r0) => anillos(U([[-n, r0 * .85, r0 * .85], [-n * .5, r0, r0], [.008, r0, r0]]), 8)
      mano('indice', dedo(.043, .0098), [0, 0, 0]); mano('dedos', dedo(.047, .0102), [0, 0, .004]); mano('dedos', dedo(.038, .0092), [0, .003, -.0135]); mano('pulgar', dedo(.036, .0105), [0, 0, 0], [-.55, 0, 0])

      const w = (.03 + .016 * a) * u, zp = 'pie' + s, baja = aire || c.abajo === 'corto' ? q.piel : q.abajo, pie = c.calzado === 'descalzo' ? q.piel : q.calzado, suela = tono(pie, .5)
      M.pon('pierna' + s, anillos([[-p * .5, w * .84, w * .88], [-p * .25, w * .98, w * 1.04], [0, w * 1.04, w * 1.14]], 6), aire ? q.piel : q.abajo)
      M.pon('espinilla' + s, anillos([[-p * .47, w * .66, w * .7], [-p * .2, w * .82, w * .92, -.004 * u], [.02 * u, w * .84, w * .9]], 6), baja)
      if (c.abajo === 'corto' && !aire) M.pon('pierna' + s, anillos([[-p * .4, w * 1.1, w * 1.14], [-p * .36, w * 1.1, w * 1.16]], 6), tono(q.abajo, .7))
      const y0 = -.045 * u, gp = .85 + .15 * a, z = { zona: zp }, P = (geo, color, pos, esc) => M.pon('pie' + s, geo, color, pos.map((v, i) => i === 1 ? v * u : v * u * gp), [0, 0, 0], esc, false, z)
      P(bola(1), pie, [0, -.018, .058], [.035 * u * gp, .027 * u, .042 * u * gp]); P(bola(1), pie, [0, -.014, -.006], [.031 * u * gp, .032 * u, .036 * u * gp]); P(bola(1), pie, [0, -.004, .026], [.028 * u * gp, .028 * u, .045 * u * gp])
      if (c.calzado !== 'descalzo') { P(anillos(U([[-.006, .036 * gp, .066 * gp], [.006, .036 * gp, .066 * gp]]), 8), suela, [0, y0 / u + .006, .028]) }
      if (c.calzado === 'botas') {
        M.pon('espinilla' + s, anillos([[-p * .5, w * .8, w * .86], [-p * .2, w * .98, w * 1.06, -.003 * u]], 6), pie, undefined, undefined, undefined, false, z); M.pon('espinilla' + s, anillos([[-p * .21, w * 1.08, w * 1.16, -.003 * u], [-p * .165, w * 1.1, w * 1.18, -.003 * u]], 6), tono(pie, 1.5), undefined, undefined, undefined, false, z)
        for (const y of [.022, .044]) M.pon('pie' + s, caja(.034 * u, .007 * u, .012 * u), tono(pie, 1.9), [0, y * u, .036 * u * gp - (y - .02) * u * .3], [0, 0, 0], undefined, false, { suelto: true })
      }
    }

    // ── Cabeza: medidas en altos de cabeza
    const H0 = [[0, .2, .2, .07], [.16, .34, .35, .04], [.42, .4, .42, 0], [.7, .41, .43, -.01], [.9, .3, .33, -.03], [1, .13, .15, -.04]]
    const cara = (x, y) => { let i = 0; while (i < H0.length - 2 && y > H0[i + 1][0]) i++; const f = (y - H0[i][0]) / (H0[i + 1][0] - H0[i][0]), v = [1, 2, 3].map(j => H0[i][j] + (H0[i + 1][j] - H0[i][j]) * f); return v[2] + v[1] * sqrt(max(.02, 1 - (x / v[0]) ** 2)) }
    const Z = { zona: 'cabeza' }, C = (l, n = 8) => anillos(l.map(x => x.map(v => v * h)), n), K = (x, y, z, pt) => caja(x * h, y * h, z * h, pt)
    const en = (g, color, pos = [0, 0, 0], rot = [0, 0, 0], esc = [1, 1, 1], extra) => M.pon('cabeza', g, color, pos.map(v => v * h), rot, esc, false, { ...Z, ...extra })
    const bulto = (x, y, z, color, pos, extra, rot) => en(bola(h), color, pos, rot, [x, y, z], extra)
    en(C(H0), q.piel); for (const l of [-1, 1]) bulto(.13, .11, .1, q.piel, [l * .2, .27, cara(.2, .27) - .055]); bulto(.13, .08, .1, q.piel, [0, .055, .2])
    const nz = c.nariz; bulto(.062 * nz, .06 * nz, .075 * nz, q.piel, [0, .375, cara(0, .375) + .02 * nz]); bulto(.035 * nz, .1, .05 * nz, q.piel, [0, .46, cara(0, .46) - .01])
    for (const l of [-1, 1]) { bulto(.045, .1, .07, q.piel, [l * .425, .44, -.01], undefined, [0, l * -.3, 0]); bulto(.02, .055, .035, tono(q.piel, .72), [l * .463, .44, .018], { suelto: true }, [0, l * -.3, 0]) }
    // Ojos: globo con pupila, y un párpado de media bola que gira sobre él.
    const re = .098 * c.ojos, ex = .165
    for (const [s, l] of LADOS) {
      const oz = cara(ex, .5) - re * .42, ojo = (hueso, x, y, z, color, pos, extra) => M.pon(hueso + s, bola(h), color, pos.map(v => v * h), [0, 0, 0], [x, y, z], false, { suelto: true, ...extra })
      M.hueso('ojo' + s, 'cabeza', l * ex * h, .5 * h, oz * h); M.hueso('parpado' + s, 'cabeza', l * ex * h, .5 * h, oz * h); M.hueso('ceja' + s, 'cabeza', l * .175 * h, .655 * h, cara(.175, .655) * h); M.huesos['parpado' + s].rotation.order = 'YXZ'
      ojo('ojo', re, re, re, '#f3ece0', [0, 0, 0]); ojo('ojo', re * .56, re * .6, re * .2, q.ojos, [0, 0, re * .85]); ojo('ojo', re * .17, re * .17, re * .08, '#fffaf0', [re * -.2, re * .24, re * 1.0])
      ojo('parpado', re * 1.17, re * 1.17, re * 1.17, tono(q.piel, .93), [0, 0, 0], { corta: true })
      const gc = { finas: .6, normales: 1, pobladas: 1.6 }[c.cejas]; M.pon('ceja' + s, C([[-.085, .017 * gc, .02], [0, .027 * gc, .026, .006], [.085, .014 * gc, .018]]), tono(q.pelo, .8), [0, 0, .005 * h], [0, l * .35, l * -PI / 2 - l * .1], undefined, false, { suelto: true })
    }
    // Boca: una tira oscura que se curva con las comisuras y se abre desde el centro.
    const by = .2; M.hueso('boca', 'cabeza', 0, by * h, cara(0, by) * h)
    for (const [s, l] of LADOS) M.hueso('comisura' + s, 'cabeza', l * .105 * h, (by + .004) * h, cara(.105, by) * h)
    const labio = (hueso, x, ancho, alto) => { const o = M.huesos[hueso].userData.pos; M.pon(hueso, bola(h), '#5b2526', [x * h - o.x, by * h - o.y, (cara(x, by) - .006) * h - o.z], [0, 0, 0], [ancho, alto, .022], false, { junto: 'boca' }) }
    labio('boca', 0, .05, .03); for (const [s, l] of LADOS) { labio('boca', l * .042, .045, .028); labio('comisura' + s, l * .088, .034, .02) }
    if (c.gafas) { for (const l of [-1, 1]) { en(new T.TorusGeometry(.4, .1, 5, 10).rotateX(PI / 2), '#22222a', [l * ex, .5, cara(ex, .5) + re * .75], [PI / 2, 0, 0], [.27 * h * c.ojos, .16 * h, .27 * h * c.ojos], { suelto: true, aro: true }); en(K(.03, .03, .4), '#22222a', [l * .36, .52, .24], [0, l * -.12, 0], undefined, { suelto: true }) } en(K(.09, .03, .03), '#22222a', [0, .52, cara(0, .5) + .06], undefined, undefined, { suelto: true }) }

    // ── Pelo, barba y sombrero
    const cubre = c.sombrero !== 'ninguno', claro = tono(q.pelo, 1.18), pelo = l => en(C(l), q.pelo), mechon = (x, y, z, pos, rot, color = q.pelo) => bulto(x, y, z, color, pos, undefined, rot)
    if (c.pelo !== 'calvo') {
      const f = c.pelo === 'rapado' ? .955 : 1
      pelo([[.55, .43 * f, .4 * f, -.1], [.78, .445 * f, .43 * f, -.07], [.95, .36 * f, .39 * f, -.07], [cubre ? 1 : 1.07, .16, .19, -.07]])
      const atras = { rapado: .45, corto: .24, media: -.02, largo: -.75, mono: .3, coleta: .3, rizado: .1 }[c.pelo]
      pelo([[atras, c.pelo === 'largo' ? .3 : .34, .14, -.3], [min(.3, atras + .3), .4, .2, -.27], [.7, .43, .24, -.22]])
      if (c.pelo !== 'rapado') for (const l of [-1, 1]) mechon(.045, .13, .075, [l * .4, .5, .13], [.1, 0, l * -.06])
      if (['media', 'largo', 'rizado'].includes(c.pelo)) for (const l of [-1, 1]) { const y = c.pelo === 'largo' ? .22 : .38, n = c.pelo === 'largo' ? .5 : .34; mechon(.085, n, .18, [l * .42, y, -.06], [0, 0, l * -.05]); mechon(.05, n * .9, .09, [l * .45, y + .02, .06], [0, 0, l * -.08], claro) }
      if (c.pelo === 'mono' && c.sombrero !== 'capucha') { const o = [0, cubre ? .5 : .98, -.45]; mechon(.2, .19, .19, o); mechon(.21, .07, .21, [o[0], o[1] + .02, o[2] + .02], [.7, 0, 0], claro) }
      if (c.pelo === 'coleta') {
        M.hueso('coleta', 'cabeza', 0, .5 * h, -.44 * h); const col = (l, color) => M.pon('coleta', C(l, 6), color, [0, 0, 0], [0, 0, 0], undefined, false, { zona: 'coleta' })
        col([[-.95, .035, .035, -.08], [-.62, .115, .105, -.13], [-.25, .13, .12, -.1], [.02, .07, .07, -.02]], q.pelo); col([[-.07, .085, .085, -.045], [0, .085, .085, -.03]], tono(q.arriba, .7)); col([[-.8, .03, .03, -.21], [-.5, .045, .04, -.24], [-.15, .03, .03, -.17]], claro)
      }
      if (c.pelo === 'rizado' && !cubre) for (let i = 0; i < 14; i++) { const g = i * 2.4; mechon(.17, .16, .17, [cos(g) * .34, .78 + (i % 4) * .09, sin(g) * .32 - .08], undefined, i % 3 ? q.pelo : claro) }
      if (c.pelo === 'corto' && !cubre) for (const [x, y, z, g] of [[-.16, .98, .16, .5], [.1, 1.02, .12, -.4], [0, 1.05, -.1, .2]]) mechon(.17, .06, .12, [x, y, z], [-.3, 0, g], claro)
      if (c.flequillo) for (const [x, g, n] of [[-.24, .45, .1], [-.09, .2, .125], [.07, -.1, .12], [.22, -.4, .1]]) mechon(.095, n, .06, [x, .8, cara(x, .74) + .015], [-.2, 0, g], x > 0 && x < .1 ? claro : q.pelo)
    }
    if (c.barba === 'bigote' || c.barba === 'larga') for (const l of [-1, 1]) mechon(.095, .04, .05, [l * .075, .285, cara(.075, .285) + .02], [0, l * .2, l * -.28])
    if (c.barba === 'corta' || c.barba === 'larga') {
      en(C([[-.05, .22, .2, .1], [.06, .33, .33, .055], [.13, .36, .35, .035]]), q.pelo); for (const l of [-1, 1]) mechon(.06, .2, .12, [l * .34, .25, .1], [0, 0, l * .15])
      if (c.barba === 'larga') { en(C([[-.62, .05, .045, .26], [-.32, .19, .11, .24], [-.02, .24, .18, .14]]), q.pelo); for (const l of [-1, 1]) mechon(.04, .22, .04, [l * .09, -.25, .33], [.15, 0, l * .15], claro) }
    }
    const s = q.sombrero, somb = (l, color = s) => en(C(l), color, undefined, [c.sombrero === 'ala' ? -.17 : 0, 0, 0]), banda = tono(s, .45)
    if (c.sombrero === 'gorro') { somb([[.68, .47, .48, -.03], [.84, .48, .49, -.03]], tono(s, .75)); somb([[.8, .455, .465, -.03], [1.08, .34, .36, -.04], [1.22, .12, .14, -.05]]); bulto(.11, .11, .11, tono(s, 1.4), [0, 1.29, -.05]) }
    if (c.sombrero === 'ala') { somb([[.8, .74, .72, -.05], [.845, .72, .7, -.05]]); somb([[.8, .47, .49, -.03], [1.14, .39, .41, -.03], [1.25, .27, .3, -.03]]); somb([[.85, .5, .52, -.03], [.95, .475, .497, -.03]], banda) }
    if (c.sombrero === 'gorra') { somb([[.7, .46, .48, -.03], [.92, .42, .45, -.03], [1.1, .22, .25, -.04]]); en(K(.56, .05, .4, .9), banda, [0, .74, .56], [.16, 0, 0]); bulto(.04, .03, .04, banda, [0, 1.12, -.04]) }
    if (c.sombrero === 'capucha') { somb([[-.12, .44, .3, -.16], [.35, .54, .36, -.22], [.75, .53, .38, -.2], [.98, .42, .42, -.1], [1.18, .2, .26, -.16], [1.24, .05, .06, -.3]]); for (const l of [-1, 1]) en(K(.12, .95, .36), s, [l * .47, .42, .12], [0, 0, l * -.06]); en(K(.86, .14, .34, .9), s, [0, .95, .24], [.15, 0, 0]) }

    M.anclas = {
      suelo: ['raiz', 0, 0, 0], cabeza: ['cabeza', 0, h * .5, 0], cara: ['cabeza', 0, h * .45, h * .44], coronilla: ['cabeza', 0, h * (cubre ? 1.2 : 1.05), -h * .04], cuello: ['cuello', 0, .01 * u, 0],
      pecho: ['pecho', 0, t * .66 - media, delante(.21) * u + .004 * u], espalda: ['pecho', 0, t * .62 - media, -.074 * grueso * u], cintura: ['cadera', 0, .02 * u, 0],
      hombroD: ['pecho', -.1 * a * u, t * .92 - media, 0], hombroI: ['pecho', .1 * a * u, t * .92 - media, 0], manoD: ['manoD', 0, -.045 * u, .004 * u], manoI: ['manoI', 0, -.045 * u, .004 * u],
    }
    M.piezas(r.piezas, r.alto / 1.7)
    M.medidas = { h, p, u, agarra, libre: agarra.I && !agarra.D ? 'D' : 'I' }
    return r.alto / 1.7
  }

  // ───────── Gestos y movimiento. t va de 0 a 1; los giros, en radianes.
  // "L" es la mano libre y "O" la otra: en ellas, y y z positivas van hacia fuera del cuerpo.
  const suave = (a, b, x) => { const k = min(1, max(0, (x - a) / (b - a))); return k * k * (3 - 2 * k) }
  const tramo = (t, a, b, c, d) => suave(a, b, t) * (1 - suave(c, d, t)), guino = (t, ...en) => max(0, ...en.map(([x, w]) => 1 - abs(t - x) / w))
  // ───────── Marcha: caminar y correr con apoyo de talón, cadera y hombros que giran, brazos con retraso y las piernas por cinemática inversa.
  // El ciclo dura siempre lo mismo (caminar 1 s, correr .75 s) y la zancada sale del largo de las piernas de cada persona: el pie de apoyo
  // se queda quieto en el suelo si el modelo avanza a `v` = 2 zancadas / ciclo. El juego solo tiene que reproducir a velocidad real / `v`.
  const clamp = (x, a, b) => min(b, max(a, x)), sua = x => { x = clamp(x, 0, 1); return x * x * x * (x * (6 * x - 15) + 10) }
  const herm = (p0, m0, p1, m1, u) => { const u2 = u * u, u3 = u2 * u; return (2 * u3 - 3 * u2 + 1) * p0 + (u3 - 2 * u2 + u) * m0 + (3 * u2 - 2 * u3) * p1 + (u3 - u2) * m1 }
  const V3 = (x = 0, y = 0, z = 0) => new T.Vector3(x, y, z), eul = q => { const e = new T.Euler().setFromQuaternion(q, 'XYZ'); return [e.x, e.y, e.z] }
  const giroXYZ = (x, y, z) => new T.Quaternion().setFromEuler(new T.Euler(x, y, z, 'XYZ'))
  /** Cuaternión de un hueso que apunta (hacia abajo en reposo) a `dir` y dobla sobre el eje `eje` (el de la rodilla o el codo). */
  const marco = (dir, eje) => {
    const Y = dir.clone().normalize().negate(), X = eje, Z = V3().crossVectors(X, Y)
    return new T.Quaternion().setFromRotationMatrix(new T.Matrix4().makeBasis(X, Y, Z))
  }
  /** Dos huesos de largo L1 y L2 de `cad` a `ank`, con la articulación hacia `polo`. Da la rodilla, dónde llega el tobillo y el eje sobre el que doblan. */
  function ik2(cad, ank, L1, L2, polo, signo = 1) {
    const d = ank.clone().sub(cad), c = clamp(d.length(), .05, (L1 + L2) * .9995), u = d.normalize()
    const ca = clamp((L1 * L1 + c * c - L2 * L2) / (2 * L1 * c), -1, 1), sa = sqrt(1 - ca * ca), p = polo.clone().addScaledVector(u, -polo.dot(u)).normalize()
    return { rodilla: cad.clone().addScaledVector(u, L1 * ca).addScaledVector(p, L1 * sa), tobillo: cad.clone().addScaledVector(u, c), eje: signo > 0 ? V3().crossVectors(polo, u).normalize() : V3().crossVectors(u, polo).normalize() }
  }

  /** Pone una pierna con el tobillo en `alto` (coordenadas del modelo), el pie girado `th` hacia arriba y `yaw` hacia fuera; `pel` es la cadera y `Rpi` el inverso de su giro. */
  function ponPierna(m, e, s, l, pel, Rpi, alto, th, yaw, L1, L2) {
    const hip = m.huesos['pierna' + s].userData.pos.clone(), polo = V3(l * .1, 0, 1), ik = ik2(hip, alto.clone().sub(pel).applyQuaternion(Rpi), L1, L2, polo)
    const qm = marco(ik.rodilla.clone().sub(hip), ik.eje), qe = marco(ik.tobillo.clone().sub(ik.rodilla), ik.eje)
    const qpie = qe.clone().invert().multiply(Rpi.clone().multiply(new T.Quaternion().setFromEuler(new T.Euler(0, l * yaw, 0)).multiply(giroXYZ(-th, 0, 0))))
    e['pierna' + s] = eul(qm); e['espinilla' + s] = eul(qm.clone().invert().multiply(qe)); e['pie' + s] = eul(qpie)
  }

  /** Dónde está el tobillo y cómo es la suela, medido en la malla de la pierna derecha en reposo. Cuesta una vez por modelo. */
  function pieDe(m) {
    if (m.medidas.pie) return m.medidas.pie
    const H = m.huesos, piel = m.raiz.getObjectByName?.('piel'), tob = V3(), u = m.medidas.u ?? 1
    m.raiz.updateMatrixWorld(true); tob.setFromMatrixPosition(H.pieD.matrixWorld)
    if (!piel) return m.medidas.pie = { a: .045 * u, suelo: tob.y - .045 * u, tal: -.05 * u, bol: .07 * u, pun: .1 * u }
    const g = piel.geometry, si = g.attributes.skinIndex, sw = g.attributes.skinWeight, ib = piel.skeleton.bones.indexOf(H.pieD), v = V3(), pts = []
    piel.worldToLocal(tob)
    for (let i = 0; i < g.attributes.position.count; i++) {
      let w = 0; for (let j = 0; j < 4; j++) if (si.getComponent(i, j) === ib) w += sw.getComponent(i, j)
      if (w < .6) continue
      v.fromBufferAttribute(g.attributes.position, i); piel.applyBoneTransform(i, v); pts.push(v.clone())
    }
    const suelo = min(...pts.map(p => p.y)), tal = min(...pts.filter(p => p.y < suelo + .02).map(p => p.z)) - tob.z, pun = max(...pts.map(p => p.z)) - tob.z
    return m.medidas.pie = { a: tob.y - suelo, suelo, tal, bol: tal + .7 * (pun - tal), pun }
  }

  /** Lo que de la persona cambia su forma de andar, de 0 a 1 o en torno a 1. Todo sutil. */
  function caracter(m) {
    const c = m.receta.cuerpo, edad = c.edad ?? 35, viejo = clamp((edad - 55) / 30, 0, 1), nino = clamp((16 - edad) / 8, 0, 1), peso = c.peso ?? .5, musculo = c.musculo ?? .5, mujer = clamp(1 - (c.sexo ?? .5) * 2, 0, 1), enc = c.encorvado ?? 0
    const g = c.gesto, a = { amable: { v: 1.04, br: .15, re: .01 }, picaro: { v: 1.03, br: .1, re: .02, ca: .03 }, serio: { v: .98, br: -.2, re: -.01, ca: -.02 }, triste: { v: .95, br: -.3, re: -.015, ca: .1, ar: .3, fl: .03 }, asustado: { v: 1.04, br: -.3, ar: .1 }, enfadado: { v: 1.06, br: .25, pi: .25 }, cansado: { v: .88, br: -.35, ca: .1, ar: .6, fl: .035 } }[g] ?? {}
    // Lo que sostienen las manos: algo que cuelga pesa y no se balancea, un bastón se apoya delante, algo pequeño se lleva en alto.
    const mano = {}; let largo = 0
    for (const lado of ['D', 'I']) {
      const p = m.receta.piezas.filter(x => x.en === 'mano' + lado); if (!p.length) continue
      const ex = p.map(x => { const k = x.forma === 'esfera' ? 1 : .5; return [x.pos[1] - (x.tam[1] ?? .05) * k, x.pos[1] + (x.tam[1] ?? .05) * k] }), bajo = min(...ex.map(x => x[0])), alto = max(...ex.map(x => x[1]))
      mano[lado] = alto - bajo > .5 ? 'baston' : bajo < -.12 ? 'cuelga' : 'alto'
      if (mano[lado] === 'baston') largo = -bajo * m.receta.alto / 1.7
    }
    return {
      mano, largo, viejo, nino, mujer, enc, peso,
      zanc: (1 - .13 * viejo - .06 * enc - .03 * peso) * (a.v ?? 1) * (1 - .05 * nino),
      brazos: (1 + .25 * nino - .35 * viejo + (a.br ?? 0)) * (.9 + .2 * musculo),
      rebote: .006 * nino + (a.re ?? 0) * .6, ancho: .72 + .12 * peso + .02 * musculo - .12 * mujer * (1 - peso), caderas: 1 + .3 * mujer + .25 * peso,
      cabeza: (a.ca ?? 0) + .04 * enc + .03 * viejo, arrastre: 1 - .5 * viejo - (a.ar ?? 0), pisada: (1 - .45 * viejo) * (1 + (a.pi ?? 0)), flex: .015 * viejo + (a.fl ?? 0) + .02 * enc, torso: .03 + .12 * enc + .04 * viejo,
    }
  }

  const MARCHA = { caminar: { T: 1, D: .62, h1: .07, h2: .42, z: .76, th0: .22, tho: .45, pv: 1, em: .982, ee: .99, pk: 1, va: .1 }, correr: { T: .75, D: .35, h1: .03, h2: .21, z: 1.25, th0: .06, tho: .7, pv: 1, em: .94, ee: .985, pk: .7, va: .5 } }

  /** Los números del ciclo de esta persona: geometría de las piernas y del pie, zancada y altura de la cadera en cada instante. Se calcula una vez. */
  function marchaDe(m, tipo) {
    const cache = m.medidas.marcha ??= {}; if (cache[tipo]) return cache[tipo]
    const H = m.huesos, c = caracter(m), P = MARCHA[tipo], pie = pieDe(m), correr = tipo === 'correr', rest = H.cadera.userData.pos
    const cad = H.piernaD.userData.pos.clone(), L1 = -H.espinillaD.userData.pos.y, L2 = -H.pieD.userData.pos.y, L = L1 + L2, Lg = rest.y + cad.y - pie.suelo
    const g = { ...P, c, pie, L1, L2, cad, base: rest.y, Lg, a: pie.a, y0: pie.suelo, tal: pie.tal, bol: pie.bol, pun: pie.pun, nino: c.nino }
    g.s = P.z * Lg * c.zanc * (1 + .25 * c.nino) * (correr ? 1 - .1 * c.viejo - .16 * c.nino : 1); g.v = 2 * g.s / P.T
    g.th0 *= c.pisada; g.yaw = correr ? .05 : .1; g.w = max(.05, abs(cad.x) * c.ancho); g.arr = (correr ? .15 : .03) * Lg / .9 * c.arrastre
    g.pz = pie.bol + P.pv * (pie.pun - pie.bol); g.dors = correr ? .12 : .18; if (correr) g.arr *= 1 - .35 * c.nino
    // El tobillo en el suelo, en cada fase del apoyo, medido desde la cadera (hacia delante z, arriba y sobre el suelo) y con el pie girado `th` hacia arriba.
    // Al correr, el pie cae casi debajo del cuerpo y empuja por detrás: si cae muy delante, la cadera se hunde al pisar.
    const Zf = g.s * 2 * (g.h1 + g.D) / 2 * (correr ? .6 : .9), Zh = Zf + g.tal, Zb = Zf + g.pz
    const baja = (z, y, th) => { // si algún punto de la suela queda bajo el suelo, se sube el pie
      const s = sin(th), co = cos(th), ys = [g.tal, g.bol, g.pun].map(q => y + q * s - g.a * co); return max(0, -min(...ys))
    }
    g.apoyo = f => {
      let z, y, th
      if (f < g.h1) { th = g.th0 * (1 - sua(f / g.h1)); z = Zh - (g.tal * cos(th) + g.a * sin(th)); y = -(g.tal * sin(th) - g.a * cos(th)) }
      else if (f < g.h2) { th = 0; z = Zf; y = g.a }
      else { const u = (f - g.h2) / (g.D - g.h2); th = -g.tho * u ** 1.5 * c.pisada ** .3; z = Zb - (g.pz * cos(th) + g.a * sin(th)); y = -(g.pz * sin(th) - g.a * cos(th)) }
      y += baja(z, y, th)
      // Con el pie girado hacia fuera, rodar sobre la punta o el talón mueve el tobillo también de lado.
      const dz = z - Zf, sy = sin(g.yaw)
      return [Zf + dz * cos(g.yaw) - g.s * 2 * f, y, th, dz * sy]
    }
    const e = 1e-3, A = g.apoyo(g.D - e), dA = g.apoyo(g.D - e - .01).map((v, i) => (A[i] - v) / .01), B = g.apoyo(0), dB = g.apoyo(.01).map((v, i) => (v - B[i]) / .01), d = 1 - g.D
    g.pata = f => {
      if (f < g.D) return g.apoyo(f)
      const q = (f - g.D) / d, r = [0, 1, 2, 3].map(i => herm(A[i], dA[i] * d * (correr ? .55 : 1), B[i], dB[i] * d * (correr ? .55 : 1), q)), k = sin(PI * q ** g.pk)
      r[1] += g.arr * k ** 1.3 * (correr ? 1.3 : 1); r[2] += g.dors * sin(PI * q) ** 1.5
      const y = r[1] + baja(r[0], r[1], r[2]) // la punta no atraviesa el suelo
      return [r[0], max(y, r[1]), r[2], r[3]]
    }
    // Cadera: la altura que dejan alcanzar las piernas de apoyo (algo flexionadas), suavizada. En la carrera, entre dos apoyos, vuela.
    const N = 240, raw = Array(N).fill(Infinity)
    g.ax = (correr ? .012 : .026) * c.caderas; g.xp = t => -g.ax * sin(2 * PI * (t - .05))
    for (let i = 0; i < N; i++) {
      let h = 0, pesos = 0 // cada pie de apoyo pide una altura; manda más el que está a mitad de apoyo, y así la cadera no da saltos
      for (const lado of [-1, 1]) {
        const t = i / N, f = (t + (lado < 0 ? 0 : .5)) % 1; if (f >= g.D) continue
        const [z, y] = g.apoyo(f), u = f / g.D, eps = P.ee - c.flex - (P.ee - P.em - c.flex * 1.5) * sin(PI * u), dx = lado * (abs(cad.x) - g.w) + g.xp(t), q = sin(PI * u) ** .6 + .001
        h += q * (y + sqrt(max(.01, (eps * L) ** 2 - dx * dx - (z - cad.z) ** 2))); pesos += q
      }
      if (pesos) raw[i] = h / pesos
    }
    // tramos de vuelo: una parábola entre dos apoyos
    const n0 = raw.findIndex(v => isFinite(v))
    for (let i = 0; i < N; i++) if (!isFinite(raw[(n0 + i) % N])) {
      let j = i; while (!isFinite(raw[(n0 + j) % N])) j++
      const a = raw[(n0 + i - 1 + N) % N], b = raw[(n0 + j) % N], n = j - i, tau = (n + 1) / N * P.T
      for (let k = i; k < j; k++) { const u = (k - i + 1) / (n + 1); raw[(n0 + k) % N] = a * (1 - u) + b * u + 4 * (.125 * 9.8 * tau * tau) * u * (1 - u) }
      i = j
    }
    let sm = raw.slice(); const W = round(N * (correr ? .012 : .03))
    for (let p = 0; p < 2; p++) { const q = sm; sm = q.map((_, i) => { let s = 0; for (let k = -W; k <= W; k++) s += q[(i + k + N) % N]; return s / (2 * W + 1) }) }
    const viola = max(0, ...sm.map((v, i) => v - raw[i]))
    g.altura = sm.map(v => v - viola)
    g.alt = t => { const x = (((t % 1) + 1) % 1) * N, i = floor(x), f = x - i; return g.altura[i % N] * (1 - f) + g.altura[(i + 1) % N] * f }
    return cache[tipo] = g
  }

  /** La postura de un instante del ciclo (t de 0 a 1; el pie derecho toca con el talón en 0). */
  function marcha(m, tipo, t) {
    const g = marchaDe(m, tipo), c = g.c, correr = tipo === 'correr', H = m.huesos, w = 2 * PI * t, k = g.caderas ?? 1
    const yaw = (correr ? .14 : .085) * c.caderas * .9 * cos(w), roll = -(correr ? .035 : .05) * c.caderas * sin(w - .1 * PI)
    const lean = (correr ? .13 : 0) + c.torso, Rp = giroXYZ(lean * .3, yaw, roll), Rpi = Rp.clone().invert()
    const rebote = c.rebote * (1 + cos(2 * w)) / 2 * (correr ? 0 : 1), mov = [g.xp(t), g.y0 + g.alt(t) - rebote - g.cad.y - g.base, 0], pel = V3(mov[0], g.base + mov[1], 0)
    const e = { cadera: [lean * .3, yaw, roll], mov, torso: [lean * .35 + (correr ? .0 : .0), -yaw * (correr ? 1.1 : 1), -roll * .7], pecho: [lean * .35, -yaw * 1.3, 0] }
    // Piernas
    for (const [s, l] of LADOS) { const [z, y, th, x] = g.pata((t + (l < 0 ? 0 : .5)) % 1); ponPierna(m, e, s, l, pel, Rpi, V3(l * g.w + l * x, g.y0 + y, z), th, g.yaw, g.L1, g.L2) }
    // Brazos: el derecho va con la pierna izquierda, algo retrasado, y el codo se dobla más cuanto más adelante.
    for (const [s, l] of LADOS) {
      const ts = (t + (l < 0 ? 0 : .5)) % 1, v = c.mano[s], A = (correr ? .62 : .4) * c.brazos * (v === 'cuelga' ? .3 : v === 'baston' ? .25 : v === 'alto' ? .12 : 1)
      const base = v === 'alto' ? 1.75 : v === 'baston' ? (correr ? .7 : .45) : v === 'cuelga' ? (correr ? .4 : .2) : correr ? 1.42 : .16, kf = correr ? (v ? .15 : .18) : v ? .08 : .24
      e['brazo' + s] = [A * cos(2 * PI * (ts - .03)) + (v === 'alto' ? -.5 : v === 'baston' ? -.22 : correr && !v ? .16 : 0), 0, l * (v === 'cuelga' ? .1 : v === 'baston' ? .05 : 0) + (correr ? l * .08 : 0)]
      e['antebrazo' + s] = [-(base + kf * (1 - cos(2 * PI * (ts - .1))) / 2)]
      if (!v) e['dedos' + s] = e['indice' + s] = [0, 0, l * (correr ? -1.15 : -.5)] // la mano libre, medio cerrada; al correr, más
    }
    // Cabeza quieta y mirando al frente: cancela lo que giran la cadera y los hombros
    e.cabeza = [-lean * .75 + c.cabeza + .01 * sin(2 * w), .9 * yaw * .3, .9 * (roll * .3)]
    e.cuello = [0, yaw * .3 * 0, 0]
    e.coleta = [(correr ? .6 : .1) + cos(2 * w) * (correr ? .25 : .12), 0, sin(w) * .15]
    if (correr) e.cara = { abre: .22, ceno: .2, ceja: .1 }
    return e
  }

  const POSES = {
    quieto: (s, t) => { const m = tramo(t, .42, .46, .7, .74); return { torso: [0, 0, s(1) * .012], pecho: [s(2) * .018], cabeza: [s(2, .2) * -.02 + m * .03, s(1, .1) * .05 + m * .16, s(1) * .02], brazoL: [s(2) * .03], brazoO: [s(2) * -.03], hombroL: [0, 0, s(2) * .03], hombroO: [0, 0, s(2) * .03], antebrazoL: [-.14], antebrazoO: [-.14], coleta: [s(2) * .04], cara: { parp: guino(t, [.3, .025], [.72, .025], [.77, .02]), miraX: m * .35 } } },
    caminar: (s, t, m) => marcha(m, 'caminar', t),
    correr: (s, t, m) => marcha(m, 'correr', t),
    hablar: (s, t) => { const g = tramo(t, .05, .2, .42, .55), f = tramo(t, .55, .68, .85, .97), v = max(0, s(9) * .5 + s(14, .3) * .4 + .15); return { torso: [.02, s(1) * .05], pecho: [.02, s(1) * .08], cabeza: [s(3) * .05 + f * .06, s(1) * .12, s(2, .25) * .06], brazoL: [-.55 * g - .3 * f, 0, .28 * g + .35 * f], antebrazoL: [-.2 - (1.1 + s(5) * .22) * g - .9 * f, 0, .3 * g], manoL: [0, 0, .35 * g], dedosL: [0, 0, .3 * g], brazoO: [-.12 * f, 0, .1 * f], antebrazoO: [-.2 - .35 * f], hombroL: [0, 0, .12 * f], hombroO: [0, 0, .12 * f], cara: { abre: v * .75, ancho: s(5) * .25, sonrisa: .15, ceja: .35 * g + .6 * f, parp: guino(t, [.5, .035], [.93, .035]) } } },
    mirar: (s, t) => { const g = s(1); return { torso: [.05, g * .15], pecho: [.03, g * .3], cuello: [.05, g * .2], cabeza: [-.05 + s(2) * .1, g * .5], brazoL: [-.12, 0, .06], brazoO: [-.12, 0, .05], antebrazoL: [-.35], antebrazoO: [-.3], coleta: [0, 0, -s(1, -.08) * .2], cara: { miraX: s(1, .07) * .6, ceja: .25, ceno: .25, parp: max(.12, guino(t, [0, .03], [.5, .03], [1, .03])) } } },
    agacharse: (s, t) => ({ cadera: [.12], piernaD: [-1.55, 0, -.12], piernaI: [-1.0, 0, .12], espinillaD: [2.2], espinillaI: [2.25], pieD: [-.75], pieI: [-1.0], torso: [.22], pecho: [.2, s(1) * .1], cuello: [.05], cabeza: [-.02 + s(2) * .05, s(1) * .3], brazoL: [-.95 + s(2) * .08, 0, .05], antebrazoL: [-.5 + s(3) * .1], manoL: [s(3) * .15], brazoO: [-.7, 0, .18], antebrazoO: [-.7], coleta: [-.3], agacha: .43, cara: { miraX: s(1, .06) * .4, miraY: -.45, ceno: .3, parp: max(.12, guino(t, [.4, .03])) } }),
    pensar: (s, t) => ({ torso: [-.02, 0, .03], pecho: [.02, .1], cabeza: [-.12 + s(1) * .04, .22, .14], hombroL: [0, 0, .15], brazoL: [-1.15, 0, -.1], antebrazoL: [-1.75 + s(4) * .03, 0, -.45], dedosL: [0, 0, -.9], brazoO: [-.2, 0, -.05], antebrazoO: [-.7], cara: { miraX: .45, miraY: .55, lado: .9, ceno: .2, sonrisa: -.25, ancho: -.35, parp: max(.05, guino(t, [.55, .03], [.62, .025])) } }),
    saludar: (s, t) => { const e = tramo(t, 0, .2, .8, 1); return { pecho: [0, 0, 0], hombroL: [0, 0, .35 * e], brazoL: [-.15 * e, 0, 2.05 * e], antebrazoL: [-.14 * (1 - e), 0, (.45 + s(4) * .42) * e], manoL: [0, 0, s(4, -.08) * .3 * e], abreL: e, cabeza: [-.06 * e, .08 * e, s(2) * .06 * e], cara: { sonrisa: .9 * e, ceja: .6 * e, abre: .28 * e, parp: guino(t, [.45, .05]) } } },
    senalar: (s, t) => { const e = tramo(t, .05, .25, .78, 1); return { torso: [.05 * e], pecho: [.04 * e, .0], brazoL: [-1.5 * e, 0, .22 * e], antebrazoL: [-.14 * (1 - e) - .05], dedosL: [0, 0, -1.6 * e], pulgarL: [0, 0, -.8 * e], hombroL: [0, 0, .1 * e], cabeza: [-.04 * e, .1 * e], cara: { ceno: .4 * e, ceja: .2 * e, abre: .2 * tramo(t, .3, .36, .5, .58), parp: guino(t, [.1, .05]) } } },
    asentir: (s, t) => { const e = tramo(t, 0, .12, .85, 1); return { cabeza: [(.12 - cos(t * 6 * PI) * .16) * e], cuello: [.08 * e], pecho: [.04 * e], cara: { sonrisa: .4 * e, ceja: .2 * e, parp: .35 * e } } },
    negar: (s, t) => { const e = tramo(t, 0, .12, .85, 1); return { cabeza: [.06 * e, s(3) * .42 * e], cuello: [0, s(3) * .1 * e], pecho: [0, -s(3) * .05 * e], coleta: [0, 0, s(3, -.1) * .25 * e], cara: { sonrisa: -.5 * e, ceno: .45 * e, parp: .3 * e } } },
    sorpresa: (s, t) => { const e = tramo(t, .02, .12, .7, 1); return { torso: [-.12 * e], pecho: [-.12 * e], cabeza: [-.1 * e], hombroL: [0, 0, .4 * e], hombroO: [0, 0, .4 * e], brazoL: [-.6 * e, 0, .55 * e], brazoO: [-.35 * e, 0, .4 * e], antebrazoL: [-1.35 * e], antebrazoO: [-.7 * e], abreL: e, coleta: [-.4 * e], y: tramo(t, .02, .08, .1, .2) * .035, cara: { ceja: 1.1 * e, ceno: -.35 * e, parp: -.35 * e, abre: .95 * e, ancho: -.45 * e } } },
    reir: (s, t) => ({ torso: [-.04 + s(4) * .03], pecho: [-.06 + s(4) * .05], hombroL: [0, 0, .2 + s(4) * .12], hombroO: [0, 0, .2 + s(4) * .12], cabeza: [-.16 + s(4, .1) * .05, 0, s(1) * .08], brazoL: [-.45, 0, .1], antebrazoL: [-1.45, 0, -.65], brazoO: [-.2, 0, .1], antebrazoO: [-.5], coleta: [s(4) * .15], y: s(4) * .006, cara: { sonrisa: 1.1, abre: .55 + s(4) * .2, ancho: .4, parp: .72, ceja: .5 } }),
    miedo: s => ({ cadera: [.05, 0, s(9) * .008], torso: [.12], pecho: [.1, s(9) * .014], cuello: [0], cabeza: [-.28, s(1) * .22, s(9, .2) * .015], hombroL: [0, 0, .45], hombroO: [0, 0, .45], brazoL: [-.75, 0, -.18], antebrazoL: [-1.75 + s(9) * .03, 0, -.35], dedosL: [0, 0, -.9], brazoO: [-.45, 0, -.05], antebrazoO: [-1.0 + s(9, .3) * .03], piernaD: [-.22], piernaI: [-.22], espinillaD: [.42], espinillaI: [.42], pieD: [-.2], pieI: [-.2], agacha: .02, cara: { ceja: .9, ceno: -.8, parp: -.3, abre: .3 + s(9) * .05, ancho: .2, sonrisa: -.5, miraX: s(1, .06) * .6 } }),
    tristeza: (s, t) => ({ torso: [.1 + s(1) * .01], pecho: [.16 + s(1) * .02], cuello: [.04], cabeza: [-.1 + s(1, .1) * .03, s(1) * .06, .08], hombroL: [0, 0, -.18], hombroO: [0, 0, -.18], brazoL: [-.18, 0, -.04], brazoO: [-.18, 0, -.04], antebrazoL: [-.08], antebrazoO: [-.08], coleta: [-.2], cara: { sonrisa: -.9, ceno: -1, ceja: .15, miraY: -.35, parp: max(.35, guino(t, [.5, .05])) } }),
  }

  // ───────── Sentarse. El asiento de referencia está a 42 cm; el juego lo adapta a 35-50 cm (Caminante.sentar). El modelo termina `ATRAS` metros por delante de
  // la cadera: ahí van los pies, y la cadera queda sobre el asiento. Si no llega al suelo, las piernas cuelgan.
  const ASIENTO = { h: .42, atras: .25, cadera: .075 }
  /** Cómo queda una persona sentada en un asiento de altura `h`: la cadera, la inclinación del muslo y dónde queda cada tobillo. Se calcula una vez por altura. */
  function sentadoDe(m, h) {
    const cache = m.medidas.sentado ??= {}, clave = round(h * 1000); if (cache[clave]) return cache[clave]
    const g = marchaDe(m, 'caminar'), H = m.huesos, k = g.Lg / .85, cad = H.piernaD.userData.pos, hipY = g.y0 + h + ASIENTO.cadera * k, hipZ = cad.z - ASIENTO.atras, x = abs(cad.x) + .02
    let r = null
    for (let a = -.35; a < .2 && !r; a += .01) { // el muslo, lo más alto que deje tener el pie plano con la espinilla algo inclinada
      const rodY = hipY - g.L1 * sin(a), dy = rodY - (g.y0 + g.a)
      if (dy <= g.L2 * .975) r = { alfa: a, tob: V3(x, g.y0 + g.a, hipZ + g.L1 * cos(a) - sqrt(g.L2 ** 2 - dy * dy)), th: 0, cuelga: false }
    }
    if (!r) r = { alfa: .06, tob: V3(x, hipY - g.L1 * sin(.06) - g.L2 * cos(.2), hipZ + g.L1 * cos(.06) - g.L2 * sin(.2)), th: -.35, cuelga: true }
    return cache[clave] = { ...r, hipY, hipZ, g }
  }
  /** La postura al sentarse (u de 0 de pie a 1 sentado): la cadera baja y se echa atrás, el tronco se inclina para no perder el equilibrio y los pies se recolocan. */
  function silla(m, u, h = ASIENTO.h) {
    const S = sentadoDe(m, h), g = S.g, H = m.huesos, rest = H.cadera.userData.pos, cad = H.piernaD.userData.pos, k = sua(u), atras = sua((u - .12) / .88), cuelga = S.cuelga
    const hipY = (rest.y + cad.y) * (1 - k) + S.hipY * k, inc = sin(PI * sua(u ** .8)) * .5, pitch = inc * .55 - .12 * k
    const Rp = giroXYZ(pitch, 0, 0), Rpi = Rp.clone().invert(), pel = V3(0, hipY - cad.y, -ASIENTO.atras * atras)
    const e = { cadera: [pitch], mov: [0, pel.y - rest.y, pel.z], torso: [inc * .25 + .04 * k], pecho: [inc * .2 + .03 * k], cabeza: [-inc * .4 + .02 * k], muslos: { D: sua((u - .55) / .45), I: sua((u - .55) / .45) } }
    const pie = sua((u - .3) / .7), er = rest.y + cad.y - g.L1 - g.L2
    for (const [s, l] of LADOS) ponPierna(m, e, s, l, pel, Rpi, V3(l * (abs(cad.x) + .02 * pie), er * (1 - pie) + S.tob.y * pie, cad.z * (1 - pie) + S.tob.z * pie), S.th * pie, .1 * pie, g.L1, g.L2)
    // Mientras baja, los brazos van un poco adelante para el equilibrio
    for (const [s, l] of LADOS) { e['brazo' + s] = [-.55 * sin(PI * k)]; e['antebrazo' + s] = [-.35 - .5 * sin(PI * k)] }
    return e
  }
  const sentado = (s, t, m) => {
    const e = silla(m, 1), q = POSES.quieto(s, t, m), S = sentadoDe(m, ASIENTO.h)
    for (const n of ['torso', 'pecho', 'cabeza', 'coleta', 'cara']) if (q[n]) e[n] = Array.isArray(q[n]) ? q[n].map((v, i) => v + (e[n]?.[i] ?? 0)) : q[n]
    if (S.cuelga) for (const [s2, l] of LADOS) e['espinilla' + s2][0] += .1 + .1 * sin(2 * PI * (3 * t + (l < 0 ? 0 : .5))) // los pies, sin llegar al suelo, se balancean
    return e
  }
  /** Un gesto de la parte de arriba hecho sentado: el resto sigue en el asiento y solo la mano que gesticula deja el muslo. */
  const sentadoCon = gesto => (s, t, m) => {
    const e = sentado(s, t, m), ge = POSES[gesto](s, t, m), libre = m.medidas.libre, otra = libre === 'I' ? 'D' : 'I'
    for (const n in ge) {
      if (/^(piernaD|piernaI|espinilla|pie|cadera|y$|agacha)/.test(n)) continue
      const mano = /^(brazo|antebrazo|mano|hombro|dedos|pulgar|indice)(L|O)$/.exec(n)
      if (mano) e.muslos[mano[2] === 'L' ? libre : otra] = 0
      if (['torso', 'pecho', 'cabeza', 'cuello'].includes(n) && e[n]) e[n] = ge[n].map((v, i) => v + (e[n][i] ?? 0))
      else e[n] = ge[n]
    }
    return e
  }

  Object.assign(POSES, { sentarse: (s, t, m) => silla(m, t), sentado, levantarse: (s, t, m) => silla(m, 1 - t) })
  for (const g of ['hablar', 'mirar', 'pensar', 'saludar', 'senalar', 'asentir', 'negar', 'sorpresa', 'reir', 'miedo', 'tristeza']) {
    POSES['sentado-' + g] = sentadoCon(g); ANIMACIONES['sentado-' + g] = ['Sentado: ' + ANIMACIONES[g][0], ANIMACIONES[g][1], ANIMACIONES[g][2]]
  }

  function posar(m, anim, seg) {
    const H = m.huesos, { h, p, agarra, libre } = m.medidas, d = (ANIMACIONES[anim] ?? ANIMACIONES.quieto)[1], t = ((seg / d) % 1 + 1) % 1, s = (n, f = 0) => sin((t * n + f) * 2 * PI)
    const e = (POSES[anim] ?? POSES.quieto)(s, t, m), base = GESTOS[m.receta.cuerpo.gesto]?.[1] ?? {}, k = e.cara ?? {}, g = {}
    // Cuanto más marcado es el gesto, menos queda de la cara de siempre.
    const queda = max(0, 1 - max(abs(k.sonrisa ?? 0), abs(k.ceno ?? 0), abs(k.ceja ?? 0)))
    for (const n of ['sonrisa', 'ceja', 'ceno', 'parp', 'abre', 'ancho', 'lado', 'miraX', 'miraY']) g[n] = (base[n] ?? 0) * queda + (k[n] ?? 0)
    g.sonrisa = max(-1.1, min(1.1, g.sonrisa)); g.ceno = max(-1.1, min(1.1, g.ceno)); g.parp = max(-.35, min(1, g.parp)); g.abre = max(0, min(1, g.abre))
    const suma = {}
    for (const [n, v] of Object.entries(e)) if (Array.isArray(v)) { const f = n.at(-1), lado = f === 'L' ? libre : f === 'O' ? (libre === 'I' ? 'D' : 'I') : ''; if (lado) { const l = lado === 'I' ? 1 : -1; suma[n.slice(0, -1) + lado] = [v[0] ?? 0, (v[1] ?? 0) * l, (v[2] ?? 0) * l] } else suma[n] = v }
    for (const n in H) { const b = H[n], r0 = b.userData.rot, x = suma[n] ?? []; if (n === 'raiz') continue; b.rotation.set(r0[0] + (x[0] ?? 0), r0[1] + (x[1] ?? 0), r0[2] + (x[2] ?? 0), b.rotation.order); b.position.copy(b.userData.pos); b.scale.set(1, 1, 1) }
    H.cadera.position.y += (e.y ?? 0) * m.receta.alto - (e.agacha ?? 0) * p
    if (e.mov) H.cadera.position.add(new T.Vector3(...e.mov))
    if (e.muslos) { // las manos, sobre los muslos
      m.raiz.updateMatrixWorld(true)
      for (const [z, l] of LADOS) {
        const w = e.muslos[z]; if (!(w > 0)) continue
        const A = H['brazo' + z], B = H['antebrazo' + z], C = H['mano' + z], S = new T.Vector3().setFromMatrixPosition(A.matrixWorld), La = B.userData.pos.length(), Lb = C.userData.pos.length()
        const hip = new T.Vector3().setFromMatrixPosition(H['pierna' + z].matrixWorld), rod = new T.Vector3().setFromMatrixPosition(H['espinilla' + z].matrixWorld)
        // Lo que se lleva en la mano manda: lo que cuelga queda al lado del muslo; un bastón, plantado delante; lo demás, sobre el muslo.
        const car = m.medidas.car ??= caracter(m), v = car.mano[z], g = marchaDe(m, 'caminar'), u = m.medidas.u
        let obj = hip.clone().lerp(rod, .62).add(new T.Vector3(-l * .01, .062 * u, 0)), plana = true
        if (v === 'cuelga') { obj = hip.clone().lerp(rod, .5).add(new T.Vector3(l * .16 * u / 1.7 * 1.1, .02 * u, 0)); plana = false }
        if (v === 'baston') { obj = new T.Vector3(l * (abs(hip.x) + .05), g.y0 + car.largo, rod.z + .1 * u); plana = false }
        const ik = ik2(S, obj, La, Lb, new T.Vector3(l * .5, 0, -1), -1)
        const qa = marco(ik.rodilla.clone().sub(S), ik.eje), qb = marco(ik.tobillo.clone().sub(ik.rodilla), ik.eje), padre = H['hombro' + z].getWorldQuaternion(new T.Quaternion())
        A.quaternion.slerp(padre.invert().multiply(qa), w); B.quaternion.slerp(qa.clone().invert().multiply(qb), w)
        if (plana) C.rotation.x -= .3 * w
        else C.quaternion.slerp(qb.clone().invert(), w) // la mano queda derecha, como de pie: lo que sostiene cuelga o se apoya
      }
    }
    const hu = m.medidas.humano
    for (const [z, l] of LADOS) {
      const abre = z === libre ? e.abreL ?? 0 : 0, cierra = agarra[z] ? 1.45 : (hu ? .14 : .32) * (1 - abre)
      H['dedos' + z].rotation.z -= l * cierra; H['indice' + z].rotation.z -= l * cierra * .8; H['pulgar' + z].rotation.z -= l * (agarra[z] ? .9 : .15); H['pulgar' + z].rotation.x -= abre * .5; H['dedos' + z].rotation.x += abre * .14; H['indice' + z].rotation.x -= abre * .18
      if (hu) { // cara de humano.js: párpados, cejas, mandíbula y comisuras de verdad, con gestos contenidos
        H['ojo' + z].rotation.set(-g.miraY * .3, g.miraX * .4, 0); H['parpado' + z].rotation.set(g.parp * (g.parp < 0 ? .3 : .6), 0, 0)
        const ce = H['ceja' + z], co = H['comisura' + z]; ce.position.y += (g.ceja * .035 - max(0, g.ceno) * .025 + max(0, -g.ceno) * .015 + (z === 'D' ? g.lado * .03 : 0)) * h; ce.position.x -= l * max(0, g.ceno) * .012 * h
        co.position.y += (g.sonrisa * .026 - g.abre * .012) * h; co.position.x += l * (max(0, g.sonrisa) * .02 + g.ancho * .018) * h; co.position.z -= max(0, g.sonrisa) * .012 * h; continue
      }
      H['ojo' + z].rotation.set(-g.miraY * .55, g.miraX * .6, 0)
      H['parpado' + z].rotation.set(-.92 + g.parp * 1.95 - max(0, g.miraY) * .15, 0, l * g.ceno * .32)
      const ceja = H['ceja' + z]; ceja.position.y += (g.ceja * .06 - max(0, g.ceno) * .028 + (z === 'D' ? g.lado * .055 : -g.lado * .015)) * h; ceja.position.x -= l * max(0, g.ceno) * .018 * h; ceja.rotation.z = l * g.ceno * .42
      const com = H['comisura' + z]; com.position.y += (g.sonrisa * .045 - g.abre * .015) * h; com.position.x += l * (max(0, g.sonrisa) * .022 + g.ancho * .03) * h; com.position.z -= max(0, g.sonrisa) * .012 * h; com.scale.set(1, .5 + g.abre * .9, 1)
    }
    if (hu) H.boca.rotation.x += g.abre * .26
    else { H.boca.position.y -= (max(0, g.sonrisa) * .012 + g.abre * .03) * h; H.boca.scale.set(1 + g.ancho * .28, .5 + g.abre * 2.3, 1) }
    m.parpadeo = 1
  }

  return { ANIMACIONES, GESTOS, construir, posar }
}
